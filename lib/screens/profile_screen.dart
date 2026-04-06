import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../models/app_theme.dart';
import '../models/theme_provider.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../widgets/gold_gate.dart';
import 'account_info_screen.dart';
import 'about_app_screen.dart';
import 'help_screen.dart';
import 'notification_screen.dart';
import 'settings_screen.dart';
import 'widget_screen.dart';
import 'gold_plan_screen.dart';
import 'money_ai_screen.dart';
import 'wallets_screen.dart';
import '../models/gold_provider.dart';
import '../services/admin_service.dart';
import '../services/notification_service.dart';
import 'savings_screen.dart';
import 'statistics_screen.dart';

class ProfileScreen extends StatefulWidget {
  final void Function(int)? onTabSwitch;  // 0=Home,1=Stats,2=Savings,3=AddTx,4=Profile
  const ProfileScreen({super.key, this.onTabSwitch});
  @override State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String  _name    = '';
  bool    _isGold  = false;
  int?    _daysLeft;
  String? _avatarUrl, _avatarLocal;
  String? get _email => FirebaseAuth.instance.currentUser?.email;

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<GoldProvider>().addListener(_onGoldChanged);
      }
    });
  }

  void _onGoldChanged() {
    try {
      final p = context.read<GoldProvider>();
      if (mounted && p.isGold != _isGold) {
        setState(() => _isGold = p.isGold);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    try { context.read<GoldProvider>().removeListener(_onGoldChanged); } catch (_) {}
    super.dispose();
  }

  Future<void> _load() async {
    if (_email == null) return;
    final doc  = await FirebaseFirestore.instance.collection('users').doc(_email!).get();
    final data = doc.data() ?? {};
    final sub  = data['goldSubscription'] as Map<String, dynamic>?;
    final end  = (sub?['endDate'] as Timestamp?)?.toDate();
    final d    = end != null ? end.difference(DateTime.now()).inDays : null;
    final user = FirebaseAuth.instance.currentUser!;
    final fsName = (data['displayName'] as String?)?.isNotEmpty == true ? data['displayName'] as String
        : (data['name'] as String?)?.isNotEmpty == true ? data['name'] as String : null;
    final pfx = user.email?.split('@').first;
    setState(() {
      _name      = fsName ?? (user.displayName?.isNotEmpty == true ? user.displayName! : null) ?? pfx ?? 'User';
      _isGold    = data['isGold'] ?? false;
      _daysLeft  = (d != null && d < 0) ? 0 : d;
      _avatarUrl   = data['avatarUrl']      as String?;
      _avatarLocal = data['avatarLocalPath'] as String?;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l    = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? AppTheme.darkBg : AppTheme.lightBg,
      body: SingleChildScrollView(child: Column(children: [
        _header(context, l, dark),
        const SizedBox(height: 24),
        _menus(context, l, dark),
      ])),
    );
  }

  // ── Header ────────────────────────────────────────────────
  Widget _header(BuildContext context, AppLocalizations l, bool dark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 28),
      decoration: BoxDecoration(
        gradient: context.watch<ThemeProvider>().headerGradient,
        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(32), bottomRight: Radius.circular(32)),
      ),
      child: Column(children: [
        Row(children: [
          // Avatar — Gold crown badge effect
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountInfoScreen())).then((_) => _load()),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 62, height: 62,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _isGold ? const Color(0xFFFFD700) : Colors.white.withValues(alpha: 0.4),
                      width: _isGold ? 3 : 2,
                    ),
                    color: Colors.white.withValues(alpha: 0.15),
                  ),
                  child: ClipOval(child: _avatarLocal?.isNotEmpty == true
                      ? Image.file(File(_avatarLocal!), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.person, color: Colors.white54, size: 32))
                      : _avatarUrl?.isNotEmpty == true
                      ? Image.network(_avatarUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.person, color: Colors.white54, size: 32))
                      : const Icon(Icons.person, color: Colors.white54, size: 32)),
                ),
                // Gold crown badge
                if (_isGold)
                  Positioned(
                    bottom: -4, right: -4,
                    child: Container(
                      width: 22, height: 22,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                        boxShadow: [BoxShadow(color: const Color(0xFFFFD700).withValues(alpha: 0.5), blurRadius: 6)],
                      ),
                      child: const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 13),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_name, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            // Gold badge → tap → GoldPlanScreen
            GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GoldPlanScreen())).then((_) => _load()),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  gradient: _isGold ? const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]) : null,
                  color: _isGold ? null : Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                  border: _isGold ? null : Border.all(color: Colors.white.withValues(alpha: 0.3)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.workspace_premium, size: 13, color: _isGold ? Colors.white : Colors.amber.shade300),
                  const SizedBox(width: 5),
                  Text(
                    _isGold
                        ? (_daysLeft != null ? 'Gold · ${_daysLeft}d' : l.goldMember)
                        : l.upgradeGold,
                    style: TextStyle(fontFamily: 'Montserrat', color: _isGold ? Colors.white : Colors.amber.shade200, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ]),
              ),
            ),
          ])),
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationScreen())),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: 0.2))),
                    child: const Icon(Icons.notifications_outlined, color: Colors.white, size: 20)),
                // Unread badge
                StreamBuilder<int>(
                  stream: NotificationService.unreadCountStream,
                  builder: (_, snap) {
                    final count = snap.data ?? 0;
                    if (count == 0) return const SizedBox();
                    return Positioned(
                      top: -2, right: -2,
                      child: Container(
                        width: 18, height: 18,
                        decoration: const BoxDecoration(color: AppTheme.expense, shape: BoxShape.circle),
                        child: Center(child: Text(count > 9 ? '9+' : '$count',
                            style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800))),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ]),
        const SizedBox(height: 24),
        _statCard(dark),
      ]),
    );
  }

  Widget _statCard(bool dark) {
    final svc = FirestoreService();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(color: dark ? AppTheme.darkCard : Colors.white, borderRadius: BorderRadius.circular(AppTheme.radiusLg), boxShadow: dark ? null : AppTheme.cardShadow, border: dark ? Border.all(color: AppTheme.darkBorder) : null),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        _StatItem(
          label: 'Giao dịch', stream: svc.transactionCount(), icon: Icons.swap_horiz_rounded,
          onTap: () {
            if (widget.onTabSwitch != null) widget.onTabSwitch!(1);  // Stats tab
            else Navigator.push(context, MaterialPageRoute(builder: (_) => const StatisticsScreen()));
          },
        ),
        _VertDiv(),
        _StatItem(
          label: 'Ví', stream: svc.walletCount(), icon: Icons.account_balance_wallet_outlined,
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletsScreen())),
        ),
        _VertDiv(),
        _StatItem(
          label: 'Mục tiêu', stream: svc.goalCount(), icon: Icons.flag_outlined,
          onTap: () {
            if (widget.onTabSwitch != null) widget.onTabSwitch!(2);  // Savings tab
            else Navigator.push(context, MaterialPageRoute(builder: (_) => const SavingsScreen()));
          },
        ),
      ]),
    );
  }

  // ── Menus ──────────────────────────────────────────────────
  Widget _menus(BuildContext context, AppLocalizations l, bool dark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

        // Gold upgrade banner (non-Gold only)
        if (!_isGold) ...[
          _goldBanner(context, l),
          const SizedBox(height: 20),
        ],

        // ── Account ────────────────────────────────
        _sectionLbl(l.accountInfo, dark),
        const SizedBox(height: 8),
        _menuGroup(dark, [
          _ME(Icons.person_outline_rounded, l.accountInfo,
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountInfoScreen())).then((_) => _load())),
          _ME(Icons.notifications_none_rounded, l.notifications,
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationScreen()))),
        ]),
        const SizedBox(height: 20),

        // ── Gold Features ─────────────────────────
        _sectionLbl('Gold', dark),
        const SizedBox(height: 8),
        _goldMenu(context, l, dark),
        const SizedBox(height: 20),

        // ── Settings ──────────────────────────────
        _sectionLbl(l.settings, dark),
        const SizedBox(height: 8),
        _menuGroup(dark, [
          _ME(Icons.settings_outlined,    l.settings,    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()))),
          _ME(Icons.help_outline_rounded, l.helpSupport, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpScreen()))),
          _ME(Icons.info_outline_rounded, l.aboutApp,    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutAppScreen()))),
        ]),
        const SizedBox(height: 28),

        // ── Logout ────────────────────────────────
        GestureDetector(
          onTap: () async {
            final ok = await showDialog<bool>(context: context,
                builder: (_) => AlertDialog(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
                  title: Text(l.logout, style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700)),
                  content: Text('${l.logout}?', style: const TextStyle(fontFamily: 'Montserrat')),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.cancel)),
                    ElevatedButton(onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(backgroundColor: AppTheme.expense),
                        child: Text(l.logout)),
                  ],
                ));
            if (ok == true) {
              // Reset providers so next user starts fresh
              try { context.read<GoldProvider>().setGold(false); } catch (_) {}
              try { await context.read<ThemeProvider>().resetToDefault(); } catch (_) {}
              AdminService.clearCache();  // Clear admin cache
              await AuthService().signOut();
            }
          },
          child: Container(
            height: 52,
            decoration: BoxDecoration(color: AppTheme.expense.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(AppTheme.radiusMd), border: Border.all(color: AppTheme.expense.withValues(alpha: 0.2))),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.logout_rounded, color: AppTheme.expense, size: 20),
              const SizedBox(width: 10),
              Text(l.logout, style: const TextStyle(fontFamily: 'Montserrat', color: AppTheme.expense, fontWeight: FontWeight.w600, fontSize: 15)),
            ]),
          ),
        ),
        const SizedBox(height: 110),
      ]),
    );
  }

  // ── Gold upgrade banner ───────────────────────────────────
  Widget _goldBanner(BuildContext context, AppLocalizations l) {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GoldPlanScreen())).then((_) => _load()),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF1A1040), Color(0xFF2D1B6E)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          boxShadow: [BoxShadow(color: const Color(0xFF6366F1).withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 6))],
        ),
        child: Row(children: [
          Container(width: 48, height: 48,
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]), borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.workspace_premium, color: Colors.white, size: 26)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.upgradeGold, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 4),
            Text(l.goldSubtitle, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white60, fontSize: 12)),
          ])),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
            child: const Text('Gold', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        ]),
      ),
    );
  }

  // ── Gold feature menu ─────────────────────────────────────
  Widget _goldMenu(BuildContext context, AppLocalizations l, bool dark) {
    final entries = [
      _ME(Icons.workspace_premium_rounded, l.isVi ? 'Quản lý gói Gold' : 'Manage Gold Plan',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GoldPlanScreen())).then((_) => _load())),
      _ME(Icons.widgets_rounded, l.goldFeatureWidget,
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => WidgetScreen(isGold: _isGold)))),
      _ME(Icons.auto_awesome_rounded, l.goldFeatureAI,    () {
        if (_isGold) Navigator.push(context, MaterialPageRoute(builder: (_) => const MoneyAIScreen()));
        else GoldGate.show(context);
      }),
      _ME(Icons.download_rounded,     l.goldFeatureExport, () {
        if (_isGold) {
          // Switch to statistics tab to keep bottom nav
          if (widget.onTabSwitch != null) widget.onTabSwitch!(1);
          else Navigator.push(context, MaterialPageRoute(builder: (_) => const StatisticsScreen()));
        } else {
          GoldGate.show(context);
        }
      }),
    ];
    final card = dark ? AppTheme.darkCard : AppTheme.lightSurface;
    return Container(
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          boxShadow: dark ? [] : AppTheme.cardShadow, border: dark ? Border.all(color: AppTheme.darkBorder) : null),
      child: Column(children: List.generate(entries.length, (i) {
        final e = entries[i];
        final isGoldNeeded = i >= 1; // first item always accessible
        return Column(children: [
          ListTile(
            onTap: _isGold || !isGoldNeeded ? e.onTap : () => GoldGate.show(context),
            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
            leading: Container(width: 38, height: 38,
                decoration: BoxDecoration(
                    color: (_isGold || !isGoldNeeded) ? const Color(0xFFFFD700).withValues(alpha: 0.12) : Colors.grey.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10)),
                child: Icon(e.icon, color: (_isGold || !isGoldNeeded) ? const Color(0xFFFFD700) : Colors.grey, size: 20)),
            title: Text(e.title, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 14, color: dark ? Colors.white : const Color(0xFF1F2937))),
            trailing: !_isGold && isGoldNeeded
                ? Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                child: const Text('Gold', style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)))
                : Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400, size: 20),
          ),
          if (i < entries.length - 1) Divider(height: 1, indent: 66, endIndent: 18, color: dark ? AppTheme.darkBorder : AppTheme.lightBorder),
        ]);
      })),
    );
  }

  // ── Regular menu group ────────────────────────────────────
  Widget _menuGroup(bool dark, List<_ME> entries) {
    final card = dark ? AppTheme.darkCard : AppTheme.lightSurface;
    return Container(
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          boxShadow: dark ? [] : AppTheme.cardShadow, border: dark ? Border.all(color: AppTheme.darkBorder) : null),
      child: Column(children: List.generate(entries.length, (i) {
        final e = entries[i];
        return Column(children: [
          ListTile(
            onTap: e.onTap,
            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
            leading: Container(width: 38, height: 38, decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
                child: Icon(e.icon, color: AppTheme.primary, size: 20)),
            title: Text(e.title, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 14, color: dark ? Colors.white : const Color(0xFF1F2937))),
            trailing: Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400, size: 20),
          ),
          if (i < entries.length - 1) Divider(height: 1, indent: 66, endIndent: 18, color: dark ? AppTheme.darkBorder : AppTheme.lightBorder),
        ]);
      })),
    );
  }

  Widget _sectionLbl(String t, bool dark) => Padding(padding: const EdgeInsets.only(bottom: 4),
      child: Text(t.toUpperCase(), style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, fontWeight: FontWeight.w700, color: dark ? Colors.white38 : AppTheme.lightMuted, letterSpacing: 1.2)));
}

class _ME { final IconData icon; final String title; final VoidCallback? onTap; const _ME(this.icon, this.title, this.onTap); }
class _StatItem extends StatelessWidget {
  final String label; final Stream<int> stream; final IconData icon;
  final VoidCallback? onTap;
  const _StatItem({required this.label, required this.stream, required this.icon, this.onTap});
  @override Widget build(BuildContext context) {
    final isDk = Theme.of(context).brightness == Brightness.dark;
    return StreamBuilder<int>(stream: stream, builder: (_, s) =>
        GestureDetector(
          onTap: onTap,
          child: Column(children: [
            Container(
                width: 40, height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: isDk ? 0.15 : 0.08),
                  shape: BoxShape.circle,
                  border: onTap != null ? Border.all(color: AppTheme.primary.withValues(alpha: 0.25)) : null,
                ),
                child: Icon(icon, color: AppTheme.primary, size: 20)),
            const SizedBox(height: 8),
            Text('${s.data ?? 0}', style: TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w800, color: isDk ? Colors.white : const Color(0xFF1F2937))),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: isDk ? Colors.white54 : AppTheme.lightMuted)),
          ]),
        )
    );
  }
}
class _VertDiv extends StatelessWidget {
  @override Widget build(BuildContext context) => Container(width: 1, height: 60, color: AppTheme.lightBorder);
}