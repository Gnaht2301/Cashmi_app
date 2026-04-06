import 'package:flutter/material.dart';
import '../models/app_theme.dart';
import '../l10n/app_localizations.dart';
import '../services/home_widget_service.dart';
import '../widgets/gold_gate.dart';

class WidgetScreen extends StatefulWidget {
  final bool isGold;
  const WidgetScreen({super.key, required this.isGold});
  @override
  State<WidgetScreen> createState() => _WidgetScreenState();
}

class _WidgetScreenState extends State<WidgetScreen> {
  bool _updating = false;

  // Dùng VoidCallback-compatible wrapper cho gradientButton
  void _onUpdatePressed() {
    if (_updating) return;
    setState(() => _updating = true);
    HomeWidgetService.updateWidget().then((_) {
      if (!mounted) return;
      setState(() => _updating = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Widget updated!',
            style: TextStyle(fontFamily: 'Montserrat')),
        backgroundColor: AppTheme.income,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
      ));
    }).catchError((_) {
      if (mounted) setState(() => _updating = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l    = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: dark ? AppTheme.darkBg : AppTheme.lightBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded,
              color: dark ? Colors.white : const Color(0xFF1F2937)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(l.widgetTitle,
            style: TextStyle(
                fontFamily: 'Montserrat',
                fontWeight: FontWeight.w700,
                color: dark ? Colors.white : const Color(0xFF1F2937))),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Preview card ─────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                boxShadow: AppTheme.elevatedShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.widgets_rounded,
                        color: Colors.white70, size: 16),
                    const SizedBox(width: 6),
                    Text('Cashmi',
                        style: TextStyle(
                            fontFamily: 'Montserrat',
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                    const Spacer(),
                    Text(l.widgetToday,
                        style: TextStyle(
                            fontFamily: 'Montserrat',
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 11)),
                  ]),
                  const SizedBox(height: 12),
                  Text(l.widgetBalance,
                      style: TextStyle(
                          fontFamily: 'Montserrat',
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 12)),
                  const SizedBox(height: 4),
                  const Text('12,500,000 đ',
                      style: TextStyle(
                          fontFamily: 'Montserrat',
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 16),
                  Row(children: [
                    _previewStat('Today', '-150,000 đ', AppTheme.expense),
                    const SizedBox(width: 20),
                    _previewStat('Income', '10,000,000 đ', AppTheme.income),
                  ]),
                ],
              ),
            ),

            const SizedBox(height: 28),

            Text(l.widgetSetup,
                style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: dark ? Colors.white : const Color(0xFF1F2937))),
            const SizedBox(height: 8),
            Text(l.widgetSetupDesc,
                style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 13,
                    color: AppTheme.lightMuted,
                    height: 1.5)),

            const SizedBox(height: 24),

            _step('1', l.isVi ? 'Nhấn giữ màn hình chính' : 'Long-press home screen', dark),
            _step('2', l.isVi ? 'Chọn "Widgets" hoặc "Thêm Widget"' : 'Tap "Widgets" or "Add Widget"', dark),
            _step('3', l.isVi ? 'Tìm kiếm "Cashmi"' : 'Search for "Cashmi"', dark),
            _step('4', l.isVi ? 'Kéo widget ra màn hình chính' : 'Drag widget to home screen', dark),

            const SizedBox(height: 32),

            // ── CTA button ────────────────────────────────
            if (widget.isGold)
              AppTheme.gradientButton(
                label: _updating ? 'Updating...' : l.widgetPin,
                icon: Icons.refresh_rounded,
                onTap: _updating ? null : _onUpdatePressed,
              )
            else
              GestureDetector(
                onTap: () => GoldGate.show(context),
                child: Container(
                  height: 52,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFFFFD700), Color(0xFFFFA500)]),
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.amber.withValues(alpha: 0.4),
                          blurRadius: 16,
                          offset: const Offset(0, 6))
                    ],
                  ),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.workspace_premium_rounded,
                            color: Colors.white, size: 20),
                        const SizedBox(width: 10),
                        Text(l.upgradeGold,
                            style: const TextStyle(
                                fontFamily: 'Montserrat',
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 15)),
                      ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _previewStat(String label, String value, Color color) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: TextStyle(
              fontFamily: 'Montserrat',
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 10)),
      Text(value,
          style: TextStyle(
              fontFamily: 'Montserrat',
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w700)),
    ]);
  }

  Widget _step(String num, String text, bool dark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient, shape: BoxShape.circle),
          child: Center(
              child: Text(num,
                  style: const TextStyle(
                      fontFamily: 'Montserrat',
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12))),
        ),
        const SizedBox(width: 12),
        Text(text,
            style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 14,
                color: dark
                    ? Colors.white70
                    : const Color(0xFF374151))),
      ]),
    );
  }
}