import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/app_theme.dart';
import '../models/app_config.dart';
import '../services/notification_service.dart';
import '../models/gold_provider.dart';
import '../l10n/app_localizations.dart';
import '../services/gold_subscription_service.dart';

class GoldPlanScreen extends StatefulWidget {
  const GoldPlanScreen({super.key});
  @override State<GoldPlanScreen> createState() => _GoldPlanScreenState();
}

class _GoldPlanScreenState extends State<GoldPlanScreen> {
  String      _selected    = 'yearly';
  bool        _loading     = false;
  bool        _trialLoading = false;
  bool        _isGold      = false;
  int?        _daysLeft;
  String?     _curPlan;
  DateTime?   _endDate;
  List<dynamic> _history   = [];
  TrialStatus _trialStatus = TrialStatus.available;
  int         _trialDays   = 0;
  final _dfmt = DateFormat('dd/MM/yyyy');
  String? get _email => FirebaseAuth.instance.currentUser?.email;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (_email == null) return;
    final doc  = await FirebaseFirestore.instance.collection('users').doc(_email ?? '').get();
    final data = doc.data() ?? {};
    final sub  = data['goldSubscription'] as Map<String, dynamic>?;
    final end  = (sub?['endDate'] as Timestamp?)?.toDate();
    final d    = end != null ? end.difference(DateTime.now()).inDays : null;

    // Load trial status + rank history in parallel
    final results = await Future.wait([
      GoldSubscriptionService.getRankHistory(),
      GoldTrialService.getStatus(),
      GoldTrialService.daysRemaining(),
    ]);

    if (mounted) setState(() {
      _isGold      = data['isGold'] ?? false;
      _curPlan     = sub?['plan'] as String?;
      _endDate     = end;
      _daysLeft    = (d != null && d < 0) ? 0 : d;
      _history     = (results[0] as List).isNotEmpty ? results[0] as List : List.from(sub?['history'] ?? []);
      _trialStatus = results[1] as TrialStatus;
      _trialDays   = results[2] as int;
    });
  }

  Future<void> _activate(bool isRenewal) async {
    setState(() => _loading = true);
    try {
      await GoldSubscriptionService.activateGold(planKey: _selected, isRenewal: isRenewal);
      await _load();
      // ⭐ Notify all screens to refresh gold status
      if (mounted) context.read<GoldProvider>().setGold(true);
      if (mounted) _snack(isRenewal ? '✅ Gia hạn thành công!' : '🎉 Kích hoạt Gold thành công!', AppTheme.income);
      NotificationService.onGoldActivated(isTrial: _selected == 'trial');
    } catch (e) {
      if (mounted) _snack('Lỗi: $e', AppTheme.expense);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _activateTrial() async {
    setState(() => _trialLoading = true);
    try {
      await GoldTrialService.activate();
      await _load();
      // ⭐ Notify all screens to refresh gold status
      if (mounted) context.read<GoldProvider>().setGold(true);
      if (mounted) _snack('🎉 Dùng thử 7 ngày đã kích hoạt! Trải nghiệm Gold ngay.', AppTheme.income);
      NotificationService.onGoldActivated(isTrial: true);
    } catch (e) {
      if (mounted) _snack('$e', AppTheme.expense);
    } finally {
      if (mounted) setState(() => _trialLoading = false);
    }
  }

  void _snack(String msg, Color color) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg, style: const TextStyle(fontFamily: 'Montserrat')),
    backgroundColor: color, behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
  ));

  @override
  Widget build(BuildContext context) {
    final l    = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg   = dark ? AppTheme.darkBg : AppTheme.lightBg;

    return Scaffold(
      backgroundColor: bg,
      body: CustomScrollView(slivers: [

        // ── AppBar ───────────────────────────────────────
        SliverAppBar(
          pinned: true, elevation: 0,
          backgroundColor: const Color(0xFF0D0A2E),
          leading: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: Colors.white), onPressed: () => Navigator.pop(context)),
          title: Text(l.goldTitle, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700)),
          flexibleSpace: Container(decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF0D0A2E), Color(0xFF1A1040)]))),
        ),

        SliverToBoxAdapter(child: Column(children: [

          // ── Hero ─────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 36),
            decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF0D0A2E), Color(0xFF2D1B6E)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
            child: Column(children: [
              Container(
                width: 80, height: 80,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]),
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Colors.amber.withValues(alpha: 0.5), blurRadius: 28, spreadRadius: 4)],
                ),
                child: const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 42),
              ),
              const SizedBox(height: 16),
              Text(l.goldTitle, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(l.goldSubtitle, style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.6), fontSize: 14), textAlign: TextAlign.center),
              if (_isGold && _daysLeft != null) ...[
                const SizedBox(height: 18),
                _statusBadge(),
              ],
            ]),
          ),

          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

              // ── Current sub card ─────────────────────
              if (_isGold && _endDate != null) ...[
                _subCard(dark),
                const SizedBox(height: 24),
              ],

              // ── Free Trial (7 ngày, 1 lần duy nhất) ──
              if (_trialStatus == TrialStatus.available) ...[
                _trialBanner(l, dark),
                const SizedBox(height: 24),
              ] else if (_trialStatus == TrialStatus.active) ...[
                _trialActiveBanner(l, dark),
                const SizedBox(height: 24),
              ],

              // ── Plan selector ─────────────────────
              _section(_isGold ? (l.isVi ? 'Gia hạn thêm' : 'Renew Plan') : (l.isVi ? 'Chọn gói' : 'Choose Plan'), dark),
              const SizedBox(height: 12),
              _planTile('monthly', l.monthly, context.read<AppConfig>().monthlyLabel,
                  l.isVi ? 'Thanh toán mỗi 30 ngày' : 'Billed every 30 days',
                  Icons.calendar_today_rounded, const Color(0xFF6366F1), dark),
              const SizedBox(height: 10),
              _planTile('yearly', l.yearly, context.read<AppConfig>().yearlyLabel,
                  l.isVi ? 'Tiết kiệm ~51% so với monthly' : 'Save ~51% vs monthly',
                  Icons.auto_awesome_rounded, const Color(0xFFFFD700), dark, best: true),
              const SizedBox(height: 24),

              // ── Features ─────────────────────────
              _section(l.isVi ? 'Quyền lợi Gold' : 'Gold Benefits', dark),
              const SizedBox(height: 12),
              _featureRow(l.goldFeatureAI,     Icons.auto_awesome_rounded,        const Color(0xFF845EC2)),
              _featureRow(l.goldFeatureExport, Icons.download_rounded,            const Color(0xFF4D96FF)),
              _featureRow(l.goldFeatureWidget, Icons.widgets_rounded,             const Color(0xFF06B6D4)),
              _featureRow(l.goldFeatureTheme,  Icons.palette_rounded,             const Color(0xFFFF6B6B)),
              _featureRow(l.goldFeatureNoAds,  Icons.block_rounded,               const Color(0xFF10B981)),
              _featureRow(l.goldFeatureBudget, Icons.account_balance_rounded,     const Color(0xFFF59E0B)),
              const SizedBox(height: 28),

              // ── CTA ───────────────────────────────
              _ctaBtn(l),
              const SizedBox(height: 8),
              // ── Cancel subscription (Gold only) ───
              if (_isGold && _curPlan != null && _curPlan != 'trial') ...[
                const SizedBox(height: 20),
                GestureDetector(
                  onTap: () => _confirmCancel(l),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      l.isVi ? '⚠️ Huỷ đăng ký tự động gia hạn' : '⚠️ Cancel auto-renewal',
                      style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: AppTheme.expense.withValues(alpha: 0.7),
                          decoration: TextDecoration.underline, decorationColor: AppTheme.expense.withValues(alpha: 0.5)),
                    ),
                  ),
                ),
              ],

              // ── History from rank sub-collection ──
              if (_history.isNotEmpty) ...[
                const SizedBox(height: 28),
                _section(l.isVi ? 'Lịch sử đăng ký' : 'Subscription History', dark),
                const SizedBox(height: 4),
                const SizedBox(height: 12),
                // Show all (newest first, already sorted by getRankHistory)
                ..._history.map((h) => _historyTile(h, dark)),
              ],

              const SizedBox(height: 80),
            ]),
          ),
        ])),
      ]),
    );
  }

  // ── Status badge ─────────────────────────────────────────
  Widget _statusBadge() {
    final warn = (_daysLeft ?? 99) <= 3;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: warn ? AppTheme.warning.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
        border: Border.all(color: warn ? AppTheme.warning : Colors.white24),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(warn ? Icons.warning_rounded : Icons.check_circle_rounded,
            color: warn ? AppTheme.warning : Colors.greenAccent, size: 16),
        const SizedBox(width: 8),
        Text(warn ? 'Còn $_daysLeft ngày — sắp hết hạn!' : 'Còn $_daysLeft ngày',
            style: TextStyle(fontFamily: 'Montserrat', color: warn ? AppTheme.warning : Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
      ]),
    );
  }

  // ── Current subscription card ─────────────────────────
  Widget _subCard(bool dark) {
    final card = dark ? AppTheme.darkCard : AppTheme.lightSurface;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: dark ? [] : AppTheme.cardShadow,
        border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _badge('ACTIVE', const Color(0xFFFFD700)),
          const SizedBox(width: 10),
          Text(_curPlan == 'yearly' ? 'Gói Hàng Năm' : 'Gói Hàng Tháng',
              style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 15, color: dark ? Colors.white : const Color(0xFF1F2937))),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _chip(Icons.calendar_today_rounded, 'Hết hạn: ${_dfmt.format(_endDate!)}'),
          _chip(Icons.timelapse_rounded, '$_daysLeft ngày còn lại'),
        ]),
      ]),
    );
  }

  Widget _badge(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(gradient: LinearGradient(colors: [color, color.withValues(alpha: 0.7)]), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
    child: Text(text, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
  );

  Widget _chip(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 13, color: AppTheme.primary),
      const SizedBox(width: 6),
      Text(text, style: const TextStyle(fontFamily: 'Montserrat', fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.primary)),
    ]),
  );

  // ── Plan tile ─────────────────────────────────────────
  Widget _planTile(String key, String title, String price, String sub, IconData icon, Color color, bool dark, {bool best = false}) {
    final sel = _selected == key;
    return GestureDetector(
      onTap: () => setState(() => _selected = key),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: sel ? (dark ? color.withValues(alpha: 0.14) : color.withValues(alpha: 0.07)) : (dark ? AppTheme.darkCard : AppTheme.lightSurface),
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          border: Border.all(color: sel ? color : (dark ? AppTheme.darkBorder : AppTheme.lightBorder), width: sel ? 2 : 1),
          boxShadow: sel ? [BoxShadow(color: color.withValues(alpha: 0.22), blurRadius: 14, offset: const Offset(0, 4))] : (dark ? [] : AppTheme.cardShadow),
        ),
        child: Row(children: [
          Container(width: 42, height: 42, decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 22)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(title, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 15, color: dark ? Colors.white : const Color(0xFF1F2937))),
              if (best) ...[
                const SizedBox(width: 8),
                Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: AppTheme.income, borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                    child: const Text('Best', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800))),
              ],
            ]),
            const SizedBox(height: 2),
            Text(sub, style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: dark ? Colors.white54 : AppTheme.lightMuted)),
          ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(price, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w800, fontSize: 14, color: sel ? color : (dark ? Colors.white : const Color(0xFF1F2937)))),
            if (key == 'yearly') Text('≈ 25k/tháng', style: const TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: AppTheme.income, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(width: 10),
          AnimatedContainer(duration: const Duration(milliseconds: 180),
              width: 22, height: 22,
              decoration: BoxDecoration(shape: BoxShape.circle, color: sel ? color : Colors.transparent, border: Border.all(color: sel ? color : (dark ? Colors.white38 : Colors.grey.shade300), width: 2)),
              child: sel ? const Icon(Icons.check, color: Colors.white, size: 14) : null),
        ]),
      ),
    );
  }

  Widget _featureRow(String text, IconData icon, Color color) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(children: [
      Container(width: 36, height: 36, decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 18)),
      const SizedBox(width: 12),
      Text(text, style: TextStyle(fontFamily: 'Montserrat', fontSize: 14, fontWeight: FontWeight.w600, color: Theme.of(context).brightness == Brightness.dark ? Colors.white : const Color(0xFF1F2937))),
      const Spacer(),
      const Icon(Icons.check_circle_rounded, color: Color(0xFFFFD700), size: 20),
    ]),
  );

  // ── CTA button ────────────────────────────────────────
  Widget _ctaBtn(AppLocalizations l) {
    final isRenewal = _isGold;
    final cfg = context.read<AppConfig>();
    final planPrice = _selected == 'yearly' ? cfg.yearlyLabel : cfg.monthlyLabel;
    final label = _loading ? (l.isVi ? 'Đang xử lý...' : 'Processing...')
        : isRenewal ? '${l.isVi ? 'Gia hạn' : 'Renew'} — $planPrice'
        : '${l.isVi ? 'Kích hoạt Gold' : 'Activate Gold'} — $planPrice';

    return GestureDetector(
      onTap: _loading ? null : () => _confirm(isRenewal, l),
      child: Container(
        height: 56, width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]),
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          boxShadow: [BoxShadow(color: Colors.amber.withValues(alpha: 0.45), blurRadius: 18, offset: const Offset(0, 7))],
        ),
        child: Center(child: _loading
            ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
            : Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
        ])),
      ),
    );
  }

  void _confirm(bool isRenewal, AppLocalizations l) {
    final plan = GoldSubscriptionService.plans[_selected]!;
    showModalBottomSheet(context: context, backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFD700), size: 44),
          const SizedBox(height: 12),
          Text(isRenewal ? (l.isVi ? 'Xác nhận gia hạn' : 'Confirm Renewal') : (l.isVi ? 'Xác nhận kích hoạt' : 'Confirm Activation'),
              style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 18)),
          const SizedBox(height: 8),
          Text(
            '${plan.label} — ${plan.priceLabel}${isRenewal ? (l.isVi ? '\n(Thời gian cộng vào ngày hết hạn hiện tại)' : '\n(Time added to current expiry date)') : ''}',
            style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, color: Colors.grey.shade600, height: 1.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(height: 48, decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                  child: Center(child: Text(l.cancel, style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, color: Colors.grey)))),
            )),
            const SizedBox(width: 12),
            Expanded(child: GestureDetector(
              onTap: () { Navigator.pop(context); _activate(isRenewal); },
              child: Container(height: 48, decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]), borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                  child: Center(child: Text(isRenewal ? (l.isVi ? 'Gia hạn' : 'Renew') : (l.isVi ? 'Kích hoạt' : 'Activate'),
                      style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, color: Colors.white)))),
            )),
          ]),
        ]),
      ),
    );
  }

  // ── History tile ──────────────────────────────────────
  Widget _historyTile(dynamic h, bool dark) {
    final start      = (h['startDate']  as Timestamp?)?.toDate();
    final end        = (h['endDate']    as Timestamp?)?.toDate();
    final plan       = h['plan']        as String? ?? '';
    final isRen      = h['isRenewal']   as bool?   ?? false;
    final status     = h['status']      as String? ?? 'active';
    final price      = h['price']       as int?;
    final priceLabel = h['priceLabel']  as String?;

    // Status color & label
    final Color statusColor;
    final String statusText;
    switch (status) {
      case 'active':
        statusColor = AppTheme.income;
        statusText  = 'Đang dùng';
        break;
      case 'expired':
        statusColor = AppTheme.expense;
        statusText  = 'Hết hạn';
        break;
      case 'renewed':
        statusColor = AppTheme.primary;
        statusText  = 'Đã gia hạn';
        break;
      default:
        statusColor = AppTheme.lightMuted;
        statusText  = status;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? AppTheme.darkCard : AppTheme.lightSurface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: status == 'active'
            ? AppTheme.income.withValues(alpha: 0.3)
            : (dark ? AppTheme.darkBorder : AppTheme.lightBorder)),
      ),
      child: Row(children: [
        Container(width: 38, height: 38,
            decoration: BoxDecoration(
                color: (isRen ? AppTheme.primary : const Color(0xFFFFD700)).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(isRen ? Icons.autorenew_rounded : Icons.workspace_premium_rounded,
                color: isRen ? AppTheme.primary : const Color(0xFFFFD700), size: 18)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('${isRen ? 'Gia hạn' : 'Kích hoạt'} — ${plan == 'yearly' ? 'Hàng năm' : 'Hàng tháng'}',
                style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 13,
                    color: dark ? Colors.white : const Color(0xFF1F2937))),
            const Spacer(),
            // Status badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                border: Border.all(color: statusColor.withValues(alpha: 0.3)),
              ),
              child: Text(statusText, style: TextStyle(fontFamily: 'Montserrat', fontSize: 9,
                  fontWeight: FontWeight.w700, color: statusColor)),
            ),
          ]),
          const SizedBox(height: 4),
          if (start != null && end != null)
            Text('${_dfmt.format(start)} → ${_dfmt.format(end)}',
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 11,
                    color: dark ? Colors.white54 : AppTheme.lightMuted)),
          if (priceLabel != null)
            Text(priceLabel,
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 10,
                    color: dark ? Colors.white38 : AppTheme.lightMuted)),
        ])),
      ]),
    );
  }

  // ── Trial Available Banner ────────────────────────────────
  Widget _trialBanner(AppLocalizations l, bool dark) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFF10B981), Color(0xFF059669)],
            begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.35), blurRadius: 20, offset: const Offset(0, 6))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.card_giftcard_rounded, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Dùng thử miễn phí 7 ngày',
                style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 4),
            Text(l.isVi ? 'Trải nghiệm toàn bộ tính năng Gold' : 'Try all Gold features',
                style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.8), fontSize: 11)),
          ])),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          _trialChip(Icons.check_rounded, l.isVi ? 'Không cần thanh toán' : 'No payment needed'),
          const SizedBox(width: 8),
          _trialChip(Icons.timer_rounded, l.isVi ? 'Hết sau 7 ngày' : 'Expires after 7 days'),
        ]),
        const SizedBox(height: 16),
        GestureDetector(
          onTap: _trialLoading ? null : () => _confirmTrial(l),
          child: Container(
            height: 46, width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8, offset: const Offset(0, 3))],
            ),
            child: Center(child: _trialLoading
                ? const CircularProgressIndicator(color: Color(0xFF10B981), strokeWidth: 2)
                : Text(l.isVi ? 'Bắt đầu dùng thử ngay' : 'Start Free Trial',
                style: const TextStyle(fontFamily: 'Montserrat', color: Color(0xFF059669),
                    fontWeight: FontWeight.w800, fontSize: 14))),
          ),
        ),
      ]),
    );
  }

  Widget _trialChip(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: Colors.white, size: 12),
      const SizedBox(width: 4),
      Text(text, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
    ]),
  );

  // ── Trial Active Banner ───────────────────────────────────
  Widget _trialActiveBanner(AppLocalizations l, bool dark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0F2A1F) : const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
      ),
      child: Row(children: [
        Container(
          width: 40, height: 40,
          decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.12), shape: BoxShape.circle),
          child: const Icon(Icons.timer_rounded, color: Color(0xFF10B981), size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Trial đang hoạt động', style: TextStyle(fontFamily: 'Montserrat', color: Color(0xFF059669), fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 2),
          Text(l.isVi ? 'Còn $_trialDays ngày dùng thử' : '$_trialDays days remaining',
              style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: dark ? Colors.white54 : AppTheme.lightMuted)),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
          child: Text('$_trialDays ngày', style: const TextStyle(fontFamily: 'Montserrat', color: Color(0xFF059669), fontWeight: FontWeight.w700, fontSize: 12)),
        ),
      ]),
    );
  }

  void _confirmTrial(AppLocalizations l) {
    showModalBottomSheet(
      context: context, backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          const Icon(Icons.card_giftcard_rounded, color: Color(0xFF10B981), size: 44),
          const SizedBox(height: 12),
          const Text('Xác nhận dùng thử 7 ngày', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 18)),
          const SizedBox(height: 8),
          Text(
            l.isVi
                ? 'Bạn sẽ có 7 ngày trải nghiệm Gold miễn phí.\nSau 7 ngày, tài khoản tự động về Standard.\n⚠️ Chỉ được dùng thử 1 lần duy nhất.'
                : 'You\'ll get \${context.read<AppConfig>().trialDays} days of Gold for free.\nAfter \${context.read<AppConfig>().trialDays} days, account reverts to Standard.\n⚠️ Trial is only available once.',
            style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, color: Colors.grey.shade600, height: 1.6),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(height: 48, decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                  child: Center(child: Text(l.cancel, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, color: Colors.grey)))),
            )),
            const SizedBox(width: 12),
            Expanded(child: GestureDetector(
              onTap: () { Navigator.pop(context); _activateTrial(); },
              child: Container(height: 48, decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]), borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                  child: const Center(child: Text('Bắt đầu dùng thử', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, color: Colors.white, fontSize: 13)))),
            )),
          ]),
        ]),
      ),
    );
  }

  void _confirmCancel(AppLocalizations l) {
    showModalBottomSheet(
      context: context, backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          Container(
            width: 56, height: 56,
            decoration: BoxDecoration(color: AppTheme.expense.withValues(alpha: 0.1), shape: BoxShape.circle),
            child: Icon(Icons.cancel_outlined, color: AppTheme.expense, size: 28),
          ),
          const SizedBox(height: 14),
          Text(l.isVi ? 'Huỷ tự động gia hạn?' : 'Cancel Auto-Renewal?',
              style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 17)),
          const SizedBox(height: 10),
          Text(
            l.isVi
                ? 'Gói của bạn vẫn hoạt động đến ngày hết hạn.\nSau đó tài khoản về Standard.\nBạn có thể đăng ký lại bất kỳ lúc nào.'
                : 'Your plan stays active until the expiry date.\nAfter that, your account returns to Standard.\nYou can resubscribe anytime.',
            style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, color: Colors.grey.shade600, height: 1.6),
            textAlign: TextAlign.center,
          ),
          if (_endDate != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
              child: Text(
                l.isVi ? 'Hết hạn: ${_dfmt.format(_endDate!)}' : 'Expires: ${_dfmt.format(_endDate!)}',
                style: const TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Row(children: [
            Expanded(child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(height: 48,
                  decoration: BoxDecoration(gradient: AppTheme.primaryGradient, borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                  child: Center(child: Text(l.isVi ? 'Giữ Gold 👑' : 'Keep Gold 👑',
                      style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, color: Colors.white)))),
            )),
            const SizedBox(width: 12),
            Expanded(child: GestureDetector(
              onTap: () async {
                Navigator.pop(context);
                // Mark as cancelled (no more auto-renewal)
                if (_email != null) {
                  await FirebaseFirestore.instance.collection('users').doc(_email ?? '').update({
                    'goldSubscription.autoRenew': false,
                    'goldSubscription.cancelledAt': FieldValue.serverTimestamp(),
                  });
                }
                _snack(l.isVi ? 'Đã huỷ tự động gia hạn. Hết hạn: ${_dfmt.format(_endDate ?? DateTime.now())}'
                    : 'Auto-renewal cancelled. Expires: ${_dfmt.format(_endDate ?? DateTime.now())}',
                    Colors.orange);
              },
              child: Container(height: 48,
                  decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                      border: Border.all(color: AppTheme.expense.withValues(alpha: 0.3))),
                  child: Center(child: Text(l.isVi ? 'Huỷ gia hạn' : 'Cancel Renewal',
                      style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, color: AppTheme.expense)))),
            )),
          ]),
        ]),
      ),
    );
  }

  Widget _section(String text, bool dark) => Text(text, style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w700, color: dark ? Colors.white : const Color(0xFF1F2937)));
}