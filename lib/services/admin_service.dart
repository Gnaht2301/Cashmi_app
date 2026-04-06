import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// ════════════════════════════════════════════════════════════
/// ADMIN SERVICE — Secure, server-side verified
/// ════════════════════════════════════════════════════════════
///
/// KHÔNG có email admin nào hardcoded trong code.
/// Quyền admin được lưu ở Firestore: users/{email}/isAdmin: true
/// Chỉ bạn (qua Firebase Console) mới set được field này.
/// Firestore Security Rules ngăn bất kỳ user nào tự set isAdmin.
///
class AdminService {
  static final _db   = FirebaseFirestore.instance;
  static String? get _email => FirebaseAuth.instance.currentUser?.email;

  // ── Cache để tránh đọc Firestore mỗi lần render ──────────
  static bool?   _cachedIsAdmin;
  static String? _cachedEmail;

  // ── Check admin từ Firestore (server-verified) ────────────
  static Future<bool> checkIsAdmin() async {
    final email = _email;
    if (email == null) return false;

    // Return cached result if same user
    if (_cachedEmail == email && _cachedIsAdmin != null) {
      return _cachedIsAdmin!;
    }

    try {
      final doc = await _db.collection('users').doc(email).get();
      final result = doc.data()?['isAdmin'] as bool? ?? false;
      _cachedIsAdmin = result;
      _cachedEmail   = email;
      return result;
    } catch (_) {
      return false;
    }
  }

  /// Reset cache khi logout
  static void clearCache() {
    _cachedIsAdmin = null;
    _cachedEmail   = null;
  }

  // ══════════════════════════════════════════════════════════
  // USER MANAGEMENT
  // ══════════════════════════════════════════════════════════

  /// Cấp/hạ Gold cho user
  static Future<void> setUserGold(String email, bool isGold, {int? daysFromNow}) async {
    final now = DateTime.now();
    final end = daysFromNow != null ? now.add(Duration(days: daysFromNow)) : null;

    final data = <String, dynamic>{
      'rank':   isGold ? 'gold' : 'standard',
      'isGold': isGold,
    };

    if (isGold && end != null) {
      data['goldSubscription'] = {
        'plan':         'admin_grant',
        'startDate':    Timestamp.fromDate(now),
        'endDate':      Timestamp.fromDate(end),
        'isRenewal':    false,
        'renewalCount': 0,
        'history': [{'plan': 'admin_grant', 'startDate': Timestamp.fromDate(now), 'endDate': Timestamp.fromDate(end), 'price': 0}],
      };
    }

    await _db.collection('users').doc(email).update(data);
  }

  /// Chỉnh sửa thông tin user
  static Future<void> updateUser(String email, Map<String, dynamic> data) async {
    await _db.collection('users').doc(email).update(data);
  }

  /// Xoá data của user
  static Future<void> resetUserData(String email, {
    bool transactions = false,
    bool wallets = false,
    bool goals = false,
  }) async {
    Future<void> deleteCol(String sub) async {
      final snap  = await _db.collection('users').doc(email).collection(sub).get();
      final batch = _db.batch();
      for (final d in snap.docs) batch.delete(d.reference);
      await batch.commit();
    }
    if (transactions) await deleteCol('transactions');
    if (wallets)      await deleteCol('wallets');
    if (goals)        await deleteCol('goals');
  }

  // ══════════════════════════════════════════════════════════
  // BROADCAST ANNOUNCEMENTS
  // ══════════════════════════════════════════════════════════

  static Future<void> sendBroadcast({
    required String title,
    required String body,
    String targetAudience = 'all',
    String type = 'announcement',
  }) async {
    // 1. Lưu lịch sử
    await _db.collection('admin_broadcast').add({
      'title':          title,
      'body':           body,
      'type':           type,
      'targetAudience': targetAudience,
      'createdAt':      FieldValue.serverTimestamp(),
      'sentBy':         _email ?? 'admin',
      'isActive':       true,
    });

    // 2. Push đến notification của từng user
    QuerySnapshot userSnap;
    if (targetAudience == 'gold') {
      userSnap = await _db.collection('users').where('isGold', isEqualTo: true).get();
    } else if (targetAudience == 'free') {
      userSnap = await _db.collection('users').where('isGold', isEqualTo: false).get();
    } else {
      userSnap = await _db.collection('users').get();
    }

    final emails = userSnap.docs.map((d) => d.id).toList();
    const batchSize = 499;
    for (int i = 0; i < emails.length; i += batchSize) {
      final chunk = emails.sublist(i, (i + batchSize).clamp(0, emails.length));
      final batch = _db.batch();
      for (final email in chunk) {
        final ref = _db.collection('users').doc(email).collection('notifications').doc();
        batch.set(ref, {
          'title':     title,
          'body':      body,
          'type':      'system',
          'read':      false,
          'createdAt': FieldValue.serverTimestamp(),
          'extra':     {'broadcastType': type, 'fromAdmin': true},
        });
      }
      await batch.commit();
    }
  }

  static Stream<QuerySnapshot> broadcastHistory() =>
      _db.collection('admin_broadcast')
          .orderBy('createdAt', descending: true)
          .limit(30)
          .snapshots();

  // ══════════════════════════════════════════════════════════
  // APP CONFIG
  // ══════════════════════════════════════════════════════════

  static Future<Map<String, dynamic>> getAppConfig() async {
    final doc = await _db.collection('admin_config').doc('app_settings').get();
    return doc.data() ?? {};
  }

  static Future<void> updateAppConfig(Map<String, dynamic> data) async {
    await _db.collection('admin_config')
        .doc('app_settings')
        .set(data, SetOptions(merge: true));
  }

  static Stream<DocumentSnapshot> appConfigStream() =>
      _db.collection('admin_config').doc('app_settings').snapshots();

  // ── Users stream ──────────────────────────────────────────
  static Stream<QuerySnapshot> usersStream() =>
      _db.collection('users').orderBy('createdAt', descending: true).snapshots();
}