import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;

import 'app_notification_service.dart';

class NotificationEngine {
  static final _db = FirebaseFirestore.instance;
  static final _random = Random();
  static final _plugin = FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  static Map<String, List<Map<String, String>>> _cache = {
    'morning': [],
    'noon': [],
    'evening': [],
  };

  /// ─────────────────────────────────────────
  /// 🚀 INIT (QUAN TRỌNG NHẤT)
  /// ─────────────────────────────────────────
  static Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await _initTimezone();
      await _initNotification();
      await loadMessages();
      await scheduleDaily();
    } catch (e) {
      print("❌ NotificationEngine init error: $e");
    }
  }

  /// ─────────────────────────────────────────
  /// TIMEZONE FIX (FIX CRASH CỦA BẠN)
  /// ─────────────────────────────────────────
  static Future<void> _initTimezone() async {
    try {
      tz.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));
    } catch (e) {
      print("Timezone error: $e");
    }
  }

  /// ─────────────────────────────────────────
  /// INIT LOCAL NOTIFICATION
  /// ─────────────────────────────────────────
  static Future<void> _initNotification() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');

    await _plugin.initialize(
      const InitializationSettings(android: android),
      onDidReceiveNotificationResponse: (res) {
        final slot = res.payload;
        if (slot != null) {
          handleTrigger(slot);
        }
      },
    );
  }

  /// ─────────────────────────────────────────
  /// LOAD FIRESTORE (SAFE + TIMEOUT)
  /// ─────────────────────────────────────────
  static Future<void> loadMessages() async {
    try {
      final doc = await _db
          .collection('admin_config')
          .doc('notification_messages')
          .get()
          .timeout(const Duration(seconds: 5));

      final data = doc.data() ?? {};

      _cache['morning'] = _parse(data['morning']);
      _cache['noon'] = _parse(data['noon']);
      _cache['evening'] = _parse(data['evening']);

      _cache.forEach((k, v) {
        if (v.isEmpty) _cache[k] = _default(k);
      });
    } catch (e) {
      print("⚠️ Load fallback: $e");
      _cache['morning'] = _default('morning');
      _cache['noon'] = _default('noon');
      _cache['evening'] = _default('evening');
    }
  }

  static List<Map<String, String>> _parse(dynamic raw) {
    if (raw == null) return [];
    return (raw as List).map((e) => <String, String>{
      'title': e['title'] ?? '',
      'body': e['body'] ?? '',
    }).toList();
  }

  /// ─────────────────────────────────────────
  /// DEFAULT (fallback)
  /// ─────────────────────────────────────────
  static List<Map<String, String>> _default(String slot) {
    switch (slot) {
      case 'morning':
        return [
          {'title': '🌅 Chào buổi sáng', 'body': 'Nhập chi tiêu hôm nay nhé!'},
          {'title': '☀️ Ngày mới', 'body': 'Kiểm soát tài chính ngay từ sáng!'},
        ];
      case 'noon':
        return [
          {'title': '🍱 Buổi trưa', 'body': 'Bạn đã ghi chi tiêu chưa?'},
        ];
      default:
        return [
          {'title': '🌙 Buổi tối', 'body': 'Tổng kết chi tiêu hôm nay nào!'},
        ];
    }
  }

  /// ─────────────────────────────────────────
  /// RANDOM
  /// ─────────────────────────────────────────
  static Map<String, String>? getRandom(String slot) {
    final list = _cache[slot];
    if (list == null || list.isEmpty) return null;
    return list[_random.nextInt(list.length)];
  }

  /// ─────────────────────────────────────────
  /// SCHEDULE DAILY (CHỈ trigger, không random sẵn)
  /// ─────────────────────────────────────────
  static Future<void> scheduleDaily() async {
    try {
      await _plugin.cancelAll();

      await _schedule("morning", 8, 0, 1);
      await _schedule("noon", 12, 30, 2);
      await _schedule("evening", 20, 0, 3);
    } catch (e) {
      print("Schedule error: $e");
    }
  }

  /// ─────────────────────────────────────────
  /// CORE SCHEDULE
  /// ─────────────────────────────────────────
  static Future<void> _schedule(
      String slot, int hour, int minute, int id) async {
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
      id,
      '',
      '',
      time,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_channel',
          'Daily Notifications',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,


      uiLocalNotificationDateInterpretation:
      UILocalNotificationDateInterpretation.absoluteTime,

      payload: slot,
    );
  }

  /// ─────────────────────────────────────────
  /// TRIGGER REAL RANDOM (XỊN)
  /// ─────────────────────────────────────────
  static Future<void> handleTrigger(String slot) async {
    final msg = getRandom(slot);
    if (msg == null) return;

    try {
      // show notification thật
      await _plugin.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        msg['title'],
        msg['body'],
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'daily_channel',
            'Daily Notifications',
            importance: Importance.max,
            priority: Priority.high,
          ),
        ),
      );

      // lưu vào app
      await AppNotificationService.push(
        title: msg['title']!,
        body: msg['body']!,
        type: AppNotifType.system,
      );
    } catch (e) {
      print("Trigger error: $e");
    }
  }
}