import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Lưu thông báo in-app vào Firestore.
/// Khác với NotificationService (push notification hệ thống),
/// service này quản lý thông báo hiển thị trong app.
/// Firebase path: users/{email}/notifications/{id}
class AppNotificationService {
  static final _db   = FirebaseFirestore.instance;
  static String? get _email => FirebaseAuth.instance.currentUser?.email;

  static CollectionReference? get _col {
    final e = _email;
    if (e == null) return null;
    return _db.collection('users').doc(e).collection('notifications');
  }

  // ── Stream: listen for real-time updates ─────────────────
  static Stream<List<AppNotif>> stream() {
    final col = _col;
    if (col == null) return const Stream.empty();
    return col
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((s) => s.docs.map((d) => AppNotif.fromDoc(d)).toList());
  }

  // ── Unread count stream (for badge) ──────────────────────
  static Stream<int> unreadCount() {
    final col = _col;
    if (col == null) return const Stream.empty();
    return col
        .where('read', isEqualTo: false)
        .snapshots()
        .map((s) => s.docs.length);
  }

  // ── Push a new notification ───────────────────────────────
  static Future<void> push({
    required String title,
    required String body,
    required AppNotifType type,
    Map<String, dynamic> extra = const {},
  }) async {
    final col = _col;
    if (col == null) return;
    try {
      await col.add({
        'title':     title,
        'body':      body,
        'type':      type.name,
        'read':      false,
        'createdAt': FieldValue.serverTimestamp(),
        'extra':     extra,
      });
    } catch (_) {}
  }

  // ── Mark single as read ───────────────────────────────────
  static Future<void> markRead(String id) async {
    try { await _col?.doc(id).update({'read': true}); } catch (_) {}
  }

  // ── Mark all as read ──────────────────────────────────────
  static Future<void> markAllRead() async {
    try {
      final snap = await _col?.where('read', isEqualTo: false).get();
      if (snap == null) return;
      final batch = _db.batch();
      for (final d in snap.docs) batch.update(d.reference, {'read': true});
      await batch.commit();
    } catch (_) {}
  }

  // ── Delete single ─────────────────────────────────────────
  static Future<void> delete(String id) async {
    try { await _col?.doc(id).delete(); } catch (_) {}
  }

  // ── Delete all ────────────────────────────────────────────
  static Future<void> deleteAll() async {
    try {
      final snap = await _col?.get();
      if (snap == null) return;
      final batch = _db.batch();
      for (final d in snap.docs) batch.delete(d.reference);
      await batch.commit();
    } catch (_) {}
  }

  // ── Pre-built notification types ─────────────────────────

  static Future<void> welcome(String name) => push(
    title: '👋 Chào mừng, $name!',
    body: 'Cảm ơn bạn đã sử dụng Cashmi. Hãy bắt đầu quản lý tài chính ngay!',
    type: AppNotifType.system,
  );

  static Future<void> budgetWarning({
    required String category,
    required double spent,
    required double budget,
    required bool isOver,
  }) {
    final pct = (spent / budget * 100).toStringAsFixed(0);
    return push(
      title: isOver ? '🔴 Vượt ngân sách: $category' : '⚠️ Sắp đạt giới hạn: $category',
      body: isOver
          ? 'Bạn đã chi ${_fmt(spent)} / ${_fmt(budget)} (${pct}%). Điều chỉnh chi tiêu nhé!'
          : 'Đã dùng ${pct}% ngân sách $category. Còn ${_fmt(budget - spent)} nữa.',
      type: AppNotifType.budget,
      extra: {'category': category, 'spent': spent, 'budget': budget},
    );
  }

  static Future<void> goalProgress({
    required String goalTitle,
    required double current,
    required double target,
    required bool isCompleted,
  }) {
    final pct = (current / target * 100).toStringAsFixed(0);
    return push(
      title: isCompleted ? '🎉 Hoàn thành mục tiêu!' : '💰 Tiến độ mục tiêu',
      body: isCompleted
          ? 'Bạn đã hoàn thành mục tiêu "$goalTitle". Xuất sắc!'
          : 'Mục tiêu "$goalTitle": ${pct}% (${_fmt(current)} / ${_fmt(target)})',
      type: AppNotifType.savings,
      extra: {'goalTitle': goalTitle, 'current': current, 'target': target},
    );
  }

  static Future<void> goldExpiry({required int daysLeft}) => push(
    title: daysLeft == 0 ? '⚠️ Gold hết hạn hôm nay!' : '⭐ Gold sắp hết hạn',
    body: daysLeft == 0
        ? 'Tài khoản sẽ về Standard. Gia hạn ngay để giữ tính năng!'
        : 'Gold còn $daysLeft ngày. Gia hạn sớm nhé!',
    type: AppNotifType.gold,
    extra: {'daysLeft': daysLeft},
  );

  static Future<void> goldActivated({required String plan}) => push(
    title: '🎉 Gold đã kích hoạt!',
    body: 'Gói ${plan == "trial" ? "dùng thử 7 ngày" : plan == "yearly" ? "hàng năm" : "hàng tháng"} đã sẵn sàng. Khám phá tính năng Gold ngay!',
    type: AppNotifType.gold,
    extra: {'plan': plan},
  );

  static Future<void> savingsStreak({required int days}) => push(
    title: '🔥 $days ngày liên tiếp!',
    body: 'Bạn đã duy trì thói quen tiết kiệm $days ngày. Tuyệt vời!',
    type: AppNotifType.savings,
    extra: {'days': days},
  );

  static Future<void> largeExpense({
    required double amount,
    required String category,
    required String walletName,
  }) => push(
    title: '💸 Chi tiêu lớn',
    body: '${_fmt(amount)} từ $walletName — $category. Đúng kế hoạch chứ?',
    type: AppNotifType.transaction,
    extra: {'amount': amount, 'category': category},
  );

  static Future<void> newTransaction({
    required double amount,
    required bool isIncome,
    required String category,
  }) => push(
    title: isIncome ? '💰 Thu nhập mới' : '💸 Giao dịch mới',
    body: '${isIncome ? "+" : "-"}${_fmt(amount)} — $category',
    type: AppNotifType.transaction,
    extra: {'amount': amount, 'isIncome': isIncome},
  );

  static String _fmt(double v) {
    if (v >= 1e9) return '${(v / 1e9).toStringAsFixed(1)}B₫';
    if (v >= 1e6) return '${(v / 1e6).toStringAsFixed(1)}M₫';
    if (v >= 1e3) return '${(v / 1e3).toStringAsFixed(0)}K₫';
    return '${v.toStringAsFixed(0)}₫';
  }
}

// ── Notification types ────────────────────────────────────
enum AppNotifType {
  system,     // app updates, welcome
  transaction,// new tx, large expense
  budget,     // budget warning/over
  savings,    // goal progress, streak
  gold,       // gold expiry, activation
}

// ── Notification model ────────────────────────────────────
class AppNotif {
  final String  id, title, body;
  final bool    read;
  final DateTime? createdAt;
  final AppNotifType type;
  final Map<String, dynamic> extra;

  const AppNotif({
    required this.id,
    required this.title,
    required this.body,
    required this.read,
    required this.type,
    required this.extra,
    this.createdAt,
  });

  factory AppNotif.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return AppNotif(
      id:        doc.id,
      title:     d['title'] as String? ?? '',
      body:      d['body']  as String? ?? '',
      read:      d['read']  as bool?   ?? false,
      type:      parseType(d['type'] as String?),
      extra:     Map<String, dynamic>.from(d['extra'] as Map? ?? {}),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  static AppNotifType parseType(String? s) {
    switch (s) {
    // AppNotificationService types (enum.name)
      case 'transaction': return AppNotifType.transaction;
      case 'budget':      return AppNotifType.budget;
      case 'savings':     return AppNotifType.savings;
      case 'gold':        return AppNotifType.gold;
      case 'system':      return AppNotifType.system;
    // NotificationService types (raw strings)
      case 'budget_over':
      case 'budget_warning': return AppNotifType.budget;
      case 'gold_expiry':
      case 'gold_activated': return AppNotifType.gold;
      case 'streak':
      case 'goal_complete':  return AppNotifType.savings;
      default:            return AppNotifType.system;
    }
  }


}