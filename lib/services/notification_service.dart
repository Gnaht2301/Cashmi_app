import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;

/// Cashmi Notification Service
///
/// Dual-channel approach:
/// 1. LOCAL  — flutter_local_notifications (device push)
/// 2. IN-APP — Firestore users/{email}/notifications (notification bell)
///
/// Both are written together for every event.
class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static final _fmt = NumberFormat('#,###', 'vi_VN');
  static final _rng = Random();
  static const int _idCustom = 13; // ID riêng cho người dùng tự cài

  static String? get _email => FirebaseAuth.instance.currentUser?.email;
  static CollectionReference? get _col => _email == null
      ? null
      : FirebaseFirestore.instance.collection('users').doc(_email).collection('notifications');

  // ── Notification IDs (local push) ───────────────────────
  static const int _idMorning  = 10;
  static const int _idNoon     = 11;
  static const int _idEvening  = 12;
  static const int _idGold     = 20;
  static const int _idBudget   = 21;
  static const int _idStreak   = 30;
  static const int _idGoal     = 31;

  // ── Android channels ────────────────────────────────────
  static const _chReminder = AndroidNotificationDetails(
    'cashmi_reminder', 'Nhắc nhở chi tiêu',
    channelDescription: 'Nhắc ghi chép chi tiêu hằng ngày',
    importance: Importance.high, priority: Priority.high,
    playSound: true, enableVibration: true,
  );
  static const _chGold = AndroidNotificationDetails(
    'cashmi_gold', 'Gold Subscription',
    importance: Importance.high, priority: Priority.high,
  );
  static const _chBudget = AndroidNotificationDetails(
    'cashmi_budget', 'Cảnh báo ngân sách',
    importance: Importance.max, priority: Priority.max,
  );
  static const _chMisc = AndroidNotificationDetails(
    'cashmi_misc', 'Thông báo chung',
    importance: Importance.defaultImportance, priority: Priority.defaultPriority,
  );

  // ── Message banks ────────────────────────────────────────
  // ── Default message banks (fallback khi Firestore chưa load) ──
  // Sáng: nhẹ nhàng — tạo thói quen
  static const _defaultMorning = [
    ('💡 Bạn đã ghi chi tiêu hôm nay chưa?',   'Chỉ mất 1 phút — đỡ đau đầu cuối tháng!'),
    ('📊 1 phút cập nhật',                        'Cuối tháng đỡ đau đầu hơn rất nhiều 😊'),
    ('🧾 Đừng để tiền "biến mất"',               'Ghi lại ngay để biết tiền đi đâu 👀'),
    ('⏱️ Ghi ngay 1 giao dịch',                  'Chưa tới 5 giây — làm ngay thôi!'),
    ('💰 Ví hôm nay thế nào rồi?',               'Mở Cashmi kiểm tra nào 👋'),
    ('☀️ Bắt đầu ngày mới!',                     'Hôm nay tiêu ít thôi nha 😄'),
    ('🌅 Chào buổi sáng!',                        'Ghi lại chi tiêu hôm nay chưa?'),
    ('💪 Ngày mới, tài chính mới!',              'Một ngày tiết kiệm bắt đầu từ 1 lần ghi lại 👀'),
    ('🎯 Mục tiêu hôm nay?',                     'Hãy đặt mức chi tiêu hợp lý ngay từ sáng nhé!'),
    ('🔥 Bạn đang có streak liên tiếp!',         'Giữ tiếp nhé — đừng để đứt chuỗi! 💪'),
  ];
  // Trưa: gây tò mò — tỉ lệ mở cao nhất
  static const _defaultNoon = [
    ('👀 Có gì đó không ổn với chi tiêu hôm nay…','Mở app để xem chi tiết!'),
    ('⚠️ Bạn vừa chi nhiều hơn bình thường!',     'Kiểm tra ngay trước khi quá muộn 👀'),
    ('📉 Một khoản chi "lạ" vừa xuất hiện…',      'Mở Cashmi để xem là gì!'),
    ('😳 Bạn có chắc mình kiểm soát được tiền?',  'Xem thử nhé — chỉ 5 giây thôi!'),
    ('🔍 Mở app để xem điều bất ngờ hôm nay!',   'Có thể bạn sẽ ngạc nhiên đấy 😏'),
    ('🍱 Ăn trưa xong rồi…',                      'Ví sao rồi? 😂 Ghi lại đi!'),
    ('💸 Vừa tiêu tiền phải không?',               'Chỉ mất 3 giây để không bị "bay tiền" 💸'),
    ('😏 Biết không?',                             'Người tiết kiệm giỏi đều ghi chép sau bữa trưa!'),
    ('🧾 Giờ này là giờ vàng!',                   'Cập nhật chi tiêu buổi sáng trước khi quên 👌'),
    ('📊 Hôm nay đã tiêu chưa?',                  'Mở Cashmi ghi lại để không bị "bí tiền" cuối tháng!'),
  ];
  // Tối: insight + áp lực nhẹ + gamification
  static const _defaultEvening = [
    ('📉 Bạn đang gần chạm giới hạn chi tiêu!',  'Kiểm tra ngân sách ngay nhé!'),
    ('🚨 Nếu không kiểm tra',                      'Bạn có thể vượt ngân sách hôm nay!'),
    ('📊 Hôm nay bạn tiêu nhiều hơn hôm qua',     'Mở app xem chi tiết nào 🔍'),
    ('📊 70% chi tiêu hôm nay từ 1 danh mục',     'Mở app để biết là danh mục nào!'),
    ('💡 Bạn có thể tiết kiệm thêm nhiều hơn',    'Nếu giảm 1 khoản nhỏ thôi — thử xem!'),
    ('🔍 Bạn thường tiêu nhiều nhất vào buổi tối','Hôm nay thì sao? Xem thử nhé 👀'),
    ('🏆 Chỉ còn 1 bước nữa thôi!',              'Hoàn thành mục tiêu tài chính hôm nay đi!'),
    ('💪 Bạn đang làm tốt hơn hôm qua!',         'Tiếp tục duy trì nhé — bạn giỏi lắm! ⭐'),
    ('🌙 Tổng kết ngày hôm nay:',                 'Hôm nay bạn đã tiêu bao nhiêu?'),
    ('👀 Bạn có chắc không?',                      'Mình không tiêu quá tay hôm nay chứ?'),
  ];

  // ── Dynamic messages loaded from Firestore (admin có thể edit) ──
  static List<(String, String)> _morningMessages = List.from(_defaultMorning);
  static List<(String, String)> _noonMessages    = List.from(_defaultNoon);
  static List<(String, String)> _eveningMessages = List.from(_defaultEvening);

  /// Load messages từ Firestore (admin_config/notification_messages)
  /// Gọi khi app start — nếu lỗi thì dùng default
  static Future<void> loadMessagesFromFirestore() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('admin_config')
          .doc('notification_messages')
          .get();
      if (!doc.exists) return;
      final data = doc.data()!;
      _morningMessages = _parseMessages(data['morning']) ?? List.from(_defaultMorning);
      _noonMessages    = _parseMessages(data['noon'])    ?? List.from(_defaultNoon);
      _eveningMessages = _parseMessages(data['evening']) ?? List.from(_defaultEvening);
    } catch (_) {
      // Dùng default nếu lỗi
    }
  }

  // ── Public getters for admin panel ─────────────────────
  static List<(String,String)> get defaultMorning => List.from(_defaultMorning);
  static List<(String,String)> get defaultNoon    => List.from(_defaultNoon);
  static List<(String,String)> get defaultEvening => List.from(_defaultEvening);

  static List<(String, String)>? _parseMessages(dynamic raw) {
    if (raw == null) return null;
    try {
      final list = raw as List;
      return list.map((item) {
        final m = item as Map;
        return (m['title'] as String? ?? '', m['body'] as String? ?? '');
      }).where((t) => t.$1.isNotEmpty).toList();
    } catch (_) { return null; }
  }

  /// Lưu messages lên Firestore (chỉ admin gọi)
  static Future<void> saveMessagesToFirestore({
    List<(String, String)>? morning,
    List<(String, String)>? noon,
    List<(String, String)>? evening,
  }) async {
    final toMap = (List<(String, String)> msgs) => msgs
        .map((m) => {'title': m.$1, 'body': m.$2})
        .toList();
    await FirebaseFirestore.instance
        .collection('admin_config')
        .doc('notification_messages')
        .set({
      'morning': toMap(morning ?? _morningMessages),
      'noon':    toMap(noon    ?? _noonMessages),
      'evening': toMap(evening ?? _eveningMessages),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ════════════════════════════════════════════════════════
  // INIT
  // ════════════════════════════════════════════════════════
  static Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    try { tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh')); } catch (_) {}
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      ),
    );
    await _plugin.initialize(settings);
    _initialized = true;
  }

  // ════════════════════════════════════════════════════════
  // SCHEDULE — 3 daily reminder slots
  // ════════════════════════════════════════════════════════
  static Future<void> scheduleAllReminders({
    bool enableMorning = true,  int morningHour = 8,  int morningMin = 0,
    bool enableNoon    = true,  int noonHour    = 12, int noonMin    = 0,
    bool enableEvening = true,  int eveningHour = 20, int eveningMin = 0,
  }) async {
    await init();
    await cancelAllReminders();
    if (enableMorning) await _scheduleSlot(_idMorning, morningHour, morningMin, _morningMessages);
    if (enableNoon)    await _scheduleSlot(_idNoon,    noonHour,    noonMin,    _noonMessages);
    if (enableEvening) await _scheduleSlot(_idEvening, eveningHour, eveningMin, _eveningMessages);
  }

  // Legacy single-slot compat
    static Future<void> scheduleDailyReminder({
      required int hour, required int minute, bool hasExpenseToday = false,
    }) async {
      await scheduleAllReminders(
        enableMorning: false, enableNoon: false,
        enableEvening: true, eveningHour: hour, eveningMin: minute,
      );
    }

  // Personalized evening with real spending data
  static Future<void> schedulePersonalizedEvening({int hour = 21, int minute = 0}) async {
    await init();
    await _plugin.cancel(_idEvening);
    String title = '🌙 Tổng kết ngày', body = 'Hôm nay bạn đã tiêu bao nhiêu?';
    try {
      final email = _email;
      if (email != null) {
        final now = DateTime.now();
        final snap = await FirebaseFirestore.instance
            .collection('users').doc(email).collection('transactions')
            .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(DateTime(now.year, now.month, now.day)))
            .where('type', isEqualTo: 'expense').get();
        if (snap.docs.isNotEmpty) {
          double total = 0;
          final catMap = <String, double>{};
          for (final d in snap.docs) {
            final amt = (d['amount'] as num).toDouble();
            total += amt;
            final cat = d['category'] as String? ?? 'Khác';
            catMap[cat] = (catMap[cat] ?? 0) + amt;
          }
          final top = (catMap.entries.toList()..sort((a,b) => b.value.compareTo(a.value))).first.key;
          final picks = [
            ('💸 Hôm nay bạn đã tiêu:', '${_fmt.format(total)}₫ rồi đó 😅'),
            ('📊 Chi tiêu cao nhất:', '$top chiếm nhiều nhất! 😳'),
            ('🔍 Báo cáo hôm nay:', '${snap.docs.length} giao dịch — xem chi tiết nhé!'),
          ];
          final p = picks[_rng.nextInt(picks.length)];
          title = p.$1; body = p.$2;
        }
      }
    } catch (_) {}
    await _plugin.zonedSchedule(
      _idEvening, title, body, _nextTime(hour, minute),
      const NotificationDetails(android: _chReminder),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  // ════════════════════════════════════════════════════════
  // IN-APP EVENTS — write to Firestore + local push
  // ════════════════════════════════════════════════════════

  /// Called after every transaction saved
  static Future<void> onTransactionSaved({
    required double amount,
    required String type,
    required String category,
    required String walletName,
  }) async {
    final isIncome = type == 'income';
    final sign     = isIncome ? '+' : '-';
    final title    = isIncome ? '💰 Thu nhập ghi nhận' : '💸 Chi tiêu ghi nhận';
    final body     = '$sign${_fmt.format(amount)}₫ • $category • $walletName';
    await init();
    await _plugin.show(_idMorning + 99, title, body, const NotificationDetails(android: _chMisc));
    await _saveInApp(
      type: 'transaction',
      title: title,
      body: body,
      icon: isIncome ? 'income' : 'expense',
    );
  }

  /// Called when budget > 80% for a category
  static Future<void> onBudgetWarning({
    required String category,
    required double spent,
    required double budget,
    required bool isOver,
  }) async {
    final pct = (spent / budget * 100).toStringAsFixed(0);
    final title = isOver ? '🔴 Vượt ngân sách: $category' : '⚠️ Sắp đến giới hạn: $category';
    final body  = isOver
        ? 'Đã chi ${_fmt.format(spent)}₫ / ${_fmt.format(budget)}₫ ($pct%)'
        : 'Đã dùng $pct% ngân sách (${ _fmt.format(spent)}₫ / ${_fmt.format(budget)}₫)';
    // Local push
    await init();
    await _plugin.show(_idBudget, title, body, const NotificationDetails(android: _chBudget));
    // In-app
    await _saveInApp(type: isOver ? 'budget_over' : 'budget_warning', title: title, body: body, icon: 'budget');
  }

  /// Called when Gold expires or is expiring
  static Future<void> onGoldExpiry({required int daysLeft}) async {
    final title = daysLeft == 0 ? '⚠️ Gold hết hạn hôm nay!' : '⭐ Gold còn $daysLeft ngày';
    final body  = daysLeft == 0
        ? 'Tài khoản sẽ về Standard. Gia hạn ngay!'
        : 'Gia hạn sớm để không mất tính năng Gold!';
    await init();
    await _plugin.show(_idGold, title, body, const NotificationDetails(android: _chGold));
    await _saveInApp(type: 'gold_expiry', title: title, body: body, icon: 'gold');
  }

  /// Called when savings streak milestone hit
  static Future<void> onStreakMilestone({required int days}) async {
    final title = '🔥 Streak $days ngày!';
    final body  = 'Tuyệt vời! Bạn đã tiết kiệm liên tục $days ngày. Tiếp tục nhé!';
    await init();
    await _plugin.show(_idStreak, title, body, const NotificationDetails(android: _chMisc));
    await _saveInApp(type: 'streak', title: title, body: body, icon: 'streak');
  }

  /// Called when savings goal is completed
  static Future<void> onGoalCompleted({required String goalTitle}) async {
    final title = '🎯 Hoàn thành mục tiêu!';
    final body  = 'Bạn đã đạt mục tiêu "$goalTitle". Chúc mừng! 🎉';
    await init();
    await _plugin.show(_idGoal, title, body, const NotificationDetails(android: _chMisc));
    await _saveInApp(type: 'goal_complete', title: title, body: body, icon: 'goal');
  }

  /// Called on each savings contribution (not completed yet)
  static Future<void> sendProgressNotif({
    required String goalTitle,
    required double current,
    required double target,
    required String pct,
  }) async {
    final title = '💰 Tiến độ mục tiêu: $pct%';
    final body  = '"$goalTitle" — ${_fmt.format(current)}₫ / ${_fmt.format(target)}₫. Cố lên! 💪';
    await init();
    await _plugin.show(_idGoal, title, body, const NotificationDetails(android: _chMisc));
    await _saveInApp(type: 'savings', title: title, body: body, icon: 'savings');
  }

  /// Called when Gold is activated (trial or paid)
  static Future<void> onGoldActivated({required bool isTrial}) async {
    final title = isTrial ? '🎉 Dùng thử Gold 7 ngày!' : '👑 Gold đã kích hoạt!';
    final body  = isTrial
        ? 'Tận hưởng toàn bộ tính năng Gold trong 7 ngày miễn phí.'
        : 'Cảm ơn bạn đã đăng ký Gold. Tận hưởng tất cả tính năng cao cấp!';
    await init();
    await _plugin.show(_idGold, title, body, const NotificationDetails(android: _chGold));
    await _saveInApp(type: 'gold_activated', title: title, body: body, icon: 'gold');
  }

  /// System welcome notification for new users
  static Future<void> sendWelcome() async {
    const title = '👋 Chào mừng đến Cashmi!';
    const body  = 'Bắt đầu quản lý tài chính thông minh ngay hôm nay. Hãy thêm ví đầu tiên nhé!';
    await init();
    await _plugin.show(_idGoal + 1, title, body, const NotificationDetails(android: _chMisc));
    await _saveInApp(type: 'system', title: title, body: body, icon: 'system');
  }

  // ════════════════════════════════════════════════════════
  // FIRESTORE — In-app notification storage
  // ════════════════════════════════════════════════════════
  static Future<void> _saveInApp({
    required String type,
    required String title,
    required String body,
    required String icon,
  }) async {
    try {
      final col = _col;
      if (col == null) return;
      await col.add({
        'type':      type,
        'title':     title,
        'body':      body,
        'icon':      icon,
        'read':      false,
        'extra':     <String, dynamic>{},
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  /// Mark a notification as read
  static Future<void> markRead(String notifId) async {
    try {
      await _col?.doc(notifId).update({'read': true});
    } catch (_) {}
  }

  /// Mark all as read
  static Future<void> markAllRead() async {
    try {
      final snap = await _col?.where('read', isEqualTo: false).get();
      if (snap == null) return;
      final batch = FirebaseFirestore.instance.batch();
      for (final d in snap.docs) batch.update(d.reference, {'read': true});
      await batch.commit();
    } catch (_) {}
  }

  /// Delete a single notification
  static Future<void> deleteNotif(String notifId) async {
    try { await _col?.doc(notifId).delete(); } catch (_) {}
  }

  /// Delete ALL notifications for current user
  static Future<void> deleteAll() async {
    try {
      final col = _col;
      if (col == null) return;
      final snap = await col.get();
      final batch = FirebaseFirestore.instance.batch();
      for (final d in snap.docs) batch.delete(d.reference);
      await batch.commit();
    } catch (_) {}
  }

  /// Stream of notifications (newest first)
  static Stream<QuerySnapshot>? get stream => _col
      ?.orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots();

  /// Unread count stream
  static Stream<int> get unreadCountStream {
    final col = _col;
    if (col == null) return Stream.value(0);
    return col.where('read', isEqualTo: false).snapshots()
        .map((s) => s.docs.length);
  }

  // ════════════════════════════════════════════════════════
  // IMMEDIATE PUSH (dùng cho broadcast từ admin)
  // ════════════════════════════════════════════════════════

  static int _immediateId = 100;

  /// Hiện local push notification ngay lập tức (không schedule)
  /// Dùng khi admin gửi broadcast
  static Future<void> showImmediate({
    required String title,
    required String body,
  }) async {
    await init();
    await _plugin.show(
      _immediateId++,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'cashmi_broadcast', 'Thông báo từ Cashmi',
          channelDescription: 'Thông báo quan trọng từ admin',
          importance: Importance.max,
          priority:   Priority.high,
          playSound:  true,
          enableVibration: true,
          styleInformation: BigTextStyleInformation(''),
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════
  // CANCEL
  // ════════════════════════════════════════════════════════
  static Future<void> cancelReminder()     async { await init(); await _plugin.cancel(_idEvening); }
  static Future<void> cancelAllReminders() async { await init(); await _plugin.cancel(_idMorning); await _plugin.cancel(_idNoon); await _plugin.cancel(_idEvening); }
  static Future<void> cancelAll()          async { await init(); await _plugin.cancelAll(); }

  // ════════════════════════════════════════════════════════
  // HELPERS
  // ════════════════════════════════════════════════════════
  static Future<void> _scheduleSlot(int id, int hour, int min, List<(String, String)> msgs) async {
    final pick = msgs[_rng.nextInt(msgs.length)];
    await _plugin.zonedSchedule(
      id, pick.$1, pick.$2, _nextTime(hour, min),
      const NotificationDetails(android: _chReminder),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static tz.TZDateTime _nextTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var t = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (t.isBefore(now)) t = t.add(const Duration(days: 1));
    return t;
  }

  // Legacy compat
  static Future<void> scheduleGoldExpiryWarning({required int daysLeft}) => onGoldExpiry(daysLeft: daysLeft);
  static Future<void> notifyBudgetOver({required String category, required double spent, required double budget}) =>
      onBudgetWarning(category: category, spent: spent, budget: budget, isOver: true);
}