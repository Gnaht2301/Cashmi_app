import 'package:flutter/material.dart';
import 'app_theme.dart';

class BudgetProgressBar extends StatelessWidget {
  final double spent;
  final double budget;
  /// Nếu true → hiển thị text tiếng Anh
  final bool isEn;

  const BudgetProgressBar({
    super.key,
    required this.spent,
    required this.budget,
    this.isEn = false,
  });

  @override
  Widget build(BuildContext context) {
    if (budget <= 0) return const SizedBox();

    final progress   = (spent / budget).clamp(0.0, 1.0);
    final rawPercent = spent / budget;
    final percent    = (rawPercent * 100).clamp(0, 999).toStringAsFixed(0);
    final remaining  = (budget - spent).clamp(0.0, double.infinity);
    final isOver     = rawPercent >= 1;
    final isWarning  = rawPercent >= 0.8;

    final Color barColor = isOver ? AppTheme.expense : isWarning ? AppTheme.warning : AppTheme.income;

    // i18n strings
    final overText   = isEn ? '⚠️ Over budget!'        : '⚠️ Đã vượt ngân sách!';
    final remainText = isEn ? 'Remaining: ${_fmt(remaining)}' : 'Còn lại: ${_fmt(remaining)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Row(children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: barColor, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(_fmt(spent), style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
          ]),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: barColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
            child: Text('$percent%', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 12, color: barColor)),
          ),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.radiusFull),
          child: TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            tween: Tween(begin: 0, end: progress),
            builder: (_, value, __) => Stack(children: [
              Container(height: 8, color: barColor.withValues(alpha: 0.12)),
              FractionallySizedBox(
                widthFactor: value,
                child: Container(
                  height: 8,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [barColor.withValues(alpha: 0.8), barColor]),
                    borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                  ),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isOver ? overText : remainText,
          style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, fontWeight: FontWeight.w500, color: isOver ? AppTheme.expense : AppTheme.lightMuted),
        ),
      ],
    );
  }

  String _fmt(double amount) {
    if (amount >= 1000000) return '${(amount / 1000000).toStringAsFixed(1)}M ₫';
    if (amount >= 1000)    return '${(amount / 1000).toStringAsFixed(0)}K ₫';
    return '${amount.toStringAsFixed(0)} ₫';
  }
}