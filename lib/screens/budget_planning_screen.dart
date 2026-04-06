import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../models/app_theme.dart';
import '../services/app_notification_service.dart';
import '../l10n/app_localizations.dart';

class BudgetPlanningScreen extends StatefulWidget {
  const BudgetPlanningScreen({super.key});
  @override State<BudgetPlanningScreen> createState() => _BudgetPlanningScreenState();
}

class _BudgetPlanningScreenState extends State<BudgetPlanningScreen> {
  final _db  = FirebaseFirestore.instance;
  final _fmt = NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);
  String? get _email => FirebaseAuth.instance.currentUser?.email;

  double _income = 0;
  final _incomeCtrl   = TextEditingController();
  bool  _editIncome   = false;

  // Tên category cố định (theo doc ID trong Firestore)
  // Key VI → AI suggestion ratio
  static const _aiRatios = <String, double>{
    'Ăn uống':  0.25,
    'Di chuyển': 0.10,
    'Mua sắm':  0.10,
    'Hóa đơn':  0.10,
    'Giải trí': 0.05,
    'Sức khỏe': 0.05,
    'Giáo dục': 0.05,
    'Tiết kiệm':0.15,
    'Đầu tư':   0.05,
    'Dự phòng': 0.10,
  };

  static const _catIcons = <String, IconData>{
    'Ăn uống':  Icons.restaurant_rounded,
    'Di chuyển': Icons.directions_car_rounded,
    'Mua sắm':  Icons.shopping_bag_rounded,
    'Hóa đơn':  Icons.receipt_long_rounded,
    'Giải trí': Icons.sports_esports_rounded,
    'Sức khỏe': Icons.favorite_rounded,
    'Giáo dục': Icons.school_rounded,
    'Tiết kiệm':Icons.savings_rounded,
    'Đầu tư':   Icons.trending_up_rounded,
    'Dự phòng': Icons.health_and_safety_rounded,
    'Khác':     Icons.more_horiz_rounded,
  };

  static const _catColors = <String, Color>{
    'Ăn uống':  Color(0xFFFF6B6B),
    'Di chuyển': Color(0xFF4D96FF),
    'Mua sắm':  Color(0xFF845EC2),
    'Hóa đơn':  Color(0xFFFFA62B),
    'Giải trí': Color(0xFF06B6D4),
    'Sức khỏe': Color(0xFFF43F5E),
    'Giáo dục': Color(0xFF10B981),
    'Tiết kiệm':Color(0xFF6366F1),
    'Đầu tư':   Color(0xFF9333EA),
    'Dự phòng': Color(0xFFFFD700),
    'Khác':     Color(0xFF9CA3AF),
  };

  @override
  void initState() { super.initState(); _loadIncome(); }
  @override
  void dispose()   { _incomeCtrl.dispose(); super.dispose(); }

  Future<void> _loadIncome() async {
    if (_email == null) return;
    final doc = await _db.collection('users').doc(_email!).get();
    final v   = (doc.data()?['monthlyIncome'] as num?)?.toDouble() ?? 0;
    setState(() { _income = v; _incomeCtrl.text = v > 0 ? v.toStringAsFixed(0) : ''; });
  }

  Future<void> _saveIncome() async {
    final v = double.tryParse(_incomeCtrl.text.replaceAll(',', '')) ?? 0;
    setState(() { _income = v; _editIncome = false; });
    if (_email != null) await _db.collection('users').doc(_email!).update({'monthlyIncome': v});
    HapticFeedback.mediumImpact();
  }

  // ── AI Suggestions – chỉ UPDATE ngân sách, không tạo thêm category ──
  Future<void> _applyAI() async {
    final l = AppLocalizations.of(context);
    if (_income <= 0) { _snack(l.isVi ? 'Nhập thu nhập hàng tháng trước!' : 'Enter monthly income first!', AppTheme.warning); return; }
    if (_email == null) return;

    final catRef = _db.collection('users').doc(_email!).collection('categories');
    final snap   = await catRef.where('type', isEqualTo: 'expense').get();
    if (snap.docs.isEmpty) { _snack(l.isVi ? 'Chưa có danh mục nào' : 'No categories found', AppTheme.warning); return; }

    final batch = _db.batch();
    for (final doc in snap.docs) {
      final name  = doc.data()['name'] as String? ?? '';
      final ratio = _aiRatios[name];
      if (ratio != null) batch.update(doc.reference, {'budget': _income * ratio});
    }
    await batch.commit();
    HapticFeedback.mediumImpact();
    if (mounted) _snack(l.isVi ? 'Đã áp dụng gợi ý ngân sách AI! 🤖' : 'AI budget suggestions applied! 🤖', AppTheme.income);
  }

  void _snack(String msg, Color color) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg, style: const TextStyle(fontFamily: 'Montserrat')),
    backgroundColor: color, behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
  ));

  Future<void> _editBudget(String docId, String name, double current) async {
    final l    = AppLocalizations.of(context);
    final ctrl = TextEditingController(text: current > 0 ? current.toStringAsFixed(0) : '');
    final dark = Theme.of(context).brightness == Brightness.dark;
    await showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: dark ? AppTheme.darkCard : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 16),
            Text('${l.isVi ? 'Ngân sách' : 'Budget'}: $name',
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w700, color: dark ? Colors.white : const Color(0xFF1F2937))),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl, autofocus: true, keyboardType: TextInputType.number,
              style: TextStyle(fontFamily: 'Montserrat', color: dark ? Colors.white : const Color(0xFF1F2937), fontSize: 16),
              decoration: InputDecoration(
                labelText: l.isVi ? 'Ngân sách (₫)' : 'Budget (₫)',
                prefixIcon: const Icon(Icons.savings_rounded),
                filled: true, fillColor: dark ? AppTheme.darkBg : AppTheme.lightBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.primary, width: 2)),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(spacing: 8, children: [500000, 1000000, 2000000, 3000000, 5000000].map((v) =>
                ActionChip(label: Text(_sfmt(v.toDouble()), style: const TextStyle(fontFamily: 'Montserrat', fontSize: 11)),
                    onPressed: () => ctrl.text = v.toString(),
                    backgroundColor: AppTheme.primary.withValues(alpha: 0.08), side: BorderSide(color: AppTheme.primary.withValues(alpha: 0.25))),
            ).toList()),
            const SizedBox(height: 16),
            AppTheme.gradientButton(
              label: l.save,
              onTap: () async {
                final val = double.tryParse(ctrl.text.replaceAll(',', '')) ?? 0;
                if (_email != null) await _db.collection('users').doc(_email!).collection('categories').doc(docId).update({'budget': val});
                if (mounted) Navigator.pop(context);
                HapticFeedback.mediumImpact();
              },
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  Future<Map<String, double>> _getMonthSpending() async {
    if (_email == null) return {};
    final now   = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end   = DateTime(now.year, now.month + 1, 1);
    final snap  = await _db.collection('users').doc(_email!).collection('transactions')
        .where('type', isEqualTo: 'expense')
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('date', isLessThan: Timestamp.fromDate(end))
        .get();
    final map = <String, double>{};
    for (final d in snap.docs) {
      final cat = d.data()['category'] as String? ?? 'Khác';
      map[cat] = (map[cat] ?? 0) + (d.data()['amount'] as num).toDouble();
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final l     = AppLocalizations.of(context);
    final dark  = Theme.of(context).brightness == Brightness.dark;
    final bg    = dark ? AppTheme.darkBg    : AppTheme.lightBg;
    final card  = dark ? AppTheme.darkCard   : Colors.white;
    final brd   = dark ? AppTheme.darkBorder : AppTheme.lightBorder;
    final txt   = dark ? Colors.white        : const Color(0xFF1F2937);
    final muted = dark ? Colors.white54      : AppTheme.lightMuted;

    return Scaffold(
      backgroundColor: bg,
      body: StreamBuilder<QuerySnapshot>(
        stream: _email == null ? const Stream.empty()
            : _db.collection('users').doc(_email!).collection('categories')
            .where('type', isEqualTo: 'expense').orderBy('order').snapshots(),
        builder: (ctx, snap) {
          final cats        = snap.data?.docs ?? [];
          final totalBudget = cats.fold(0.0, (s, d) => s + ((d.data() as Map)['budget'] as num? ?? 0).toDouble());

          return CustomScrollView(slivers: [
            SliverToBoxAdapter(child: Container(
              padding: const EdgeInsets.fromLTRB(20, 56, 20, 28),
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.only(bottomLeft: Radius.circular(32), bottomRight: Radius.circular(32)),
              ),
              child: Column(children: [
                Row(children: [
                  GestureDetector(onTap: () => Navigator.pop(context),
                      child: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), shape: BoxShape.circle),
                          child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20))),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.budgetTitle, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                    Text(l.isVi ? 'AI gợi ý • Tuỳ chỉnh tự do' : 'AI powered • Fully customizable',
                        style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white38, fontSize: 11)),
                  ])),
                ]),
                const SizedBox(height: 24),

                // Income card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white.withValues(alpha: 0.12))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.account_balance_wallet_outlined, color: Colors.white54, size: 16),
                      const SizedBox(width: 8),
                      Text(l.monthlyIncome, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white54, fontSize: 12)),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => setState(() => _editIncome = !_editIncome),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                          child: Text(_editIncome ? l.cancel : l.edit, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white70, fontSize: 11)),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    if (_editIncome) ...[
                      Row(children: [
                        Expanded(child: TextField(
                          controller: _incomeCtrl, keyboardType: TextInputType.number, autofocus: true,
                          style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                          decoration: InputDecoration(
                            hintText: l.isVi ? 'VD: 10000000' : 'E.g.: 10000000',
                            hintStyle: const TextStyle(color: Colors.white24),
                            border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero,
                            prefixText: '₫ ', prefixStyle: const TextStyle(color: Colors.white54, fontSize: 16),
                          ),
                        )),
                        GestureDetector(onTap: _saveIncome,
                            child: Container(padding: const EdgeInsets.all(8), decoration: const BoxDecoration(color: AppTheme.income, shape: BoxShape.circle),
                                child: const Icon(Icons.check_rounded, color: Colors.white, size: 16))),
                      ]),
                    ] else
                      Text(_income > 0 ? _fmt.format(_income) : (l.isVi ? 'Chưa thiết lập' : 'Not set'),
                          style: TextStyle(fontFamily: 'Montserrat', color: _income > 0 ? Colors.white : Colors.white38, fontSize: 24, fontWeight: FontWeight.w800)),
                  ]),
                ),

                if (totalBudget > 0 && _income > 0) ...[
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: _HdrStat(l.isVi ? 'Tổng ngân sách' : 'Total Budget', _fmt.format(totalBudget), Colors.white70)),
                    Container(width: 1, height: 28, color: Colors.white12),
                    Expanded(child: _HdrStat(l.budgetRemain, _fmt.format(_income - totalBudget), _income >= totalBudget ? AppTheme.income : AppTheme.expense)),
                    Container(width: 1, height: 28, color: Colors.white12),
                    Expanded(child: _HdrStat(l.isVi ? 'Tỉ lệ' : 'Ratio', '${(_income > 0 ? totalBudget / _income * 100 : 0).toStringAsFixed(0)}%', Colors.white70)),
                  ]),
                ],
              ]),
            )),

            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
              sliver: SliverList(delegate: SliverChildListDelegate([

                // AI banner
                GestureDetector(
                  onTap: _applyAI,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF1A1040), Color(0xFF2D1B6E)]),
                      borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                      border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
                      boxShadow: [BoxShadow(color: AppTheme.primary.withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, 6))],
                    ),
                    child: Row(children: [
                      Container(width: 44, height: 44, decoration: BoxDecoration(gradient: AppTheme.primaryGradient, borderRadius: BorderRadius.circular(13)),
                          child: const Icon(Icons.auto_fix_high_rounded, color: Colors.white, size: 22)),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(l.isVi ? 'Gợi ý ngân sách AI' : 'AI Budget Suggestion',
                            style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        Text(
                          _income > 0
                              ? (l.isVi ? 'Áp dụng quy tắc 50/30/20 cho ${_fmt.format(_income)}/tháng' : 'Apply 50/30/20 rule for ${_fmt.format(_income)}/month')
                              : (l.isVi ? 'Nhập thu nhập để AI gợi ý' : 'Enter income to get AI suggestions'),
                          style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
                        ),
                      ])),
                      const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 14),
                    ]),
                  ),
                ),
                const SizedBox(height: 20),

                if (cats.isEmpty && _income > 0)
                  _EmptyBudget(onApply: _applyAI, isDark: dark, l: l),

                if (cats.isNotEmpty) ...[
                  Text(l.isVi ? 'Ngân sách theo danh mục' : 'Budget by Category',
                      style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w700, color: muted, letterSpacing: 0.8)),
                  const SizedBox(height: 12),
                ],

                FutureBuilder<Map<String, double>>(
                  future: _getMonthSpending(),
                  builder: (_, ss) {
                    final spending = ss.data ?? {};
                    return Column(children: cats.map((doc) {
                      final data   = doc.data() as Map<String, dynamic>;
                      final name   = data['name'] as String? ?? '';
                      final budget = (data['budget'] as num? ?? 0).toDouble();
                      final spent  = spending[name] ?? 0;
                      final pct    = budget > 0 ? (spent / budget).clamp(0.0, 1.0) : 0.0;
                      return _BudgetCatCard(
                        docId: doc.id, name: name, budget: budget, spent: spent,
                        pct: pct, color: _catColors[name] ?? AppTheme.primary,
                        icon: _catIcons[name] ?? Icons.category_rounded,
                        over: spent >= budget && budget > 0,  // ← = included
                        fmt: _fmt, dark: dark, card: card, border: brd, txt: txt, muted: muted,
                        l: l, onEdit: () => _editBudget(doc.id, name, budget),
                      );
                    }).toList());
                  },
                ),

                if (cats.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: _applyAI,
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: Text(l.isVi ? 'Đặt lại theo gợi ý AI' : 'Reset to AI suggestions',
                        style: const TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w600)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primary,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                      side: BorderSide(color: AppTheme.primary.withValues(alpha: 0.4)),
                    ),
                  ),
                ],
              ])),
            ),
          ]);
        },
      ),
    );
  }

  String _sfmt(double v) => v >= 1e6 ? '${(v / 1e6).toStringAsFixed(0)}Tr' : '${(v / 1e3).toStringAsFixed(0)}K';
}

class _HdrStat extends StatelessWidget {
  final String label, value; final Color color;
  const _HdrStat(this.label, this.value, this.color);
  @override Widget build(BuildContext context) => Column(children: [
    Text(value, style: TextStyle(fontFamily: 'Montserrat', color: color, fontSize: 13, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
    Text(label,  style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white38, fontSize: 10)),
  ]);
}

class _BudgetCatCard extends StatelessWidget {
  final String docId, name; final double budget, spent, pct;
  final Color color; final IconData icon; final bool over;
  final NumberFormat fmt; final bool dark;
  final Color card, border, txt, muted;
  final AppLocalizations l;
  final VoidCallback onEdit;
  const _BudgetCatCard({required this.docId, required this.name, required this.budget, required this.spent, required this.pct, required this.color, required this.icon, required this.over, required this.fmt, required this.dark, required this.card, required this.border, required this.txt, required this.muted, required this.l, required this.onEdit});

  @override Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      border: Border.all(color: over ? AppTheme.expense.withValues(alpha: 0.4) : border),
      boxShadow: dark ? null : AppTheme.cardShadow,
    ),
    child: Column(children: [
      Row(children: [
        Container(width: 38, height: 38, decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, color: color, size: 19)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w700, color: txt)),
          if (budget > 0)
            Text('${l.budgetUsed} ${fmt.format(spent)} / ${fmt.format(budget)}',
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: over ? AppTheme.expense : muted)),
        ])),
        GestureDetector(onTap: onEdit,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: budget == 0 ? AppTheme.primary.withValues(alpha: 0.1) : color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                border: Border.all(color: budget == 0 ? AppTheme.primary.withValues(alpha: 0.3) : color.withValues(alpha: 0.2)),
              ),
              child: Text(budget == 0 ? (l.isVi ? 'Đặt ngân sách' : 'Set budget') : fmt.format(budget),
                  style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, fontWeight: FontWeight.w700, color: budget == 0 ? AppTheme.primary : color)),
            )),
      ]),
      if (budget > 0) ...[
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: over ? 1.0 : pct,  // always 100% when over (red color shows it's over)
                minHeight: 7,
                backgroundColor: over ? AppTheme.expense.withValues(alpha: 0.15) : color.withValues(alpha: 0.12),
                valueColor: AlwaysStoppedAnimation(
                    over ? AppTheme.expense : (pct >= 0.9 ? AppTheme.warning : color)
                ),
              ))),
          const SizedBox(width: 10),
          Text('${(pct * 100).toStringAsFixed(0)}%',
              style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, fontWeight: FontWeight.w700,
                  color: over ? AppTheme.expense : (pct >= 0.9 ? AppTheme.warning : muted))),
        ]),
        if (pct >= 0.9 && !over)
          Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [
            const Icon(Icons.warning_amber_rounded, color: AppTheme.warning, size: 13),
            const SizedBox(width: 4),
            Text(l.isVi ? 'Sắp đạt giới hạn ngân sách' : 'Almost at budget limit',
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: AppTheme.warning, fontWeight: FontWeight.w600)),
          ])),
        if (over)
          Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [
            const Icon(Icons.error_outline_rounded, color: AppTheme.expense, size: 13),
            const SizedBox(width: 4),
            Text('${l.overBudget} ${fmt.format(spent - budget)}',
                style: const TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: AppTheme.expense, fontWeight: FontWeight.w600)),
          ])),
      ],
    ]),
  );
}

class _EmptyBudget extends StatelessWidget {
  final Future<void> Function() onApply; final bool isDark; final AppLocalizations l;
  const _EmptyBudget({required this.onApply, required this.isDark, required this.l});
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(children: [
      Icon(Icons.pie_chart_outline_rounded, size: 56, color: Colors.grey.shade400),
      const SizedBox(height: 14),
      Text(l.isVi ? 'Chưa có ngân sách' : 'No budget set',
          style: TextStyle(fontFamily: 'Montserrat', fontSize: 15, fontWeight: FontWeight.w700, color: Colors.grey.shade600)),
      const SizedBox(height: 6),
      Text(l.isVi ? 'Nhấn để AI lập ngân sách tự động' : 'Tap for AI to set budget automatically',
          style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: Colors.grey.shade500)),
      const SizedBox(height: 20),
      AppTheme.gradientButton(label: l.isVi ? 'Áp dụng gợi ý AI' : 'Apply AI Suggestion', onTap: onApply, width: 220, icon: Icons.auto_awesome_rounded),
    ]),
  );
}