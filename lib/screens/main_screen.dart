import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'statistics_screen.dart';
import '../screens/add_transaction_screen.dart';
import '../screens/savings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_theme.dart';
import '../widgets/admob_banner.dart';
import '../services/notification_service.dart';
import '../l10n/app_localizations.dart';
import '../services/auth_service.dart';
import '../services/gold_subscription_service.dart';
import 'trial_expiry_screen.dart';
import '../models/gold_provider.dart';
import '../models/theme_provider.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({Key? key}) : super(key: key);
  @override State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  // Set true để bật banner quảng cáo (sau này tích hợp AdMob)
  bool _adClosedByUser = false;
  StreamSubscription? _broadcastSub;  // listens for admin broadcasts → local push
  // _showAd is derived: true for free users, false for Gold
  // Initialized from GoldProvider in initState for instant correct state
  bool _showAd = false;

  late final List<Widget> _pages;

  @override
  void dispose() {
    _broadcastSub?.cancel();
    try { context.read<GoldProvider>().removeListener(_onGoldProviderChanged); } catch (_) {}
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _pages = [
      HomeScreen(onAvatarTap: () => setState(() => _currentIndex = 4)),
      const StatisticsScreen(),
      const SavingsScreen(),
      AddTransactionScreen(categories: const ["Ăn uống", "Di chuyển", "Mua sắm", "Giải trí", "Hóa đơn", "Sức khỏe", "Giáo dục"]),
      ProfileScreen(onTabSwitch: (i) => setState(() => _currentIndex = i)),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _init();
      // Listen to GoldProvider - update ad visibility when gold status loads
      context.read<GoldProvider>().addListener(_onGoldProviderChanged);
    });
  }

  Future<void> _init() async {
    await _handleDailyReminder();
    await _checkGoldStatus();
    await _checkTrialExpiry();
    try { await context.read<ThemeProvider>().refreshForUser(); } catch (_) {}
    await NotificationService.loadMessagesFromFirestore();
    _sendWelcomeIfFirst();
    // Lắng nghe broadcast từ admin → hiện local push notification
    _listenAdminBroadcast();
  }

  void _listenAdminBroadcast() {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return;
    _broadcastSub?.cancel();

    // Watch user's own notifications for new ones from admin
    // When a new unread system notification arrives → show local push
    _broadcastSub = FirebaseFirestore.instance
        .collection('users').doc(email).collection('notifications')
        .where('read', isEqualTo: false)
        .where('type', isEqualTo: 'system')
        .orderBy('createdAt', descending: true)
        .limit(1)
        .snapshots()
        .listen((snap) async {
      if (snap.docs.isEmpty) return;
      final doc  = snap.docs.first;
      final data = doc.data();

      // Only show push for docs created in last 30 seconds (new broadcast)
      final ts = (data['createdAt'] as Timestamp?)?.toDate();
      if (ts == null) return;
      if (DateTime.now().difference(ts).inSeconds > 30) return;

      // Show local push notification
      final title = data['title'] as String? ?? 'Cashmi';
      final body  = data['body']  as String? ?? '';
      await NotificationService.init();
      await NotificationService.showImmediate(title: title, body: body);
    });
  }

  Future<void> _sendWelcomeIfFirst() async {
    try {
      final email = FirebaseAuth.instance.currentUser?.email;
      if (email == null) return;
      final prefs = await SharedPreferences.getInstance();
      final key   = 'welcomed_$email';
      if (prefs.getBool(key) == true) return;  // already welcomed
      await prefs.setBool(key, true);
      final name = FirebaseAuth.instance.currentUser?.displayName ??
          email.split('@').first;
      await NotificationService.sendWelcome();
    } catch (_) {}
  }

  Future<void> _checkTrialExpiry() async {
    final result = await GoldTrialService.checkExpiry();
    if (result != null && mounted) {
      // Trial has expired and user has more than free limit wallets
      // Navigate to wallet selection screen
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => TrialExpiryScreen(result: result),
        fullscreenDialog: true,
      ));
    }
  }

  void _onGoldProviderChanged() {
    final p = context.read<GoldProvider>();
    if (p.loading) return; // Still loading, wait
    if (mounted) setState(() {
      _showAd  = !p.isGold && !_adClosedByUser;
    });
  }

  Future<void> _checkGoldStatus() async {
    final isGold = await AuthService().syncGoldFromRank();
    if (mounted) {
      setState(() {
        // Show ad ONLY for free users (non-gold)
        // Don't override if user manually closed the ad
        if (isGold) _showAd = false;   // Gold → never show
        else if (!_adClosedByUser) _showAd = true; // Free → show
      });
      context.read<GoldProvider>().setGold(isGold);
    }
  }

  Future<bool> _hasExpenseToday() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return false;
    final today = DateTime.now();
    final snap = await FirebaseFirestore.instance
        .collection('users').doc(email!).collection('transactions')
        .where('date', isGreaterThanOrEqualTo: DateTime(today.year, today.month, today.day))
        .where('date', isLessThan: DateTime(today.year, today.month, today.day + 1))
        .get();
    return snap.docs.isNotEmpty;
  }

  Future<void> _handleDailyReminder() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('daily_reminder') ?? true;
    if (!enabled) {
      await NotificationService.cancelAllReminders();
      return;
    }
    // Auto-schedule tất cả 3 khung giờ theo prefs đã lưu
    // Sáng: 8:00 | Trưa: 12:00 | Tối: 21:00 (hoặc giờ user đã tự set)
    final mH = prefs.getInt('remind_morning_h') ?? 8;
    final mM = prefs.getInt('remind_morning_m') ?? 0;
    final nH = prefs.getInt('remind_noon_h')    ?? 12;
    final nM = prefs.getInt('remind_noon_m')    ?? 0;
    final eH = prefs.getInt('remind_evening_h') ?? 21;
    final eM = prefs.getInt('remind_evening_m') ?? 0;
    final enMorning = prefs.getBool('remind_morning') ?? true;
    final enNoon    = prefs.getBool('remind_noon')    ?? true;
    final enEvening = prefs.getBool('remind_evening') ?? true;
    await NotificationService.scheduleAllReminders(
      enableMorning: enMorning, morningHour: mH, morningMin: mM,
      enableNoon:    enNoon,    noonHour:    nH, noonMin:    nM,
      enableEvening: enEvening, eveningHour: eH, eveningMin: eM,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        extendBody: false,
        backgroundColor: AppTheme.lightBg,
        body: IndexedStack(index: _currentIndex, children: _pages),

        // ── Bottom area: Ad banner (nếu free) + Nav bar ───
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // AdMob banner — chỉ hiển thị cho free users, ẩn với Gold
            if (_showAd)
              Stack(
                children: [
                  const AdmobBanner(testMode: true),
                  // Nút tắt banner tạm thời
                  Positioned(
                    top: 0, right: 0,
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _showAd = false;
                        _adClosedByUser = true;
                      }),
                      child: Container(
                        width: 20, height: 20,
                        decoration: const BoxDecoration(
                          color: Color(0xFF374151),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close_rounded, color: Colors.white, size: 13),
                      ),
                    ),
                  ),
                ],
              ),
            // Bottom navigation bar
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final l         = AppLocalizations.of(context);
    final isDark    = Theme.of(context).brightness == Brightness.dark;
    final barColor  = isDark ? AppTheme.darkSurface : Colors.white;
    final active    = AppTheme.primary;
    final inactive  = isDark ? Colors.white38 : const Color(0xFFBCC0CC);

    final items = [
      _NavItem(icon: Icons.home_outlined,      activeIcon: Icons.home_rounded,       label: l.navHome),
      _NavItem(icon: Icons.bar_chart_outlined, activeIcon: Icons.bar_chart_rounded,  label: l.navStats),
      _NavItem(icon: Icons.savings_outlined,   activeIcon: Icons.savings_rounded,    label: l.navSavings),
      _NavItem(icon: Icons.add_circle_outline, activeIcon: Icons.add_circle_rounded, label: l.navTransact),
      _NavItem(icon: Icons.person_outline,     activeIcon: Icons.person_rounded,     label: l.navProfile),
    ];

    return BottomAppBar(
      color: barColor,
      elevation: isDark ? 0 : 12,
      shadowColor: Colors.black.withValues(alpha: 0.1),
      padding: EdgeInsets.zero,
      height: 64,
      child: Row(
        children: List.generate(items.length, (i) {
          final isSelected = _currentIndex == i;
          return Expanded(
            child: GestureDetector(
              onTap: () { HapticFeedback.lightImpact(); setState(() => _currentIndex = i); },
              behavior: HitTestBehavior.opaque,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 36, height: 36,
                    decoration: BoxDecoration(
                      color: isSelected ? active.withValues(alpha: 0.12) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(isSelected ? items[i].activeIcon : items[i].icon, size: 22, color: isSelected ? active : inactive),
                  ),
                  const SizedBox(height: 3),
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 200),
                    style: TextStyle(fontFamily: 'Montserrat', fontSize: 9.5, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500, color: isSelected ? active : inactive),
                    child: Text(items[i].label, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

// _AdBannerSlot removed — using AdmobBanner widget instead

class _NavItem {
  final IconData icon, activeIcon;
  final String label;
  const _NavItem({required this.icon, required this.activeIcon, required this.label});
}