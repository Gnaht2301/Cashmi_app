import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/money_ai_result.dart';

class MoneyAIService {
  final _db = FirebaseFirestore.instance;

  // ⚠️ FIX: dùng email (document ID) thay vì uid
  String? get _email => FirebaseAuth.instance.currentUser?.email;

  Future<List<Map<String, dynamic>>> _getMonthTx(DateTime month) async {
    if (_email == null) return [];
    final start = DateTime(month.year, month.month, 1);
    final end   = DateTime(month.year, month.month + 1, 1);
    final snap  = await _db
        .collection('users').doc(_email)
        .collection('transactions')
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('date', isLessThan: Timestamp.fromDate(end))
        .get();
    return snap.docs.map((d) => d.data()).toList();
  }

  Future<MoneyAIResult> analyzeCurrentMonth() async {
    final now       = DateTime.now();
    final lastMonth = DateTime(now.year, now.month - 1);

    final results = await Future.wait([_getMonthTx(now), _getMonthTx(lastMonth)]);
    final curTx  = results[0];
    final lastTx = results[1];

    double totalExpense = 0, totalIncome = 0, lastMonthExpense = 0;
    final Map<String, double> catBreakdown = {};

    for (final tx in curTx) {
      final amt  = (tx['amount'] as num).toDouble();
      final type = tx['type'] as String? ?? 'expense';
      final cat  = tx['category'] as String? ?? 'Khác';
      if (type == 'expense') {
        totalExpense += amt;
        catBreakdown[cat] = (catBreakdown[cat] ?? 0) + amt;
      } else {
        totalIncome += amt;
      }
    }

    for (final tx in lastTx) {
      if ((tx['type'] as String? ?? '') == 'expense') {
        lastMonthExpense += (tx['amount'] as num).toDouble();
      }
    }

    String topCat = 'Khác'; double topAmt = 0;
    catBreakdown.forEach((cat, amt) { if (amt > topAmt) { topCat = cat; topAmt = amt; } });
    final topPct = totalExpense > 0 ? (topAmt / totalExpense * 100) : 0.0;

    final pctChange = lastMonthExpense > 0
        ? ((totalExpense - lastMonthExpense) / lastMonthExpense * 100)
        : 0.0;

    final List<double> weekly = [0, 0, 0, 0];
    for (final tx in curTx) {
      if ((tx['type'] as String? ?? '') != 'expense') continue;
      final date = (tx['date'] as Timestamp).toDate();
      final week = ((date.day - 1) / 7).floor().clamp(0, 3);
      weekly[week] += (tx['amount'] as num).toDouble();
    }

    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final daysElapsed = now.day;
    final dailyAvg    = daysElapsed > 0 ? totalExpense / daysElapsed : 0.0;
    final predicted   = dailyAvg * daysInMonth;
    final predSavings = totalIncome - predicted;

    int score = 100;
    if (totalIncome > 0) {
      final ratio = totalExpense / totalIncome;
      if (ratio > 1.0)      score = 30;
      else if (ratio > 0.9) score = 50;
      else if (ratio > 0.7) score = 70;
      else if (ratio > 0.5) score = 85;
      else                  score = 100;
    } else {
      score = totalExpense > 0 ? 40 : 75;
    }

    String insight;
    if (totalExpense == 0) {
      insight = 'Chưa có dữ liệu chi tiêu tháng này.';
    } else if (pctChange > 20) {
      insight = 'Chi tiêu tăng mạnh ${pctChange.toStringAsFixed(0)}% so với tháng trước. Hãy kiểm soát lại!';
    } else if (pctChange > 0) {
      insight = 'Tháng này bạn chi ${topPct.toStringAsFixed(0)}% cho $topCat, tăng ${pctChange.toStringAsFixed(0)}% so với tháng trước.';
    } else if (pctChange < 0) {
      insight = 'Tốt lắm! Bạn đang tiết kiệm hơn ${pctChange.abs().toStringAsFixed(0)}% so với tháng trước 🎉';
    } else {
      insight = 'Danh mục chi tiêu nhiều nhất: $topCat (${topPct.toStringAsFixed(0)}%).';
    }

    String? warning;
    if (predicted > totalIncome && totalIncome > 0) {
      warning = 'Dự báo chi tiêu vượt thu nhập cuối tháng!';
    } else if (pctChange > 30) {
      warning = 'Chi tiêu tháng này tăng đột biến ${pctChange.toStringAsFixed(0)}%';
    }

    final alerts = <SpendingAlert>[];
    catBreakdown.forEach((cat, amt) {
      if (totalExpense > 0 && amt / totalExpense > 0.5) {
        alerts.add(SpendingAlert(type: 'budget', emoji: '⚠️',
            message: 'Bạn đã chi ${(amt / totalExpense * 100).toStringAsFixed(0)}% tổng chi tiêu cho $cat'));
      }
    });
    if (pctChange > 25) alerts.add(SpendingAlert(type: 'spike', emoji: '📈', message: 'Chi tiêu tháng này tăng ${pctChange.toStringAsFixed(0)}% bất thường'));
    if (predSavings > 0) alerts.add(SpendingAlert(type: 'prediction', emoji: '💰', message: 'Dự báo bạn tiết kiệm được ${_fmt(predSavings)}₫ cuối tháng'));

    final suggestedReduction = topAmt - (totalExpense * 0.3);

    return MoneyAIResult(
      score: score, insight: insight, predictedExpense: predicted, warning: warning,
      totalExpense: totalExpense, totalIncome: totalIncome, lastMonthExpense: lastMonthExpense,
      percentChange: pctChange, topCategory: topCat, topCategoryPercent: topPct,
      topCategoryAmount: topAmt, categoryBreakdown: catBreakdown, weeklyExpenses: weekly,
      predictedSavings: predSavings, budgetAlert: warning, alerts: alerts,
      suggestedReduction: suggestedReduction > 0 ? suggestedReduction : 0,
    );
  }

  Future<String> chat(String question, MoneyAIResult context) async {
    final q = question.toLowerCase();

    if (q.contains('chi nhiều') || q.contains('danh mục') || q.contains('nhiều nhất')) {
      final top3 = (context.categoryBreakdown.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(3).toList();
      final lines = top3.asMap().entries.map((e) {
        final pct = context.totalExpense > 0 ? (e.value.value / context.totalExpense * 100).toStringAsFixed(0) : '0';
        return '${e.key + 1}. ${e.value.key}: ${_fmt(e.value.value)}₫ ($pct%)';
      }).join('\n');
      return 'Top danh mục chi tiêu tháng này:\n$lines\n\nDanh mục nhiều nhất là ${context.topCategory} chiếm ${context.topCategoryPercent.toStringAsFixed(0)}% tổng chi tiêu.';
    }

    if (q.contains('tiết kiệm') || q.contains('để dành')) {
      if (context.predictedSavings > 0) {
        return 'Dự báo cuối tháng bạn có thể tiết kiệm được ${_fmt(context.predictedSavings)}₫.\n\nGợi ý: Giảm ${context.topCategory} xuống 30% ngân sách để tăng tiết kiệm thêm ${_fmt(context.suggestedReduction)}₫ 💪';
      } else {
        return 'Tháng này chi tiêu đang vượt thu nhập. Hãy cắt giảm ${context.topCategory} trước — đang chiếm ${context.topCategoryPercent.toStringAsFixed(0)}% tổng chi!';
      }
    }

    if (q.contains('dự đoán') || q.contains('cuối tháng') || q.contains('bao nhiêu')) {
      return 'Dự đoán cuối tháng:\n• Chi tiêu: ~${_fmt(context.predictedExpense)}₫\n• Tiết kiệm: ~${_fmt(context.predictedSavings)}₫\n• Điểm tài chính: ${context.score}/100\n\nDựa trên trung bình ${_fmt(context.totalExpense / DateTime.now().day)}₫/ngày hiện tại.';
    }

    if (q.contains('tháng trước') || q.contains('so sánh')) {
      final up = context.percentChange > 0;
      return 'So với tháng trước:\n• Tháng này: ${_fmt(context.totalExpense)}₫\n• Tháng trước: ${_fmt(context.lastMonthExpense)}₫\n• ${up ? "Tăng 📈" : "Giảm 📉"} ${context.percentChange.abs().toStringAsFixed(1)}%\n\n${up ? "Hãy chú ý kiểm soát chi tiêu hơn nhé!" : "Tuyệt vời! Bạn đang tiết kiệm tốt hơn 🎉"}';
    }

    if (q.contains('điểm') || q.contains('score') || q.contains('đánh giá')) {
      String grade = context.score >= 90 ? 'Xuất sắc 🏆' : context.score >= 75 ? 'Tốt 👍' : context.score >= 55 ? 'Trung bình ⚠️' : 'Cần cải thiện 🔴';
      return 'Điểm tài chính của bạn: ${context.score}/100 — $grade\n\nChi tiêu / Thu nhập = ${context.totalIncome > 0 ? (context.totalExpense / context.totalIncome * 100).toStringAsFixed(0) : "?"}%\nMục tiêu lý tưởng: dưới 70%.';
    }

    if (q.contains('gợi ý') || q.contains('lời khuyên') || q.contains('nên làm')) {
      final tips = <String>[];
      if (context.topCategoryPercent > 40) tips.add('• Giảm chi ${context.topCategory} xuống dưới 30% (~${_fmt(context.suggestedReduction)}₫)');
      if (context.percentChange > 10)       tips.add('• Chi tiêu đang tăng, hãy lập ngân sách cụ thể');
      if (context.predictedSavings <= 0)    tips.add('• Tăng thu nhập hoặc cắt giảm chi tiêu không cần thiết');
      if (context.totalIncome == 0)         tips.add('• Hãy ghi nhận thu nhập để AI phân tích chính xác hơn');
      if (tips.isEmpty)                     tips.add('• Bạn đang quản lý tài chính khá tốt! Duy trì nhé 💪');
      return 'Gợi ý từ AI:\n${tips.join('\n')}';
    }

    return 'Tháng ${DateTime.now().month} của bạn:\n• Chi tiêu: ${_fmt(context.totalExpense)}₫\n• Thu nhập: ${_fmt(context.totalIncome)}₫\n• Danh mục nhiều nhất: ${context.topCategory} (${context.topCategoryPercent.toStringAsFixed(0)}%)\n\nHỏi tôi về: chi tiêu, tiết kiệm, dự đoán, so sánh, gợi ý...';
  }

  String _fmt(double v) {
    if (v >= 1e9) return '${(v / 1e9).toStringAsFixed(1)} tỷ';
    if (v >= 1e6) return '${(v / 1e6).toStringAsFixed(1)}Tr';
    if (v >= 1e3) return '${(v / 1e3).toStringAsFixed(0)}K';
    return v.toStringAsFixed(0);
  }
}