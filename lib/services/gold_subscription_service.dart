import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Firebase structure:
/// users/{email}/
///   rank: 'standard' | 'gold'          ← current rank
///   isGold: bool                        ← synced from rank + expiry
///   goldSubscription: { ... }           ← active subscription details
///
/// users/{email}/rank/{docId}            ← ⭐ SUB-COLLECTION: full history
///   plan: 'monthly' | 'yearly'
///   startDate: Timestamp
///   endDate: Timestamp
///   isRenewal: bool
///   activatedAt: Timestamp
///   price: int (49000 / 299000)
///   status: 'active' | 'expired' | 'renewed'
class GoldSubscriptionService {
  static final _db   = FirebaseFirestore.instance;
  static final _auth = FirebaseAuth.instance;
  static String? get _email => _auth.currentUser?.email;

  // ── Plans ────────────────────────────────────────────────
  static const Map<String, GoldPlan> plans = {
    'monthly': GoldPlan(key: 'monthly', label: 'Monthly',  price: 49000,  days: 30,  priceLabel: '49.000 ₫ / tháng'),
    'yearly':  GoldPlan(key: 'yearly',  label: 'Yearly',   price: 299000, days: 365, priceLabel: '299.000 ₫ / năm'),
  };

  // ── Activate / Renew Gold ────────────────────────────────
  static Future<void> activateGold({required String planKey, bool isRenewal = false}) async {
    final email = _email;
    if (email == null) return;
    final plan = plans[planKey]!;

    final doc  = await _db.collection('users').doc(email).get();
    final data = doc.data() ?? {};
    final sub  = data['goldSubscription'] as Map<String, dynamic>?;
    final existingEnd = (sub?['endDate'] as Timestamp?)?.toDate();

    // Calculate new start/end
    DateTime newStart, newEnd;
    if (isRenewal && existingEnd != null && existingEnd.isAfter(DateTime.now())) {
      newStart = existingEnd;
      newEnd   = existingEnd.add(Duration(days: plan.days));
    } else {
      newStart = DateTime.now();
      newEnd   = newStart.add(Duration(days: plan.days));
    }

    final renewalCount = (sub?['renewalCount'] as int? ?? 0) + (isRenewal ? 1 : 0);

    // History array in goldSubscription
    final history = List<Map<String, dynamic>>.from(sub?['history'] ?? [])
      ..add({
        'plan':        plan.key,
        'startDate':   Timestamp.fromDate(newStart),
        'endDate':     Timestamp.fromDate(newEnd),
        'isRenewal':   isRenewal,
        'activatedAt': FieldValue.serverTimestamp(),
        'price':       plan.price,
      });

    // ── Batch write: update user doc + add rank sub-collection doc ──
    final batch = _db.batch();
    final userRef = _db.collection('users').doc(email);

    // 1. Update user document
    batch.update(userRef, {
      'rank':   'gold',
      'isGold': true,
      'goldSubscription': {
        'plan':         plan.key,
        'startDate':    Timestamp.fromDate(newStart),
        'endDate':      Timestamp.fromDate(newEnd),
        'isRenewal':    isRenewal,
        'renewalCount': renewalCount,
        'history':      history,
      },
    });

    // ⭐ 2. Write to rank sub-collection (permanent record)
    final rankRef = userRef.collection('rank').doc();
    batch.set(rankRef, {
      'plan':        plan.key,
      'planLabel':   plan.label,
      'price':       plan.price,
      'priceLabel':  plan.priceLabel,
      'days':        plan.days,
      'startDate':   Timestamp.fromDate(newStart),
      'endDate':     Timestamp.fromDate(newEnd),
      'isRenewal':   isRenewal,
      'renewalCount': renewalCount,
      'status':      'active',   // 'active' | 'expired' | 'renewed'
      'activatedAt': FieldValue.serverTimestamp(),
    });

    // Mark previous active rank docs as 'renewed' if this is a renewal
    if (isRenewal) {
      final prevDocs = await userRef.collection('rank')
          .where('status', isEqualTo: 'active')
          .get();
      for (final d in prevDocs.docs) {
        batch.update(d.reference, {'status': 'renewed'});
      }
    }

    await batch.commit();
  }

  // ── Check & sync Gold status ─────────────────────────────
  static Future<GoldStatus> checkAndSyncGold() async {
    final email = _email;
    if (email == null) return GoldStatus.standard;

    final doc  = await _db.collection('users').doc(email).get();
    final data = doc.data() ?? {};
    final rank = data['rank'] as String? ?? 'standard';

    if (rank != 'gold') {
      await _db.collection('users').doc(email).update({'isGold': false});
      return GoldStatus.standard;
    }

    final sub     = data['goldSubscription'] as Map<String, dynamic>?;
    final endDate = (sub?['endDate'] as Timestamp?)?.toDate();

    // Admin-granted gold (no subscription doc) → always valid
    if (endDate == null) {
      await _db.collection('users').doc(email).update({'isGold': true});
      return GoldStatus.gold;
    }

    final now      = DateTime.now();
    final daysLeft = endDate.difference(now).inDays;

    if (now.isAfter(endDate)) {
      // Expired → downgrade + update rank sub-collection status
      final batch = _db.batch();
      batch.update(_db.collection('users').doc(email), {
        'rank':   'standard',
        'isGold': false,
      });
      // Mark active rank docs as expired
      final activeDocs = await _db.collection('users').doc(email)
          .collection('rank').where('status', isEqualTo: 'active').get();
      for (final d in activeDocs.docs) {
        batch.update(d.reference, {'status': 'expired', 'expiredAt': FieldValue.serverTimestamp()});
      }
      await batch.commit();
      await _notify(9002, '🔔 Gold đã hết hạn', 'Tài khoản đã về Standard. Gia hạn để dùng tiếp Gold.');
      return GoldStatus.expired;
    }

    await _db.collection('users').doc(email).update({'isGold': true});

    // Warn if expiring soon (≤ 3 days)
    if (daysLeft <= 3) {
      final msg = daysLeft == 0
          ? 'Gold hết hạn hôm nay! Gia hạn ngay.'
          : 'Gold còn $daysLeft ngày. Gia hạn ngay!';
      await _notify(9001, '⚠️ Gold sắp hết hạn', msg);
      return GoldStatus.expiringSoon;
    }
    return GoldStatus.gold;
  }

  // ── Get rank history from sub-collection ─────────────────
  static Future<List<Map<String, dynamic>>> getRankHistory() async {
    final email = _email;
    if (email == null) return [];
    final snap = await _db
        .collection('users').doc(email)
        .collection('rank')
        .orderBy('activatedAt', descending: true)
        .get();
    return snap.docs.map((d) => {...d.data(), 'id': d.id}).toList();
  }

  // ── Get current subscription info ────────────────────────
  static Future<Map<String, dynamic>?> getSubscriptionInfo() async {
    final email = _email;
    if (email == null) return null;
    final doc = await _db.collection('users').doc(email).get();
    return doc.data()?['goldSubscription'] as Map<String, dynamic>?;
  }

  static Future<int?> daysRemaining() async {
    final sub = await getSubscriptionInfo();
    final end = (sub?['endDate'] as Timestamp?)?.toDate();
    if (end == null) return null;
    final d = end.difference(DateTime.now()).inDays;
    return d < 0 ? 0 : d;
  }

  // ── Local notifications ───────────────────────────────────
  static final _plugin = FlutterLocalNotificationsPlugin();
  static Future<void> _notify(int id, String title, String body) async {
    await _plugin.show(id, title, body, const NotificationDetails(
      android: AndroidNotificationDetails(
        'gold_ch', 'Gold Subscription',
        importance: Importance.high, priority: Priority.high,
      ),
    ));
  }
}

enum GoldStatus { standard, gold, expiringSoon, expired }

class GoldPlan {
  final String key, label, priceLabel;
  final int price, days;
  const GoldPlan({required this.key, required this.label, required this.price, required this.days, required this.priceLabel});
}

// ════════════════════════════════════════════════════════════
// TRIAL LOGIC — 7 ngày, chỉ 1 lần duy nhất
// Firebase: users/{email}.trialUsed, trialStartDate, trialEndDate
// ════════════════════════════════════════════════════════════
class GoldTrialService {
  static final _db   = FirebaseFirestore.instance;
  static final _auth = FirebaseAuth.instance;
  static String? get _email => _auth.currentUser?.email;

  static Future<TrialStatus> getStatus() async {
    final email = _email;
    if (email == null) return TrialStatus.notAvailable;
    final doc  = await _db.collection('users').doc(email).get();
    final data = doc.data() ?? {};
    if (data['trialUsed'] != true) return TrialStatus.available;
    final end = (data['trialEndDate'] as Timestamp?)?.toDate();
    if (end == null) return TrialStatus.expired;
    return DateTime.now().isBefore(end) ? TrialStatus.active : TrialStatus.expired;
  }

  static Future<int> daysRemaining() async {
    final email = _email;
    if (email == null) return 0;
    final doc = await _db.collection('users').doc(email).get();
    final end = (doc.data()?['trialEndDate'] as Timestamp?)?.toDate();
    if (end == null) return 0;
    final d = end.difference(DateTime.now()).inDays;
    return d < 0 ? 0 : d;
  }

  // Activate 7-day free trial
  static Future<void> activate() async {
    final email = _email;
    if (email == null) return;
    final status = await getStatus();
    if (status != TrialStatus.available) throw Exception('Trial đã được sử dụng trước đó');

    final now = DateTime.now();
    final end = now.add(const Duration(days: 7));
    final batch = _db.batch();
    final userRef = _db.collection('users').doc(email);

    batch.update(userRef, {
      'rank':           'gold',
      'isGold':         true,
      'trialUsed':      true,
      'trialStartDate': Timestamp.fromDate(now),
      'trialEndDate':   Timestamp.fromDate(end),
      'goldSubscription': {
        'plan':         'trial',
        'startDate':    Timestamp.fromDate(now),
        'endDate':      Timestamp.fromDate(end),
        'isRenewal':    false,
        'renewalCount': 0,
        'history':      [{
          'plan':        'trial',
          'startDate':   Timestamp.fromDate(now),
          'endDate':     Timestamp.fromDate(end),
          'isRenewal':   false,
          'price':       0,
        }],
      },
    });

    // Record in rank sub-collection
    batch.set(userRef.collection('rank').doc(), {
      'plan':        'trial',
      'planLabel':   'Trial 7 ngày',
      'price':       0,
      'priceLabel':  'Miễn phí — 7 ngày',
      'days':        7,
      'startDate':   Timestamp.fromDate(now),
      'endDate':     Timestamp.fromDate(end),
      'isRenewal':   false,
      'renewalCount': 0,
      'status':      'active',
      'isTrial':     true,
      'activatedAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  // Check if trial has expired, return wallet lock info if needed
  static Future<TrialExpiryResult?> checkExpiry() async {
    final email = _email;
    if (email == null) return null;
    final doc  = await _db.collection('users').doc(email).get();
    final data = doc.data() ?? {};
    if (data['rank'] != 'gold') return null;

    final end = (data['trialEndDate'] as Timestamp?)?.toDate();
    if (end == null || DateTime.now().isBefore(end)) return null;
    if (data['trialExpiredHandled'] == true) return null;

    final walletSnap = await _db.collection('users').doc(email)
        .collection('wallets').orderBy('createdAt').get();
    final all    = walletSnap.docs.map((d) => {...d.data(), 'id': d.id}).toList();
    final active = all.where((w) => w['locked'] != true).toList();

    if (active.length > 2) {
      return TrialExpiryResult(
        wallets: active, freeLimit: 2, daysToTransfer: 7,
      );
    }

    // ≤2 wallets, just downgrade silently
    await _db.collection('users').doc(email).update({
      'rank': 'standard', 'isGold': false, 'trialExpiredHandled': true,
    });
    return null;
  }

  // Lock wallets not chosen to keep
  static Future<void> lockExcessWallets({
    required List<String> keepIds,
    required List<String> lockIds,
  }) async {
    final email = _email;
    if (email == null) return;
    final batch  = _db.batch();
    final col    = _db.collection('users').doc(email).collection('wallets');
    for (final id in lockIds) {
      batch.update(col.doc(id), {
        'locked':     true,
        'lockedAt':   FieldValue.serverTimestamp(),
        'lockReason': 'trial_expired',
      });
    }
    batch.update(_db.collection('users').doc(email), {
      'rank': 'standard', 'isGold': false, 'trialExpiredHandled': true,
    });
    // Mark rank record expired
    final rankSnap = await _db.collection('users').doc(email)
        .collection('rank').where('status', isEqualTo: 'active').get();
    for (final d in rankSnap.docs) {
      batch.update(d.reference, {'status': 'expired', 'expiredAt': FieldValue.serverTimestamp()});
    }
    await batch.commit();
  }
}

enum TrialStatus { available, active, expired, notAvailable }

class TrialExpiryResult {
  final int freeLimit, daysToTransfer;
  final List<Map<String, dynamic>> wallets;
  const TrialExpiryResult({
    required this.wallets, required this.freeLimit, required this.daysToTransfer,
  });
}