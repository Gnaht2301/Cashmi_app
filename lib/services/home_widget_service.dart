import 'package:home_widget/home_widget.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class HomeWidgetService {
  static const _appGroupId = 'group.com.cashmi.widget';
  static const _widgetName = 'CashmWidget';

  static final _fmt =
  NumberFormat.compactCurrency(locale: 'vi_VN', symbol: '₫');

  static Future<void> init() async {
    try {
      await HomeWidget.setAppGroupId(_appGroupId);
    } catch (_) {}
  }

  static Future<void> updateWidget() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return;

    try {
      final db = FirebaseFirestore.instance;

      // =========================
      // 💰 TOTAL BALANCE
      // =========================
      double totalBalance = 0;
      final wallets = await db
          .collection('users')
          .doc(email)
          .collection('wallets')
          .get();

      for (final w in wallets.docs) {
        if (w.data()['locked'] != true) {
          totalBalance += (w['balance'] as num? ?? 0).toDouble();
        }
      }

      // =========================
      // 📅 TODAY EXPENSE
      // =========================
      final now = DateTime.now();
      final startDay = DateTime(now.year, now.month, now.day);

      final todaySnap = await db
          .collection('users')
          .doc(email)
          .collection('transactions')
          .where('date',
          isGreaterThanOrEqualTo: Timestamp.fromDate(startDay))
          .where('type', isEqualTo: 'expense')
          .get();

      double todayExpense = 0;
      for (final t in todaySnap.docs) {
        todayExpense += (t['amount'] as num? ?? 0).toDouble();
      }

      // =========================
      // 📊 MONTH DATA
      // =========================
      final startMonth = DateTime(now.year, now.month, 1);

      final monthSnap = await db
          .collection('users')
          .doc(email)
          .collection('transactions')
          .where('date',
          isGreaterThanOrEqualTo: Timestamp.fromDate(startMonth))
          .where('type', isEqualTo: 'expense')
          .get();

      double totalMonthExpense = 0;
      final catMap = <String, double>{};

      for (final t in monthSnap.docs) {
        final amt = (t['amount'] as num).toDouble();
        final cat = t['category'] ?? 'Khác';

        totalMonthExpense += amt;
        catMap[cat] = (catMap[cat] ?? 0) + amt;
      }

      // =========================
      // 🏆 TOP CATEGORY
      // =========================
      final sorted = catMap.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      final topCats = sorted
          .take(3)
          .map((e) => '${e.key}: ${_fmt.format(e.value)}')
          .join('\n');

      // =========================
      // 📊 PERCENT (limit giả)
      // =========================
      double limit = 5000000; // 🔥 bạn có thể lấy từ user settings
      int percent =
      ((totalMonthExpense / limit) * 100).clamp(0, 100).toInt();

      // =========================
      // 💾 SAVE DATA
      // =========================
      await HomeWidget.saveWidgetData<String>(
          'balance', _fmt.format(totalBalance));

      await HomeWidget.saveWidgetData<String>(
          'today_expense', _fmt.format(todayExpense));

      await HomeWidget.saveWidgetData<String>(
          'top_categories', topCats.isEmpty ? '—' : topCats);

      await HomeWidget.saveWidgetData<String>(
          'updated_at',
          '${now.hour}:${now.minute.toString().padLeft(2, '0')}');

      await HomeWidget.saveWidgetData<int>('percent', percent);

      // =========================
      // 🔄 UPDATE WIDGET
      // =========================
      await HomeWidget.updateWidget(
        name: _widgetName,
        androidName: _widgetName,
        iOSName: _widgetName,
      );
    } catch (e) {
      print('[HomeWidget] update failed: $e');
    }
  }
}