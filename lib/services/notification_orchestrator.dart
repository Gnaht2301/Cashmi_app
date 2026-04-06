import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// =======================================================
/// 🔥 CASHMI NOTIFICATION SERVICE (ALL-IN-ONE)
/// =======================================================
class NotificationService {
  static final _fcm = FirebaseMessaging.instance;
  static final _db = FirebaseFirestore.instance;
  static final _plugin = FlutterLocalNotificationsPlugin();

  static const int _reminderId = 999;

  static bool _initialized = false;

  static String? get _email => FirebaseAuth.instance.currentUser?.email;

  static CollectionReference? get _col {
    final e = _email;
    if (e == null) return null;
    return _db.collection('users').doc(e).collection('notifications');
  }

  /// =======================================================
  /// 🚀 INIT FULL SYSTEM
  /// =======================================================
  static Future<void> init() async {
    if (_initialized) return;

    // 🔥 TIMEZONE (fix crash luôn)
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));

    // 🔔 LOCAL NOTIFICATION
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');

    await _plugin.initialize(
      const InitializationSettings(android: android),
      onDidReceiveNotificationResponse: (res) async {
        final payload = res.payload;
        if (payload != null) {
          // có thể xử lý deep link sau
        }
      },
    );

    // 🔐 PERMISSION
    await _fcm.requestPermission();

    // 📩 FCM LISTENER
    FirebaseMessaging.onMessage.listen(_handleFCM);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleFCM);

    _initialized = true;
  }

  /// =======================================================
  /// 📩 HANDLE FCM
  /// =======================================================
  static Future<void> _handleFCM(RemoteMessage msg) async {
    final data = msg.data;

    final title = msg.notification?.title ?? data['title'] ?? '';
    final body  = msg.notification?.body  ?? data['body']  ?? '';

    await push(
      title: title,
      body: body,
      type: _mapType(data['type']),
      extra: data,
    );
  }

  /// =======================================================
  /// 🔔 USER REMINDER (ONLY 1)
  /// =======================================================
  static Future<void> setReminder({
    required int hour,
    required int minute,
  }) async {
    await cancelReminder();

    final now = tz.TZDateTime.now(tz.local);

    var time = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (time.isBefore(now)) {
      time = time.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      _reminderId,
      '🔔 Nhắc nhở',
      'Đừng quên nhập chi tiêu hôm nay!',
      time,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'reminder_channel',
          'Reminder',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      uiLocalNotificationDateInterpretation:
      UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  static Future<void> cancelReminder() async {
    await _plugin.cancel(_reminderId);
  }

  /// =======================================================
  /// 📥 IN-APP NOTIFICATION (FIRESTORE)
  /// =======================================================
  static Future<void> push({
    required String title,
    required String body,
    required AppNotifType type,
    Map<String, dynamic> extra = const {},
  }) async {
    final col = _col;
    if (col == null) return;

    await col.add({
      'title': title,
      'body': body,
      'type': type.name,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
      'extra': extra,
    });
  }

  static Stream<List<AppNotif>> stream() {
    final col = _col;
    if (col == null) return const Stream.empty();

    return col
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map((d) => AppNotif.fromDoc(d)).toList());
  }

  static Stream<int> unreadCount() {
    final col = _col;
    if (col == null) return const Stream.empty();

    return col
        .where('read', isEqualTo: false)
        .snapshots()
        .map((s) => s.docs.length);
  }

  static Future<void> markRead(String id) async {
    await _col?.doc(id).update({'read': true});
  }

  static Future<void> markAllRead() async {
    final snap = await _col?.where('read', isEqualTo: false).get();
    if (snap == null) return;

    final batch = _db.batch();
    for (final d in snap.docs) {
      batch.update(d.reference, {'read': true});
    }
    await batch.commit();
  }

  /// =======================================================
  /// 🎯 TYPE MAP
  /// =======================================================
  static AppNotifType _mapType(String? type) {
    switch (type) {
      case 'transaction':
        return AppNotifType.transaction;
      case 'budget':
        return AppNotifType.budget;
      case 'savings':
        return AppNotifType.savings;
      case 'gold':
        return AppNotifType.gold;
      default:
        return AppNotifType.system;
    }
  }
}

/// =======================================================
/// 🧩 MODEL
/// =======================================================
enum AppNotifType {
  system,
  transaction,
  budget,
  savings,
  gold,
}

class AppNotif {
  final String id, title, body;
  final bool read;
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
      id: doc.id,
      title: d['title'] ?? '',
      body: d['body'] ?? '',
      read: d['read'] ?? false,
      type: _parseType(d['type']),
      extra: Map<String, dynamic>.from(d['extra'] ?? {}),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  static AppNotifType _parseType(String? s) {
    switch (s) {
      case 'transaction':
        return AppNotifType.transaction;
      case 'budget':
        return AppNotifType.budget;
      case 'savings':
        return AppNotifType.savings;
      case 'gold':
        return AppNotifType.gold;
      default:
        return AppNotifType.system;
    }
  }
}