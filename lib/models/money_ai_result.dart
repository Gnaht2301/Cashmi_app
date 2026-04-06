class MoneyAIResult {
  final int    score;
  final String insight;
  final double predictedExpense;
  final String? warning;

  final double  totalExpense;
  final double  totalIncome;
  final double  lastMonthExpense;
  final double  percentChange;
  final String  topCategory;
  final double  topCategoryPercent;
  final double  topCategoryAmount;
  final Map<String, double> categoryBreakdown;
  final List<double> weeklyExpenses;
  final double  predictedSavings;
  final String? budgetAlert;
  final List<SpendingAlert> alerts;   // ⚠️ FIX: public class (no underscore)
  final double  suggestedReduction;

  MoneyAIResult({
    required this.score,
    required this.insight,
    required this.predictedExpense,
    this.warning,
    this.totalExpense          = 0,
    this.totalIncome           = 0,
    this.lastMonthExpense      = 0,
    this.percentChange         = 0,
    this.topCategory           = '',
    this.topCategoryPercent    = 0,
    this.topCategoryAmount     = 0,
    this.categoryBreakdown     = const {},
    this.weeklyExpenses        = const [0, 0, 0, 0],
    this.predictedSavings      = 0,
    this.budgetAlert,
    this.alerts                = const [],
    this.suggestedReduction    = 0,
  });
}

/// ⚠️ FIX: public class — accessible from money_ai_screen.dart + money_ai_service.dart
class SpendingAlert {
  final String type;     // 'budget', 'spike', 'prediction'
  final String message;
  final String emoji;
  const SpendingAlert({required this.type, required this.message, required this.emoji});
}