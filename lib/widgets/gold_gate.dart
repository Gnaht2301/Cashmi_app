import 'package:flutter/material.dart';
import '../models/app_theme.dart';
import '../l10n/app_localizations.dart';
import '../screens/gold_plan_screen.dart';

/// GoldGate.show(context)  → bottom sheet nâng cấp + nút navigate tới GoldPlanScreen
/// GoldGate.wrap(...)      → bọc widget Gold-only
class GoldGate {
  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _GoldGateSheet(parentContext: context),
    );
  }

  static Widget wrap({
    required BuildContext context,
    required bool isGold,
    required Widget child,
    VoidCallback? onTap,
  }) {
    if (isGold) return GestureDetector(onTap: onTap, child: child);
    return GestureDetector(
      onTap: () => GoldGate.show(context),
      child: Stack(children: [
        child,
        Positioned.fill(child: Container(
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.04), borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
          child: Center(child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]),
              borderRadius: BorderRadius.circular(AppTheme.radiusFull),
              boxShadow: [BoxShadow(color: Colors.amber.withValues(alpha: 0.4), blurRadius: 8)],
            ),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.lock_rounded, size: 11, color: Colors.white),
              SizedBox(width: 4),
              Text('Gold', style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
            ]),
          )),
        )),
      ]),
    );
  }
}

class _GoldGateSheet extends StatelessWidget {
  final BuildContext parentContext;
  const _GoldGateSheet({required this.parentContext});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0D0A2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
        child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 28),
          Container(
            width: 72, height: 72,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]),
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Colors.amber.withValues(alpha: 0.5), blurRadius: 24, spreadRadius: 4)],
            ),
            child: const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 36),
          ),
          const SizedBox(height: 20),
          Text(l.goldTitle, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(l.goldSubtitle, style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.6), fontSize: 14), textAlign: TextAlign.center),
          const SizedBox(height: 32),

          _featureRow(Icons.auto_awesome_rounded,   const Color(0xFF845EC2), l.goldFeatureAI,     l.goldFeatureAIDesc),
          _featureRow(Icons.bar_chart_rounded,       const Color(0xFF4D96FF), l.goldFeatureExport,  l.goldFeatureExportDesc),
          _featureRow(Icons.widgets_rounded,         const Color(0xFF06B6D4), l.goldFeatureWidget,  l.goldFeatureWidgetDesc),
          _featureRow(Icons.palette_rounded,         const Color(0xFFFF6B6B), l.goldFeatureTheme,   l.goldFeatureThemeDesc),
          _featureRow(Icons.block_rounded,           const Color(0xFF10B981), l.goldFeatureNoAds,   l.goldFeatureNoAdsDesc),
          _featureRow(Icons.account_balance_rounded, const Color(0xFFF59E0B), l.goldFeatureBudget,  l.goldFeatureBudgetDesc),

          const SizedBox(height: 32),

          // ── CTA: Navigate to GoldPlanScreen ─────────
          // ⚠️ FIX: dùng Navigator.push → GoldPlanScreen thay vì chỉ pop
          GestureDetector(
            onTap: () {
              Navigator.pop(context); // đóng sheet trước
              Navigator.push(parentContext, MaterialPageRoute(builder: (_) => const GoldPlanScreen()));
            },
            child: Container(
              width: double.infinity, height: 56,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]),
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                boxShadow: [BoxShadow(color: Colors.amber.withValues(alpha: 0.5), blurRadius: 20, offset: const Offset(0, 8))],
              ),
              child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Text(l.upgradeGold, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
              ])),
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Text(l.isVi ? 'Để sau' : 'Maybe later',
                style: TextStyle(fontFamily: 'Montserrat', color: Colors.white38, fontSize: 13)),
          ),
        ]),
      ),
    );
  }

  Widget _featureRow(IconData icon, Color color, String title, String desc) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(children: [
      Container(width: 44, height: 44, decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: color, size: 22)),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 2),
        Text(desc, style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.5), fontSize: 12)),
      ])),
      const Icon(Icons.check_circle_rounded, color: Color(0xFFFFD700), size: 20),
    ]),
  );
}