import 'dart:async';
import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/transaction_model.dart';
import 'package:fl_chart/fl_chart.dart';
import '../models/app_theme.dart';
import '../models/theme_provider.dart';
import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firestore_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/budget_progress_bar.dart';
import 'money_ai_screen.dart';
import '../models/wallet_model.dart';
import '../screens/notification_screen.dart';
import '../widgets/gold_gate.dart';
import 'gold_plan_screen.dart';
import '../models/gold_provider.dart';
import '../l10n/app_localizations.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onAvatarTap;
  const HomeScreen({Key? key, required this.onAvatarTap}) : super(key: key);
  @override
  HomeScreenState createState() => HomeScreenState();
}

class CategoryModel {
  final String? id;
  final String name;
  final double budget;
  final String type;
  CategoryModel({this.id, required this.name, required this.budget, required this.type});
  factory CategoryModel.fromMap(Map<String, dynamic> map, String docId) => CategoryModel(
      id: docId, name: map['name'] ?? '', budget: (map['budget'] ?? 0).toDouble(), type: map['type'] ?? 'expense');
  Map<String, dynamic> toMap() => {'name': name, 'budget': budget, 'type': type};
}

class HomeScreenState extends State<HomeScreen> with AutomaticKeepAliveClientMixin {
  final _firestore        = FirebaseFirestore.instance;
  final _firestoreService = FirestoreService();
  final _currencyFmt      = NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);

  String? get _userEmail => FirebaseAuth.instance.currentUser?.email;

  final Map<String, IconData> _catIcons = {
    "Ăn uống":   Icons.restaurant_rounded,
    "Di chuyển":  Icons.directions_car_rounded,
    "Mua sắm":   Icons.shopping_bag_rounded,
    "Giải trí":  Icons.sports_esports_rounded,
    "Hóa đơn":   Icons.receipt_long_rounded,
    "Sức khỏe":  Icons.favorite_rounded,
    "Giáo dục":  Icons.school_rounded,
  };

  String selectedWalletType = "all";
  Map<String, String> walletTypeMap = {};
  double walletTotal = 0;  // sum of all active wallet balances
  Map<String, double> walletTotalByType = {};  // per-type totals for filter
  // Stream subscription for real-time wallet updates
  StreamSubscription? _walletSub;
  List<TransactionModel> transactions = [];
  String? selectedWalletId;
  String name = "";
  bool _nameLoaded = false;
  String? _avatarLocalPath;
  bool isVisible = true;
  bool _isGold = false;  // ← Gold status for gating AI features

  static const _incomeCats = ["Lương", "Thưởng", "Đầu tư", "Bán hàng", "Quà tặng", "Khác"];

  @override
  bool get wantKeepAlive => true;

  Stream<QuerySnapshot> _transactionStream() => _firestoreService.transactionStream();

  Stream<QuerySnapshot> _categoryStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception("Chưa đăng nhập");
    return _firestore.collection('users').doc(_userEmail ?? '').collection('categories')
        .orderBy('order').snapshots();
  }

  List<TransactionModel> _todayExpenses() {
    final now = DateTime.now();
    return transactions.where((t) =>
    t.type == "expense" && t.date.year == now.year &&
        t.date.month == now.month && t.date.day == now.day).toList();
  }

  List<TransactionModel> _monthlyExpenses() {
    final now = DateTime.now();
    return transactions.where((t) =>
    t.type == "expense" && t.date.year == now.year && t.date.month == now.month).toList();
  }

  void _loadWalletTypes() {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return;
    // ⭐ Use real-time stream so new wallets appear immediately
    _walletSub?.cancel();
    _walletSub = _firestore
        .collection('users').doc(_userEmail ?? '').collection('wallets')
        .snapshots()
        .listen((snap) {
      final map   = <String, String>{};
      double total = 0;
      final byType = <String, double>{};
      for (final doc in snap.docs) {
        if (doc.data()['locked'] != true) {
          final wType = doc.data()['type'] as String? ?? 'cash';
          final bal   = (doc.data()['balance'] as num? ?? 0).toDouble();
          map[doc.id] = wType;
          total += bal;
          byType[wType] = (byType[wType] ?? 0) + bal;
        }
      }
      if (mounted) setState(() {
        walletTypeMap     = map;
        walletTotal       = total;
        walletTotalByType = byType;
      });
    });
  }

  Future<void> _loadUserName() async {
    if (_userEmail == null) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final doc  = await _firestore.collection('users').doc(_userEmail ?? '').get();
    final data = doc.data();

    final displayName = data?['displayName'] as String?;
    final nameField   = data?['name'] as String?;

    final firestoreName =
    (displayName != null && displayName.isNotEmpty)
        ? displayName
        : (nameField != null && nameField.isNotEmpty)
        ? nameField
        : null;

    final emailPrefix = user.email?.split('@').first;

    final loaded = firestoreName
        ?? (user.displayName != null && user.displayName!.isNotEmpty
            ? user.displayName!
            : null)
        ?? (emailPrefix != null && emailPrefix.isNotEmpty
            ? emailPrefix
            : 'Bạn');

    final avatarPath = data?['avatarLocalPath'] as String?;
    final isGold     = data?['isGold'] as bool? ?? false;

    if (mounted) {
      setState(() {
        name = loaded;
        _avatarLocalPath = avatarPath;
        _isGold = isGold;
        _nameLoaded = true;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _loadWalletTypes();
    _loadUserName();
    // Listen to GoldProvider for reactive gold status updates
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<GoldProvider>().addListener(_onGoldChanged);
        _isGold = context.read<GoldProvider>().isGold;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _firestoreService.createDefaultCategoriesIfNeeded();
    });
  }

  void _onGoldChanged() {
    final provider = context.read<GoldProvider>();
    if (mounted && provider.isGold != _isGold) {
      setState(() => _isGold = provider.isGold);
    }
  }

  @override
  void dispose() {
    _walletSub?.cancel();
    try { context.read<GoldProvider>().removeListener(_onGoldChanged); } catch (_) {}
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg     = isDark ? AppTheme.darkBg : AppTheme.lightBg;
    return Scaffold(
      backgroundColor: bg,
      body: StreamBuilder<QuerySnapshot>(
        stream: _transactionStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppTheme.primary));
          }
          final docs = snapshot.data?.docs ?? [];
          transactions = docs.map((d) =>
              TransactionModel.fromMap(d.data() as Map<String, dynamic>, d.id)).toList();

          double income = 0, expense = 0;
          for (var t in transactions) {
            final wType = walletTypeMap[t.walletId];
            if (selectedWalletType != "all" && wType != selectedWalletType) continue;
            if (t.type == "income") income += t.amount;
            else expense += t.amount.abs();
          }

          // Recent 5 transactions (filtered)
          final recent = docs
              .map((d) => TransactionModel.fromMap(d.data() as Map<String, dynamic>, d.id))
              .where((t) {
            final wType = walletTypeMap[t.walletId];
            return selectedWalletType == "all" || wType == selectedWalletType;
          })
              .take(5)
              .toList();

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // ── HEADER (giữ nguyên) ───────────────────
              SliverToBoxAdapter(child: _buildHeader(context, income, expense)),

              // ── BODY ─────────────────────────────────
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                sliver: SliverList(delegate: SliverChildListDelegate([

                  // ── Row: Tổng thu / Tổng chi ──────────
                  _buildStatsRow(context, income, expense),
                  const SizedBox(height: 16),

                  // ── Chi tiêu hôm nay + Tuần này ───────
                  _buildInsightRow(context),
                  const SizedBox(height: 20),

                  // ── Ngân sách danh mục ─────────────────
                  _buildBudgetSection(context),
                  const SizedBox(height: 20),

                  // ── Giao dịch gần đây ─────────────────
                  _buildRecentHeader(context, docs.length),
                  const SizedBox(height: 12),
                  if (recent.isEmpty)
                    _buildEmptyTransactions(context)
                  else
                    ...docs.map((doc) {
                      final t = TransactionModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
                      final wType = walletTypeMap[t.walletId];
                      if (selectedWalletType != "all" && wType != selectedWalletType) return const SizedBox.shrink();
                      return Dismissible(
                        key: Key(doc.id),
                        direction: DismissDirection.endToStart,
                        onDismissed: (_) => _firestoreService.deleteTransaction(doc.id),
                        background: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          decoration: BoxDecoration(
                            color: AppTheme.expense.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                          ),
                          child: const Icon(Icons.delete_outline_rounded, color: AppTheme.expense),
                        ),
                        child: _buildTransactionCard(context, t),
                      );
                    }),

                  const SizedBox(height: 100),
                ])),
              ),
            ],
          );
        },
      ),
    );
  }

  // ─── HEADER (KEPT AS-IS) ─────────────────────────────────
  Widget _buildHeader(BuildContext context, double income, double expense) {
    final balance = income - expense;
    final themeP  = context.watch<ThemeProvider>();
    return Container(
      decoration: BoxDecoration(
        gradient: themeP.headerGradient,
        borderRadius: const BorderRadius.only(
          bottomLeft:  Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: Stack(
        children: [
          Positioned(top: -30, right: -20,
              child: Container(width: 180, height: 180,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.06)))),
          Positioned(bottom: 20, left: -40,
              child: Container(width: 140, height: 140,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.04)))),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 52, 20, 24),
            child: Column(children: [
              // Top bar
              Row(children: [
                GestureDetector(
                  onTap: widget.onAvatarTap,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 2)),
                    child: ClipOval(child: _avatarLocalPath != null && _avatarLocalPath!.isNotEmpty
                        ? Image.file(File(_avatarLocalPath!), width: 42, height: 42, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _defaultAvatar())
                        : _defaultAvatar()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_nameLoaded ? "Xin chào, $name! 👋" : "Xin chào! 👋",
                      style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(DateFormat('EEEE, dd/MM/yyyy', 'vi').format(DateTime.now()),
                      style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.65), fontSize: 12)),
                ])),
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationScreen())),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: 0.2))),
                    child: const Icon(Icons.notifications_outlined, color: Colors.white, size: 20),
                  ),
                ),
              ]),

              const SizedBox(height: 24),

              // Balance glass card
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        GestureDetector(
                          onTap: _showWalletTypePicker,
                          child: Row(children: [
                            Text(_getWalletTitle(), style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.8), fontSize: 13, fontWeight: FontWeight.w500)),
                            const SizedBox(width: 4),
                            Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white.withValues(alpha: 0.7), size: 18),
                          ]),
                        ),
                        GestureDetector(
                          onTap: () { HapticFeedback.lightImpact(); setState(() => isVisible = !isVisible); },
                          child: Icon(isVisible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                              color: Colors.white.withValues(alpha: 0.7), size: 20),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      TweenAnimationBuilder<double>(
                        // Use actual wallet balance sum, not income-expense delta
                        tween: Tween(begin: 0, end: _filteredBalance(balance)),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (_, val, __) => Text(
                          isVisible ? _currencyFmt.format(val) : "••••••••••",
                          style: const TextStyle(fontFamily: 'Montserrat', fontSize: 32, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.5),
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Buttons
                      Row(children: [
                        Expanded(child: _buildActionBtn(label: "Thu nhập", icon: Icons.add_rounded, bgColor: AppTheme.income, onTap: () => _showWalletPicker(isIncome: true))),
                        const SizedBox(width: 12),
                        Expanded(child: _buildActionBtn(label: "Chi tiêu", icon: Icons.remove_rounded, bgColor: AppTheme.expense, onTap: () => _showWalletPicker(isIncome: false))),
                      ]),
                      const SizedBox(height: 16),
                      // MoneyAI — Gold only
                      GestureDetector(
                        onTap: () {
                          if (_isGold) {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const MoneyAIScreen()));
                          } else {
                            GoldGate.show(context);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(AppTheme.radiusFull), border: Border.all(color: Colors.white.withValues(alpha: 0.3))),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 16),
                            const SizedBox(width: 8),
                            Text("MoneyAI phân tích", style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.9), fontSize: 13, fontWeight: FontWeight.w600)),
                            const Spacer(),
                            if (!_isGold)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                                child: const Text('Gold', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                              )
                            else
                              Icon(Icons.chevron_right_rounded, color: Colors.white.withValues(alpha: 0.6), size: 18),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _buildActionBtn({required String label, required IconData icon, required Color bgColor, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          boxShadow: [BoxShadow(color: bgColor.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(width: 26, height: 26, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.25), shape: BoxShape.circle),
              child: Icon(icon, color: Colors.white, size: 16)),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  // ─── STATS ROW ───────────────────────────────────────────
  Widget _buildStatsRow(BuildContext context, double income, double expense) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card   = isDark ? AppTheme.darkCard   : Colors.white;
    final shadow = isDark ? <BoxShadow>[] : AppTheme.cardShadow;
    return Row(children: [
      Expanded(child: _StatCard(label: "Tổng thu", value: _currencyFmt.format(income), icon: Icons.trending_up_rounded, color: AppTheme.income, card: card, shadow: shadow, isDark: isDark)),
      const SizedBox(width: 12),
      Expanded(child: _StatCard(label: "Tổng chi", value: _currencyFmt.format(expense), icon: Icons.trending_down_rounded, color: AppTheme.expense, card: card, shadow: shadow, isDark: isDark)),
    ]);
  }

  // ─── INSIGHT ROW: Today + Week ───────────────────────────
  Widget _buildInsightRow(BuildContext context) {
    final isDark      = Theme.of(context).brightness == Brightness.dark;
    final card        = isDark ? AppTheme.darkCard : Colors.white;
    final shadow      = isDark ? <BoxShadow>[] : AppTheme.cardShadow;
    final muted       = isDark ? Colors.white54 : AppTheme.lightMuted;
    final txt         = isDark ? Colors.white : const Color(0xFF1F2937);

    final todayExp    = _todayExpenses();
    final todayTotal  = todayExp.fold(0.0, (s, t) => s + t.amount);
    final todayCount  = todayExp.length;

    // Week spending
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    final weekExp = transactions.where((t) =>
    t.type == "expense" && !t.date.isBefore(DateTime(weekStart.year, weekStart.month, weekStart.day))).toList();
    final weekTotal = weekExp.fold(0.0, (s, t) => s + t.amount);

    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Today card (larger)
      Expanded(
        flex: 3,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), boxShadow: shadow),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 32, height: 32, decoration: BoxDecoration(color: AppTheme.expense.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(9)),
                  child: const Icon(Icons.today_rounded, color: AppTheme.expense, size: 17)),
              const SizedBox(width: 8),
              Text("Hôm nay", style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w600, color: muted)),
            ]),
            const SizedBox(height: 10),
            Text(_currencyFmt.format(todayTotal),
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w800,
                    color: todayTotal > 0 ? AppTheme.expense : txt)),
            const SizedBox(height: 4),
            Text("$todayCount giao dịch", style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: muted)),
          ]),
        ),
      ),
      const SizedBox(width: 12),
      // Week card
      Expanded(
        flex: 3,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), boxShadow: shadow),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 32, height: 32, decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(9)),
                  child: const Icon(Icons.date_range_rounded, color: AppTheme.primary, size: 17)),
              const SizedBox(width: 8),
              Text("Tuần này", style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w600, color: muted)),
            ]),
            const SizedBox(height: 10),
            Text(_currencyFmt.format(weekTotal),
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w800,
                    color: weekTotal > 0 ? AppTheme.primary : txt)),
            const SizedBox(height: 4),
            Text("${weekExp.length} giao dịch", style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: muted)),
          ]),
        ),
      ),
    ]);
  }

  // ─── BUDGET SECTION ──────────────────────────────────────
  Widget _buildBudgetSection(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final txt    = isDark ? Colors.white : const Color(0xFF1F2937);
    final muted  = isDark ? Colors.white54 : AppTheme.lightMuted;

    return StreamBuilder<QuerySnapshot>(
      stream: _categoryStream(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primary)));
        }
        final docs = snap.data?.docs ?? [];
        final isDarkInner = Theme.of(context).brightness == Brightness.dark;
        final cardInner   = isDarkInner ? AppTheme.darkCard : Colors.white;
        final borderInner = isDarkInner ? AppTheme.darkBorder : AppTheme.lightBorder;
        final mutedInner  = isDarkInner ? Colors.white54 : AppTheme.lightMuted;
        final txtInner    = isDarkInner ? Colors.white : const Color(0xFF1F2937);

        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Section header
          Row(children: [
            Text("Ngân sách", style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w700, color: txtInner)),
            const Spacer(),
            // Add button
            GestureDetector(
              onTap: _showAddCategoryDialog,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(gradient: AppTheme.primaryGradient, borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.add_rounded, color: Colors.white, size: 15),
                  SizedBox(width: 4),
                  Text("Thêm", style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 12),

          if (docs.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28),
              decoration: BoxDecoration(color: cardInner, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: borderInner)),
              child: Column(children: [
                Icon(Icons.pie_chart_outline_rounded, size: 40, color: mutedInner.withValues(alpha: 0.4)),
                const SizedBox(height: 10),
                Text("Chưa có danh mục nào", style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w600, color: mutedInner)),
                const SizedBox(height: 4),
                Text("Nhấn Thêm để bắt đầu lập ngân sách", style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: mutedInner.withValues(alpha: 0.7))),
              ]),
            )
          else
            ...docs.map((doc) {
              final cat = CategoryModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
              return _buildCategoryCard(context, cat, doc.id);
            }),
        ]);
      },
    );
  }

  Widget _buildCategoryCard(BuildContext context, CategoryModel cat, String docId) {
    final isDark   = Theme.of(context).brightness == Brightness.dark;
    final card     = isDark ? AppTheme.darkCard : Colors.white;
    final shadow   = isDark ? <BoxShadow>[] : AppTheme.cardShadow;
    final muted    = isDark ? Colors.white54   : AppTheme.lightMuted;
    final txt      = isDark ? Colors.white     : const Color(0xFF1F2937);
    final border   = isDark ? AppTheme.darkBorder : AppTheme.lightBorder;

    final spent    = _monthlyExpenses().where((t) => t.category == cat.name).fold(0.0, (s, t) => s + t.amount.abs());
    final percent  = cat.budget == 0 ? 0.0 : (spent / cat.budget).clamp(0.0, 1.0);
    final isOver   = spent > cat.budget && cat.budget > 0;
    final isWarn   = percent >= 0.8 && !isOver;
    final barColor = isOver ? AppTheme.expense : isWarn ? AppTheme.warning : AppTheme.income;
    final icon     = _catIcons[cat.name] ?? Icons.category_rounded;
    final l = AppLocalizations.of(context);

    return Dismissible(
      key: Key(docId),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        return await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
            title: Text('Xoá "${cat.name}"?', style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700)),
            content: const Text('Danh mục sẽ bị xoá khỏi ngân sách.', style: TextStyle(fontFamily: 'Montserrat')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child:  Text(l.cancel)),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.expense),
                child:  Text(l.delete, style: TextStyle(fontFamily: 'Montserrat')),
              ),
            ],
          ),
        );
      },
      onDismissed: (_) async {
        if (_userEmail == null) return;
        final email = FirebaseAuth.instance.currentUser?.email;
        if (email != null) {
          await _firestore.collection('users').doc(_userEmail ?? '').collection('categories').doc(docId).delete();
        }
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(color: AppTheme.expense.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.delete_outline_rounded, color: AppTheme.expense, size: 22),
          const SizedBox(height: 2),
          Text("Xoá", style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: AppTheme.expense, fontWeight: FontWeight.w700)),
        ]),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          boxShadow: isOver ? [BoxShadow(color: AppTheme.expense.withValues(alpha: 0.15), blurRadius: 16, offset: const Offset(0, 4))] : shadow,
          border: isOver ? Border.all(color: AppTheme.expense.withValues(alpha: 0.3)) : Border.all(color: border.withValues(alpha: 0.5)),
        ),
        child: Column(children: [
          Row(children: [
            Container(width: 40, height: 40, decoration: BoxDecoration(color: barColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(11)),
                child: Icon(icon, color: barColor, size: 20)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cat.name, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 14, color: txt)),
              const SizedBox(height: 2),
              Text(
                cat.budget > 0 ? "${_currencyFmt.format(spent)} / ${_currencyFmt.format(cat.budget)}" : "Chưa đặt hạn mức",
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: muted),
              ),
            ])),
            // Actions: percent badge + edit
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (cat.budget > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: barColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                  child: Text("${(percent * 100).toStringAsFixed(0)}%",
                      style: TextStyle(fontFamily: 'Montserrat', color: barColor, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _showEditCategoryDialog(cat, docId),
                child: Container(padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.edit_outlined, size: 15, color: AppTheme.primary)),
              ),
            ]),
          ]),
          if (cat.budget > 0) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.radiusFull),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: percent),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, val, __) => Stack(children: [
                  Container(height: 7, color: barColor.withValues(alpha: 0.1)),
                  FractionallySizedBox(widthFactor: val, child: Container(height: 7,
                      decoration: BoxDecoration(gradient: LinearGradient(colors: [barColor.withValues(alpha: 0.7), barColor]), borderRadius: BorderRadius.circular(AppTheme.radiusFull)))),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(
                isOver ? "⚠ Vượt ${_currencyFmt.format(spent - cat.budget)}" : isWarn ? "⚠ Sắp vượt hạn mức" : "Còn ${_currencyFmt.format(cat.budget - spent)}",
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: barColor, fontWeight: FontWeight.w600),
              ),
              Text("← vuốt để xoá", style: TextStyle(fontFamily: 'Montserrat', fontSize: 9, color: muted.withValues(alpha: 0.45))),
            ]),
          ],
        ]),
      ),
    );
  }

  // ─── RECENT HEADER ───────────────────────────────────────
  Widget _buildRecentHeader(BuildContext context, int total) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final txt    = isDark ? Colors.white : const Color(0xFF1F2937);
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text("Giao dịch gần đây", style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w700, color: txt)),
      if (total > 0)
        Text("$total giao dịch", style: const TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w600)),
    ]);
  }

  // ─── TRANSACTION CARD ────────────────────────────────────
  Widget _buildTransactionCard(BuildContext context, TransactionModel t) {
    final isDark   = Theme.of(context).brightness == Brightness.dark;
    final card     = isDark ? AppTheme.darkCard : Colors.white;
    final shadow   = isDark ? <BoxShadow>[] : AppTheme.cardShadow;
    final muted    = isDark ? Colors.white54 : AppTheme.lightMuted;
    final txt      = isDark ? Colors.white : const Color(0xFF1F2937);
    final isIncome = t.type == "income";
    final color    = isIncome ? AppTheme.income : AppTheme.expense;
    final icon     = _catIcons[t.category] ?? (isIncome ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), boxShadow: shadow),
      child: Row(children: [
        Container(width: 44, height: 44, decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.category, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 14, color: txt)),
          const SizedBox(height: 3),
          Text(t.note.isEmpty ? DateFormat('dd/MM/yyyy – HH:mm').format(t.date) : t.note,
              style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: muted), overflow: TextOverflow.ellipsis),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text("${isIncome ? '+' : '-'}${_currencyFmt.format(t.amount.abs())}",
              style: TextStyle(fontFamily: 'Montserrat', color: color, fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 3),
          Text(DateFormat('dd/MM').format(t.date), style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: muted)),
        ]),
      ]),
    );
  }

  Widget _buildEmptyTransactions(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted  = isDark ? Colors.white38 : AppTheme.lightMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(children: [
        Container(width: 70, height: 70,
            decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.08), shape: BoxShape.circle),
            child: const Icon(Icons.receipt_long_rounded, color: AppTheme.primary, size: 34)),
        const SizedBox(height: 14),
        Text("Chưa có giao dịch nào", style: TextStyle(fontFamily: 'Montserrat', fontSize: 15, fontWeight: FontWeight.w600, color: muted)),
        const SizedBox(height: 6),
        Text("Nhấn Thu nhập / Chi tiêu để bắt đầu", style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: muted.withValues(alpha: 0.7))),
      ]),
    );
  }

  // ─── WALLET ──────────────────────────────────────────────
  double _filteredBalance(double fallback) {
    if (selectedWalletType == 'all') {
      return walletTotal > 0 ? walletTotal : fallback;
    }
    return walletTotalByType[selectedWalletType] ?? 0;
  }

  void _showWalletTypePicker() {
    final l = AppLocalizations.of(context);
    // Only show wallet types the user actually has
    final existingTypes = walletTypeMap.values.toSet();

    final allTypes = [
      ('cash',    Icons.money_rounded,                  l.isVi ? 'Tiền mặt'    : 'Cash'),
      ('bank',    Icons.account_balance_rounded,        l.isVi ? 'Ngân hàng'   : 'Bank'),
      ('card',    Icons.credit_card_rounded,            l.isVi ? 'Thẻ tín dụng': 'Credit Card'),
      ('ewallet', Icons.phone_android_rounded,          l.isVi ? 'Ví điện tử'  : 'E-Wallet'),
      ('crypto',  Icons.currency_bitcoin_rounded,       'Crypto'),
      ('invest',  Icons.trending_up_rounded,            l.isVi ? 'Đầu tư'      : 'Investment'),
    ];
    final visibleTypes = allTypes.where((t) => existingTypes.contains(t.$1)).toList();
    showModalBottomSheet(context: context, backgroundColor: Colors.transparent,
      builder: (_) => _BottomSheetWrap(
        title: l.isVi ? 'Lọc theo ví' : 'Filter by wallet',
        isDark: Theme.of(context).brightness == Brightness.dark,
        child: Column(children: [
          _walletTypeItem('all', Icons.account_balance_wallet_rounded,
              l.allWallets),
          ...visibleTypes.map((t) => _walletTypeItem(t.$1, t.$2, t.$3)),
        ]),
      ),
    );
  }

  Widget _walletTypeItem(String type, IconData icon, String title) {
    final isSelected = selectedWalletType == type;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isSelected ? AppTheme.primary : (isDark ? Colors.white : const Color(0xFF1F2937));
    return ListTile(
      onTap: () { setState(() => selectedWalletType = type); Navigator.pop(context); },
      leading: Container(width: 40, height: 40,
          decoration: BoxDecoration(color: isSelected ? AppTheme.primary : AppTheme.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: isSelected ? Colors.white : AppTheme.primary, size: 20)),
      title: Text(title, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, color: titleColor)),
      trailing: isSelected ? const Icon(Icons.check_rounded, color: AppTheme.primary) : null,
    );
  }

  String _getWalletTitle() {
    switch (selectedWalletType) {
      case "cash": return "Tiền mặt";
      case "bank": return "Ngân hàng";
      case "card": return "Thẻ";
      default:     return "Tổng số dư";
    }
  }

  Future<void> _showWalletPicker({required bool isIncome}) async {
    if (_userEmail == null) return;
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return;
    final allSnap = await _firestore.collection('users').doc(_userEmail ?? '').collection('wallets').get();
    // Filter out locked wallets from picker
    final snapDocs = allSnap.docs.where((d) => d.data()['locked'] != true).toList();
    if (snapDocs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text("Chưa có ví nào"), backgroundColor: AppTheme.expense,
          behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd))));
      return;
    }
    showModalBottomSheet(context: context, backgroundColor: Colors.transparent,
      builder: (_) => _BottomSheetWrap(title: isIncome ? "Chọn ví nhận tiền" : "Chọn ví thanh toán", isDark: Theme.of(context).brightness == Brightness.dark,
        child: Column(children: snapDocs.map((doc) {
          final data = doc.data();
          final type = data['type'] ?? 'cash';
          final wIcon = type == "bank" ? Icons.account_balance_rounded : type == "card" ? Icons.credit_card_rounded : Icons.account_balance_wallet_rounded;
          return ListTile(
            leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
                child: Icon(wIcon, color: AppTheme.primary, size: 20)),
            title: Text(data['name'], style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600)),
            subtitle: Text(_currencyFmt.format(data['balance'] ?? 0), style: const TextStyle(fontFamily: 'Montserrat', color: AppTheme.lightMuted, fontSize: 12)),
            onTap: () { selectedWalletId = doc.id; Navigator.pop(context); _showAddTransactionSheet(isIncome: isIncome); },
          );
        }).toList()),
      ),
    );
  }

  // ─── ADD TRANSACTION ─────────────────────────────────────
  void _showAddTransactionSheet({required bool isIncome}) {
    final amountCtrl = TextEditingController();
    final noteCtrl   = TextEditingController();
    final color      = isIncome ? AppTheme.income : AppTheme.expense;
    final isDark     = Theme.of(context).brightness == Brightness.dark;
    final sheetBg    = isDark ? AppTheme.darkCard : Colors.white;

    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (ctx) => StreamBuilder<QuerySnapshot>(
        stream: _categoryStream(),
        builder: (ctx, snap) {
          final cats = snap.data?.docs.map((d) => d['name'] as String? ?? '').toList() ?? [];
          String? selCat = cats.isNotEmpty ? cats.first : null;
          return StatefulBuilder(builder: (ctx, setModal) {
            String? selIncomeCat = _incomeCats.first;
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                decoration: BoxDecoration(color: sheetBg, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2))),
                  const SizedBox(height: 20),
                  TextField(
                    controller: amountCtrl, keyboardType: TextInputType.number, autofocus: true,
                    style: TextStyle(fontFamily: 'Montserrat', fontSize: 32, fontWeight: FontWeight.w800, color: color),
                    decoration: InputDecoration(
                      hintText: "0", hintStyle: TextStyle(color: color.withValues(alpha: 0.3), fontSize: 32, fontWeight: FontWeight.w800),
                      prefixText: "₫  ", prefixStyle: TextStyle(fontFamily: 'Montserrat', color: color.withValues(alpha: 0.6), fontSize: 20, fontWeight: FontWeight.w700),
                      filled: true, fillColor: color.withValues(alpha: 0.06),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: color.withValues(alpha: 0.2))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: color, width: 2)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: color.withValues(alpha: 0.2))),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: noteCtrl,
                    style: TextStyle(fontFamily: 'Montserrat', fontSize: 14, color: isDark ? Colors.white : const Color(0xFF1F2937)),
                    decoration: InputDecoration(
                      hintText: "Ghi chú...", hintStyle: TextStyle(fontFamily: 'Montserrat', color: isDark ? Colors.white38 : AppTheme.lightMuted),
                      prefixIcon: const Icon(Icons.edit_note_rounded, size: 20),
                      filled: true, fillColor: isDark ? AppTheme.darkBg : AppTheme.lightBg,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: isDark ? AppTheme.darkBorder : AppTheme.lightBorder)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: isDark ? AppTheme.darkBorder : AppTheme.lightBorder)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.primary, width: 2)),
                    ),
                  ),
                  if (!isIncome && cats.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _catLabel("Danh mục chi tiêu", isDark),
                    const SizedBox(height: 8),
                    SizedBox(height: 40, child: ListView(scrollDirection: Axis.horizontal,
                        children: cats.map((cat) => GestureDetector(onTap: () => setModal(() => selCat = cat), child: _catChip(cat, selCat == cat, AppTheme.expense, isDark))).toList())),
                  ],
                  if (isIncome) ...[
                    const SizedBox(height: 14),
                    _catLabel("Nguồn thu nhập", isDark),
                    const SizedBox(height: 8),
                    SizedBox(height: 40, child: ListView(scrollDirection: Axis.horizontal,
                        children: _incomeCats.map((cat) => GestureDetector(onTap: () => setModal(() => selIncomeCat = cat), child: _catChip(cat, selIncomeCat == cat, AppTheme.income, isDark))).toList())),
                  ],
                  const SizedBox(height: 20),
                  GestureDetector(
                    onTap: () async {
                      final amount = double.tryParse(amountCtrl.text) ?? 0;
                      if (amount <= 0) return;
                      if (!isIncome && selCat == null) return;
                      final wType = walletTypeMap[selectedWalletId!] ?? "cash";
                      await _firestoreService.addTransaction(
                        amount: amount, type: isIncome ? "income" : "expense",
                        category: isIncome ? (selIncomeCat ?? "Thu nhập") : selCat!,
                        note: noteCtrl.text, walletId: selectedWalletId!, walletType: wType,
                      );
                      HapticFeedback.mediumImpact();
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      height: 54,
                      decoration: BoxDecoration(
                        gradient: isIncome ? AppTheme.incomeGradient : AppTheme.expenseGradient,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
                      ),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(isIncome ? Icons.add_rounded : Icons.remove_rounded, color: Colors.white, size: 22),
                        const SizedBox(width: 8),
                        Text(isIncome ? "Lưu thu nhập" : "Lưu chi tiêu",
                            style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 8),
                ]),
              ),
            );
          });
        },
      ),
    );
  }

  Widget _catLabel(String label, bool isDark) => Text(label,
      style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w600, color: isDark ? Colors.white54 : AppTheme.lightMuted));

  Widget _catChip(String label, bool selected, Color activeColor, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: selected ? activeColor : (isDark ? AppTheme.darkBg : AppTheme.lightBg),
        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
        border: Border.all(color: selected ? activeColor : (isDark ? AppTheme.darkBorder : AppTheme.lightBorder)),
      ),
      child: Text(label, style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w600,
          color: selected ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF374151)))),
    );
  }

  // ─── CATEGORY DIALOGS ────────────────────────────────────
  void _showAddCategoryDialog() {
    final nameCtrl  = TextEditingController();
    final limitCtrl = TextEditingController();
    final isDark    = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          decoration: BoxDecoration(color: isDark ? AppTheme.darkCard : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),
            Text("Thêm danh mục", style: TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w700, color: isDark ? Colors.white : const Color(0xFF1F2937))),
            const SizedBox(height: 16),
            _dialogField(nameCtrl, "Tên danh mục", Icons.label_rounded, isDark),
            const SizedBox(height: 12),
            _dialogField(limitCtrl, "Hạn mức ngân sách (₫)", Icons.account_balance_wallet_rounded, isDark, number: true),
            const SizedBox(height: 8),
            // Quick amount chips
            Wrap(spacing: 8, children: [500000, 1000000, 2000000, 3000000, 5000000].map((v) =>
                ActionChip(
                  label: Text(v >= 1000000 ? '${v ~/ 1000000}Tr' : '${v ~/ 1000}K', style: const TextStyle(fontFamily: 'Montserrat', fontSize: 11)),
                  onPressed: () => limitCtrl.text = v.toString(),
                  backgroundColor: AppTheme.primary.withValues(alpha: 0.08),
                  side: BorderSide(color: AppTheme.primary.withValues(alpha: 0.2)),
                )).toList()),
            const SizedBox(height: 16),
            AppTheme.gradientButton(label: "Thêm danh mục", icon: Icons.add_rounded, onTap: () async {
              final n = nameCtrl.text.trim();
              if (n.isEmpty) return;
              await _firestoreService.addCategory(n, double.tryParse(limitCtrl.text) ?? 0);
              Navigator.pop(context);
            }),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  void _showEditCategoryDialog(CategoryModel cat, String docId) {
    final nameCtrl   = TextEditingController(text: cat.name);
    final budgetCtrl = TextEditingController(text: cat.budget > 0 ? cat.budget.toStringAsFixed(0) : '');
    final isDark     = Theme.of(context).brightness == Brightness.dark;
    final l = AppLocalizations.of(context);
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          decoration: BoxDecoration(color: isDark ? AppTheme.darkCard : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: Text("Chỉnh sửa", style: TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w700, color: isDark ? Colors.white : const Color(0xFF1F2937)))),
              // Delete button in edit sheet
              GestureDetector(
                onTap: () async {
                  if (_userEmail == null) return;
                  Navigator.pop(context);
                  final ok = await showDialog<bool>(context: context,
                      builder: (_) => AlertDialog(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
                        title: Text('Xoá "${cat.name}"?', style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700)),
                        content: const Text('Danh mục sẽ bị xoá khỏi ngân sách.', style: TextStyle(fontFamily: 'Montserrat')),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child:  Text(l.cancel)),
                          ElevatedButton(onPressed: () => Navigator.pop(context, true),
                              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.expense),
                              child:  Text(l.delete, style: TextStyle(fontFamily: 'Montserrat'))),
                        ],
                      ));
                  if (ok == true) {
                    final email = FirebaseAuth.instance.currentUser?.email;
                    if (email != null) await _firestore.collection('users').doc(_userEmail ?? '').collection('categories').doc(docId).delete();
                  }
                },
                child: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: AppTheme.expense.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(9)),
                    child: const Icon(Icons.delete_outline_rounded, color: AppTheme.expense, size: 18)),
              ),
            ]),
            const SizedBox(height: 16),
            _dialogField(nameCtrl, "Tên danh mục", Icons.label_rounded, isDark),
            const SizedBox(height: 12),
            _dialogField(budgetCtrl, "Hạn mức ngân sách (₫)", Icons.account_balance_wallet_rounded, isDark, number: true),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [500000, 1000000, 2000000, 3000000, 5000000].map((v) =>
                ActionChip(
                  label: Text(v >= 1000000 ? '${v ~/ 1000000}Tr' : '${v ~/ 1000}K', style: const TextStyle(fontFamily: 'Montserrat', fontSize: 11)),
                  onPressed: () => budgetCtrl.text = v.toString(),
                  backgroundColor: AppTheme.primary.withValues(alpha: 0.08),
                  side: BorderSide(color: AppTheme.primary.withValues(alpha: 0.2)),
                )).toList()),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd))),
                child: Text("Huỷ", style: TextStyle(fontFamily: 'Montserrat', color: isDark ? Colors.white70 : const Color(0xFF374151))),
              )),
              const SizedBox(width: 12),
              Expanded(child: AppTheme.gradientButton(label: "Lưu", onTap: () async {
                await _firestoreService.updateCategory(docId: docId, name: nameCtrl.text.trim(), budget: double.tryParse(budgetCtrl.text) ?? 0);
                Navigator.pop(context);
              })),
            ]),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  Widget _dialogField(TextEditingController ctrl, String label, IconData icon, bool isDark, {bool number = false}) {
    return TextField(
      controller: ctrl,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      style: TextStyle(fontFamily: 'Montserrat', fontSize: 14, color: isDark ? Colors.white : const Color(0xFF1F2937)),
      decoration: InputDecoration(
        labelText: label, prefixIcon: Icon(icon, size: 20),
        filled: true, fillColor: isDark ? AppTheme.darkBg : AppTheme.lightBg,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: isDark ? AppTheme.darkBorder : AppTheme.lightBorder)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: isDark ? AppTheme.darkBorder : AppTheme.lightBorder)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.primary, width: 2)),
      ),
    );
  }

  Widget _defaultAvatar() => Container(width: 42, height: 42, color: Colors.white.withValues(alpha: 0.2),
      child: const Icon(Icons.person_rounded, color: Colors.white60, size: 24));
}

// ─── STAT CARD ───────────────────────────────────────────────
class _StatCard extends StatelessWidget {
  final String label, value; final IconData icon; final Color color;
  final Color card; final List<BoxShadow> shadow; final bool isDark;
  const _StatCard({required this.label, required this.value, required this.icon, required this.color, required this.card, required this.shadow, required this.isDark});
  @override
  Widget build(BuildContext context) {
    final muted = isDark ? Colors.white54 : AppTheme.lightMuted;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), boxShadow: shadow),
      child: Row(children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, color: color, size: 20)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: muted, fontWeight: FontWeight.w500)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w800, color: color), overflow: TextOverflow.ellipsis),
        ])),
      ]),
    );
  }
}

// ─── BOTTOM SHEET WRAPPER ───────────────────────────────────
class _BottomSheetWrap extends StatelessWidget {
  final String title; final Widget child; final bool isDark;
  const _BottomSheetWrap({required this.title, required this.child, required this.isDark});
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: isDark ? AppTheme.darkCard : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2))),
      const SizedBox(height: 20),
      Text(title, style: TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w700, color: isDark ? Colors.white : const Color(0xFF1F2937))),
      const SizedBox(height: 16),
      child,
      const SizedBox(height: 8),
    ]),
  );
}