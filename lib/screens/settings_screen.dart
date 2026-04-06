import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/notification_service.dart';
import '../models/app_theme.dart';
import '../models/theme_provider.dart';
import '../models/locale_provider.dart';
import '../l10n/app_localizations.dart';
import 'wallets_screen.dart';
import 'investment_screen.dart';
import 'budget_planning_screen.dart';
import 'theme_screen.dart';
import 'admin_screen.dart';
import '../services/admin_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isAdmin       = false;  // from Firestore, not hardcoded
  int  _adminTapCount = 0;

  // ── Notification state ───────────────────────────────────
  bool      _remindMorning  = true;
  bool      _remindNoon     = true;
  bool      _remindEvening  = true;
  TimeOfDay _timeMorning    = const TimeOfDay(hour: 8,  minute: 0);
  TimeOfDay _timeNoon       = const TimeOfDay(hour: 12, minute: 0);
  TimeOfDay _timeEvening    = const TimeOfDay(hour: 21, minute: 0);

  @override
  void initState() {
    super.initState();
    _load();
    // Check admin status from Firestore (server-verified, not hardcoded)
    AdminService.checkIsAdmin().then((v) {
      if (mounted) setState(() => _isAdmin = v);
    });
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _remindMorning = p.getBool('remind_morning') ?? true;
      _remindNoon    = p.getBool('remind_noon')    ?? true;
      _remindEvening = p.getBool('remind_evening') ?? true;
      _timeMorning   = TimeOfDay(hour: p.getInt('remind_morning_h') ?? 8,  minute: p.getInt('remind_morning_m') ?? 0);
      _timeNoon      = TimeOfDay(hour: p.getInt('remind_noon_h')    ?? 12, minute: p.getInt('remind_noon_m')    ?? 0);
      _timeEvening   = TimeOfDay(hour: p.getInt('remind_evening_h') ?? 21, minute: p.getInt('remind_evening_m') ?? 0);
    });
  }

  // Backward-compat getters
  bool get _remind => _remindMorning || _remindNoon || _remindEvening;

  Future<void> _scheduleAll() async {
    await NotificationService.scheduleAllReminders(
      enableMorning:  _remindMorning,
      enableNoon:     _remindNoon,
      enableEvening:  _remindEvening,
      morningHour:    _timeMorning.hour,  morningMin:    _timeMorning.minute,
      noonHour:       _timeNoon.hour,     noonMin:       _timeNoon.minute,
      eveningHour:    _timeEvening.hour,  eveningMin:    _timeEvening.minute,
    );
  }

  Future<void> _toggleSlot(String slot, bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('remind_$slot', v);
    if (!mounted) return;
    setState(() {
      if (slot == 'morning') _remindMorning = v;
      if (slot == 'noon')    _remindNoon    = v;
      if (slot == 'evening') _remindEvening = v;
    });
    if (_remindMorning || _remindNoon || _remindEvening) await _scheduleAll();
    else await NotificationService.cancelAllReminders();
  }

  Future<void> _pickTime(String slot) async {
    final initial = slot == 'morning' ? _timeMorning : slot == 'noon' ? _timeNoon : _timeEvening;
    final t = await showTimePicker(context: context, initialTime: initial);
    if (t == null || !mounted) return;
    final p = await SharedPreferences.getInstance();
    await p.setInt('remind_${slot}_h', t.hour);
    await p.setInt('remind_${slot}_m', t.minute);
    setState(() {
      if (slot == 'morning') _timeMorning = t;
      if (slot == 'noon')    _timeNoon    = t;
      if (slot == 'evening') _timeEvening = t;
    });
    await _scheduleAll();
  }

  // ── Toggle all reminders at once (simple on/off) ────────
  Future<void> _toggleAllReminders(bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('remind_morning', v);
    await p.setBool('remind_noon',    v);
    await p.setBool('remind_evening', v);
    if (!mounted) return;
    setState(() {
      _remindMorning = v;
      _remindNoon    = v;
      _remindEvening = v;
    });
    if (v) await _scheduleAll();
    else   await NotificationService.cancelAllReminders();
  }

  // ── Language picker bottom sheet ─────────────────────────
  void _showLangPicker(AppLocalizations l) {
    final lp = context.read<LocaleProvider>();
    showModalBottomSheet(
      context: context, backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSt) => Container(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          Text(l.language, style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 18)),
          const SizedBox(height: 20),
          _langTile(ctx, l.vietnamese, 'vi', lp),
          const SizedBox(height: 10),
          _langTile(ctx, l.english,    'en', lp),
          const SizedBox(height: 8),
        ]),
      )),
    );
  }

  Widget _langTile(BuildContext ctx, String name, String code, LocaleProvider lp) {
    final sel  = lp.locale.languageCode == code;
    final flag = code == 'vi' ? '🇻🇳' : '🇬🇧';
    return GestureDetector(
      onTap: () { lp.setLocale(Locale(code)); Navigator.pop(ctx); },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: sel ? AppTheme.primary.withValues(alpha: 0.08) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(color: sel ? AppTheme.primary : Colors.grey.shade200, width: sel ? 2 : 1),
        ),
        child: Row(children: [
          Text(flag, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 14),
          Text(name, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 15,
              color: sel ? AppTheme.primary : const Color(0xFF1F2937))),
          const Spacer(),
          if (sel) const Icon(Icons.check_circle_rounded, color: AppTheme.primary, size: 22),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l    = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tp   = context.watch<ThemeProvider>();
    final lp   = context.watch<LocaleProvider>();

    final bg     = dark ? AppTheme.darkBg      : AppTheme.lightBg;
    final card   = dark ? AppTheme.darkCard     : AppTheme.lightSurface;
    final border = dark ? AppTheme.darkBorder   : AppTheme.lightBorder;
    final txt    = dark ? Colors.white          : const Color(0xFF1F2937);
    final muted  = dark ? Colors.white54        : AppTheme.lightMuted;
    // fmtT now handled by _fmtT() method

    return Scaffold(
      backgroundColor: bg,
      body: CustomScrollView(slivers: [
        SliverAppBar(
          backgroundColor: dark ? AppTheme.darkSurface : Colors.white,
          elevation: 0, pinned: true,
          leading: GestureDetector(onTap: () => Navigator.pop(context),
              child: Container(margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.arrow_back_rounded, color: AppTheme.primary, size: 20))),
          title: Text(l.settings, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 18, color: txt)),
        ),

        SliverPadding(padding: const EdgeInsets.all(20),
          sliver: SliverList(delegate: SliverChildListDelegate([

            // ── Features ──────────────────────────────
            _lbl(l.isVi ? 'Tính năng' : 'Features', muted),
            const SizedBox(height: 8),
            _card(dark, card, border, [
              _nav(Icons.account_balance_wallet_outlined, const Color(0xFF6366F1),
                  l.walletsTitle, l.isVi ? 'Tiền mặt, ngân hàng, ví điện tử' : 'Cash, bank, e-wallets',
                  txt, muted, true, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletsScreen()))),
              _nav(Icons.trending_up_rounded, const Color(0xFF845EC2),
                  l.isVi ? 'Danh mục đầu tư' : 'Investments',
                  l.isVi ? 'Crypto, cổ phiếu, vàng...' : 'Crypto, stocks, gold...',
                  txt, muted, true, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InvestmentScreen()))),
              _nav(Icons.pie_chart_outline_rounded, const Color(0xFF10B981),
                  l.isVi ? 'Lập ngân sách AI' : 'AI Budget Planner',
                  l.isVi ? 'Gợi ý thông minh theo thu nhập' : 'Smart suggestions by income',
                  txt, muted, false, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BudgetPlanningScreen()))),
            ]),
            const SizedBox(height: 24),

            // ── Appearance ────────────────────────────
            _lbl(l.isVi ? 'Giao diện' : 'Appearance', muted),
            const SizedBox(height: 8),
            _card(dark, card, border, [
              _toggle(dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded, const Color(0xFF845EC2),
                  l.isVi ? 'Chế độ tối' : 'Dark Mode',
                  dark ? (l.isVi ? 'Đang bật' : 'On') : (l.isVi ? 'Đang tắt' : 'Off'),
                  txt, muted, true,
                  Switch(value: tp.isDark, onChanged: (v) => tp.toggle(v), activeColor: AppTheme.primary)),
              _nav(Icons.palette_outlined, const Color(0xFFF59E0B),
                  l.isVi ? 'Giao diện cao cấp' : 'Premium Themes',
                  l.isVi ? 'Dark Pro, Fintech, Glass UI...' : 'Dark Pro, Fintech, Glass UI...',
                  txt, muted, false, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ThemeScreen())), badge: 'Gold'),
            ]),
            const SizedBox(height: 24),

            // ── Language ──────────────────────────────
            _lbl(l.isVi ? 'Ngôn ngữ & Vùng' : 'Language & Region', muted),
            const SizedBox(height: 8),
            _card(dark, card, border, [
              _nav(Icons.language_rounded, const Color(0xFF4D96FF),
                  l.language, lp.isVi ? l.vietnamese : l.english,
                  txt, muted, true, () => _showLangPicker(l)),
              _nav(Icons.attach_money_rounded, const Color(0xFF10B981),
                  l.isVi ? 'Đơn vị tiền tệ' : 'Currency',
                  'VND — Việt Nam Đồng', txt, muted, false, _soon),
            ]),
            const SizedBox(height: 24),

            // ── Notifications ─────────────────────────
            _lbl(l.notifications, muted),
            const SizedBox(height: 8),
            _card(dark, card, border, [
              // 1. Nút Bật/Tắt toàn bộ hệ thống nhắc nhở (Sáng, Trưa, Tối 20h)
              _toggle(
                Icons.notifications_active_outlined,
                AppTheme.primary,
                l.isVi ? 'Nhắc nhở tự động' : 'Auto Reminders',
                _remind
                    ? (l.isVi ? 'Đang bật ' : 'Enabled ')
                    : (l.isVi ? 'Đã tắt' : 'Disabled'),
                txt,
                muted,
                _remind, // Hiện divider nếu đang bật để ngăn cách với mục dưới
                Switch(
                    value: _remind,
                    onChanged: _toggleAllReminders,
                    activeColor: AppTheme.primary
                ),
              ),

              // 2. Chỉ hiện mục Tùy chỉnh giờ khi người dùng đã bật nhắc nhở
              if (_remind)
                _toggle(
                  Icons.alarm_add_rounded,
                  const Color(0xFF10B981), // Màu xanh lá cho mục cá nhân
                  l.isVi ? 'Giờ nhắc nhở riêng' : 'Custom Reminder',
                  l.isVi ? 'Tùy chỉnh giờ nhắc của bạn' : 'Set your own reminder time',
                  txt,
                  muted,
                  false,
                  GestureDetector(
                    onTap: () => _pickTime('evening'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                      ),
                      child: Text(
                        _fmtT(_timeEvening), // Hiển thị giờ người dùng đã chọn
                        style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF10B981),
                            fontSize: 15
                        ),
                      ),
                    ),
                  ),
                  onTap: () => _pickTime('evening'),
                ),
            ]),
            const SizedBox(height: 24),

            // ── Security ──────────────────────────────
            _lbl(l.isVi ? 'Bảo mật & Quyền riêng tư' : 'Security & Privacy', muted),
            const SizedBox(height: 8),
            _card(dark, card, border, [
              _toggle(Icons.lock_outline_rounded, const Color(0xFFF59E0B),
                  l.isVi ? 'Khoá ứng dụng' : 'App Lock',
                  l.isVi ? 'Dùng FaceID / vân tay' : 'FaceID / fingerprint',
                  txt, muted, true,
                  Switch(value: false, onChanged: (_) => _soon(), activeColor: AppTheme.primary)),
              _nav(Icons.backup_outlined, const Color(0xFF10B981),
                  l.isVi ? 'Sao lưu dữ liệu' : 'Backup Data',
                  l.isVi ? 'Tự động lưu lên Firebase' : 'Auto-save to Firebase',
                  txt, muted, false, _soon),
            ]),

            // ── Admin (only visible to admin accounts) ──
            if (_isAdmin) ...[
              const SizedBox(height: 24),
              _lbl('ADMIN', muted),
              const SizedBox(height: 8),
              _card(dark, card, border, [
                _nav(Icons.admin_panel_settings_rounded, const Color(0xFFFF6B35),
                    'Admin Panel',
                    'Quản lý users, broadcast & cấu hình app',
                    txt, muted, false,
                        () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminScreen()))),
              ]),
            ],
            const SizedBox(height: 100),
          ])),
        ),
      ]),
    );
  }

  String _fmtT(TimeOfDay t) => '${t.hour.toString().padLeft(2,'0')}:${t.minute.toString().padLeft(2,'0')}';

  void _soon() => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: const Text('Tính năng sắp ra mắt ✨', style: TextStyle(fontFamily: 'Montserrat')),
    backgroundColor: AppTheme.primary, behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
  ));

  Widget _lbl(String t, Color c) => Padding(padding: const EdgeInsets.only(left: 2),
      child: Text(t.toUpperCase(), style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: c)));

  Widget _card(bool d, Color c, Color b, List<Widget> children) => Container(
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          border: Border.all(color: b.withValues(alpha: 0.5)), boxShadow: d ? null : AppTheme.cardShadow),
      child: Column(children: children));

  Widget _nav(IconData icon, Color ic, String title, String sub, Color txt, Color muted, bool divider, VoidCallback onTap, {String? badge}) =>
      Column(children: [
        InkWell(onTap: onTap, borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(children: [
                  Container(width: 40, height: 40, decoration: BoxDecoration(color: ic.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: ic, size: 20)),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text(title, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 14, color: txt)),
                      if (badge != null) ...[const SizedBox(width: 8),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFF8C00)]), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                            child: Text(badge, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)))],
                    ]),
                    const SizedBox(height: 2),
                    Text(sub, style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: muted)),
                  ])),
                  Icon(Icons.chevron_right_rounded, color: muted, size: 20),
                ]))),
        if (divider) Divider(height: 1, indent: 70, endIndent: 18, color: muted.withValues(alpha: 0.2)),
      ]);

  Widget _toggle(IconData icon, Color ic, String title, String sub, Color txt, Color muted, bool divider, Widget trailing, {VoidCallback? onTap}) =>
      Column(children: [
        InkWell(onTap: onTap, borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(children: [
                  Container(width: 40, height: 40, decoration: BoxDecoration(color: ic.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: ic, size: 20)),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 14, color: txt)),
                    const SizedBox(height: 2),
                    Text(sub, style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: muted)),
                  ])),
                  trailing,
                ]))),
        if (divider) Divider(height: 1, indent: 70, endIndent: 18, color: muted.withValues(alpha: 0.2)),
      ]);
}