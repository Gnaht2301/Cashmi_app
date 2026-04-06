import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../models/savings_goal.dart';
import '../screens/add_goal_screen.dart';
import '../models/app_theme.dart';
import '../models/theme_provider.dart';
import '../l10n/app_localizations.dart';

class SavingsScreen extends StatefulWidget {
  const SavingsScreen({super.key});
  @override State<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends State<SavingsScreen> {
  final _service = FirestoreService();
  final _fmt     = NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');
  String? get _email => FirebaseAuth.instance.currentUser?.email;

  int       _streakDays = 0;
  bool      _savedToday = false;
  DateTime? _lastSaved;

  @override
  void initState() { super.initState(); _loadStreak(); }

  Future<void> _loadStreak() async {
    if (_email == null) return;
    final doc  = await FirebaseFirestore.instance.collection('users').doc(_email).get();
    final data = doc.data() ?? {};
    final streak   = (data['savingsStreak'] as num?)?.toInt() ?? 0;
    final lastTs   = data['lastSavedDate'] as Timestamp?;
    final lastDate = lastTs?.toDate();
    final today    = DateTime.now();
    final todayDay = DateTime(today.year, today.month, today.day);
    bool saved = false;
    int  fin   = streak;
    if (lastDate != null) {
      final lastDay = DateTime(lastDate.year, lastDate.month, lastDate.day);
      final diff = todayDay.difference(lastDay).inDays;
      if (diff == 0) { saved = true; }
      else if (diff > 1) {
        fin = 0;
        await FirebaseFirestore.instance.collection('users').doc(_email).update({'savingsStreak': 0});
      }
    }
    if (mounted) setState(() { _streakDays = fin; _savedToday = saved; _lastSaved = lastDate; });
  }

  Future<void> _recordSavingActivity() async {
    if (_email == null) return;
    final today   = DateTime.now();
    final todayDay = DateTime(today.year, today.month, today.day);
    final lastDay  = _lastSaved != null ? DateTime(_lastSaved!.year, _lastSaved!.month, _lastSaved!.day) : null;
    final diff     = lastDay != null ? todayDay.difference(lastDay).inDays : 999;
    final newStreak = diff == 0 ? _streakDays : (diff == 1 ? _streakDays + 1 : 1);
    await FirebaseFirestore.instance.collection('users').doc(_email).update({
      'savingsStreak': newStreak,
      'lastSavedDate': Timestamp.fromDate(todayDay),
    });
    if (mounted) setState(() { _streakDays = newStreak; _savedToday = true; _lastSaved = today; });
  }

  @override
  Widget build(BuildContext context) {
    final l    = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? AppTheme.darkBg : AppTheme.lightBg,
      body: Column(children: [
        _header(l),
        Expanded(child: StreamBuilder<List<SavingsGoal>>(
          stream: _service.getGoals(),
          builder: (ctx, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: AppTheme.primary));
            final goals = snap.data!;
            if (goals.isEmpty) return _emptyState(ctx, l);
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
              children: [
                _streakCard(l),
                const SizedBox(height: 16),
                _overviewCard(ctx, goals, l),
                const SizedBox(height: 20),
                _label(l.savingsTitle, dark),
                ...goals.map((g) => Padding(padding: const EdgeInsets.only(bottom: 14), child: _goalCard(ctx, g, dark, l))),
              ],
            );
          },
        )),
      ]),
    );
  }

  Widget _header(AppLocalizations l) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(24, 56, 24, 28),
    decoration: BoxDecoration(gradient: context.watch<ThemeProvider>().headerGradient, borderRadius: BorderRadius.only(bottomLeft: Radius.circular(32), bottomRight: Radius.circular(32))),
    child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l.savingsTitle, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(l.savingsSubtitle, style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.6), fontSize: 13)),
      ])),
      GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddGoalScreen())),
        child: Container(width: 42, height: 42, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.add_rounded, color: Colors.white, size: 24)),
      ),
    ]),
  );

  Widget _streakCard(AppLocalizations l) {
    final has = _streakDays > 0;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: has
            ? const LinearGradient(colors: [Color(0xFFFF6B35), Color(0xFFFF8C42)], begin: Alignment.topLeft, end: Alignment.bottomRight)
            : const LinearGradient(colors: [Color(0xFF374151), Color(0xFF1F2937)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
        boxShadow: has ? [BoxShadow(color: const Color(0xFFFF6B35).withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, 8))] : [],
      ),
      child: Row(children: [
        Text(has ? 'fire' == 'fire' ? '🔥' : '🔥' : '💤', style: const TextStyle(fontSize: 44)),
        const SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            has ? '$_streakDays ${l.streakDays}' : l.streakStart,
            style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(has ? l.streakMotivate : l.streakTitle, style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.8), fontSize: 13)),
        ])),
        if (_savedToday) Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
          child: const Text('✓ Today', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }

  Widget _overviewCard(BuildContext context, List<SavingsGoal> goals, AppLocalizations l) {
    final totalSaved  = goals.fold(0.0, (s, g) => s + g.currentAmount);
    final totalTarget = goals.fold(0.0, (s, g) => s + g.targetAmount);
    final pct         = totalTarget == 0 ? 0.0 : (totalSaved / totalTarget).clamp(0.0, 1.0);
    final done        = goals.where((g) => g.progress >= 1).length;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(gradient: AppTheme.primaryGradient, borderRadius: BorderRadius.circular(AppTheme.radiusXl), boxShadow: AppTheme.elevatedShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.currentAmount, style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.7), fontSize: 13)),
            const SizedBox(height: 4),
            Text(_fmt.format(totalSaved), style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
          ]),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
            child: Text('$done/${goals.length} ${l.completed}', style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 16),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: pct),
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeOutCubic,
          builder: (_, val, __) => ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusFull),
            child: Stack(children: [
              Container(height: 8, color: Colors.white.withValues(alpha: 0.2)),
              FractionallySizedBox(widthFactor: val, child: Container(height: 8, color: Colors.white)),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Text('${(pct * 100).toStringAsFixed(0)}% ${l.progress}', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.7), fontSize: 12)),
      ]),
    );
  }

  Widget _goalCard(BuildContext context, SavingsGoal goal, bool dark, AppLocalizations l) {
    final pct      = goal.progress.clamp(0.0, 1.0);
    final daysLeft = goal.deadline.difference(DateTime.now()).inDays;
    final done     = goal.currentAmount >= goal.targetAmount;
    final daily    = (daysLeft > 0) ? (goal.targetAmount - goal.currentAmount) / daysLeft : 0.0;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: dark ? AppTheme.darkCard : AppTheme.lightSurface,
        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
        boxShadow: dark ? [] : AppTheme.cardShadow,
        border: dark ? Border.all(color: AppTheme.darkBorder) : null,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(goal.title, style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w700, color: dark ? Colors.white : const Color(0xFF1F2937)))),
          _badge(done, daysLeft),
        ]),
        const SizedBox(height: 16),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: pct),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, val, __) => ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusFull),
            child: Stack(children: [
              Container(height: 10, color: AppTheme.primary.withValues(alpha: 0.1)),
              FractionallySizedBox(widthFactor: val, child: Container(height: 10, decoration: BoxDecoration(gradient: done ? AppTheme.incomeGradient : AppTheme.primaryGradient, borderRadius: BorderRadius.circular(AppTheme.radiusFull)))),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(_fmt.format(goal.currentAmount), style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 14, color: AppTheme.primary)),
          Text(_fmt.format(goal.targetAmount),  style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w500, fontSize: 13, color: AppTheme.lightMuted)),
        ]),
        const SizedBox(height: 6),
        Text(
          done ? '🎉 ${l.completed}!' : daysLeft < 0 ? 'Overdue' : daysLeft == 0 ? 'Last day!' : '$daysLeft ${l.daysLeft}',
          style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w500, color: done ? AppTheme.income : daysLeft < 0 ? AppTheme.expense : AppTheme.lightMuted),
        ),
        if (!done && daysLeft > 0) ...[
          const SizedBox(height: 4),
          Text('${_fmt.format(daily)}/day needed', style: const TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: AppTheme.lightMuted)),
        ],
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: GestureDetector(
            onTap: () => _addMoneyDialog(context, goal.id, goal.title, l),
            child: Container(
              height: 40,
              decoration: BoxDecoration(gradient: AppTheme.primaryGradient, borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
              child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_rounded, color: Colors.white, size: 18),
                SizedBox(width: 6),
                Text('Add', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
              ]),
            ),
          )),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => _deleteDialog(context, goal.id, l),
            child: Container(width: 40, height: 40, decoration: BoxDecoration(color: AppTheme.expense.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppTheme.radiusMd)), child: const Icon(Icons.delete_outline_rounded, color: AppTheme.expense, size: 20)),
          ),
        ]),
      ]),
    );
  }

  Widget _badge(bool done, int days) {
    Color c; String t;
    if (done)       { c = AppTheme.income;  t = 'Done'; }
    else if (days < 0)  { c = AppTheme.expense; t = 'Overdue'; }
    else if (days <= 7) { c = AppTheme.warning; t = 'Due soon'; }
    else                { c = AppTheme.primary; t = 'Active'; }
    return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppTheme.radiusFull)), child: Text(t, style: TextStyle(fontFamily: 'Montserrat', color: c, fontSize: 11, fontWeight: FontWeight.w600)));
  }

  Widget _emptyState(BuildContext context, AppLocalizations l) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        _streakCard(l),
        const SizedBox(height: 32),
        Container(width: 90, height: 90, decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.08), shape: BoxShape.circle), child: const Icon(Icons.savings_rounded, size: 44, color: AppTheme.primary)),
        const SizedBox(height: 20),
        Text(l.noData, style: const TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1F2937))),
        const SizedBox(height: 28),
        AppTheme.gradientButton(label: l.addGoal, icon: Icons.add_rounded, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddGoalScreen())), width: 200),
      ]),
    ),
  );

  Widget _label(String text, bool dark) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(text.toUpperCase(), style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, fontWeight: FontWeight.w700, color: dark ? Colors.white38 : AppTheme.lightMuted, letterSpacing: 1.2)),
  );

  void _deleteDialog(BuildContext context, String id, AppLocalizations l) => showDialog(
    context: context,
    builder: (_) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
      title: Text(l.deleteGoal, style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700)),
      content: Text(l.confirmDelete, style: const TextStyle(fontFamily: 'Montserrat')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        ElevatedButton(onPressed: () { _service.deleteGoal(id); Navigator.pop(context); }, style: ElevatedButton.styleFrom(backgroundColor: AppTheme.expense), child: Text(l.delete)),
      ],
    ),
  );

  // ── Contribute to goal with wallet selection ──────────
  Future<void> _addMoneyDialog(BuildContext context, String id, String goalTitle, AppLocalizations l) async {
    // ⭐ FIX: load wallets BEFORE showing sheet (prevents FutureBuilder from re-fetching on each chip tap)
    // Get ALL wallets then filter client-side (avoids Firestore composite index requirement)
    final walletSnap = await FirebaseFirestore.instance
        .collection('users').doc(_email).collection('wallets')
        .get();
    // Filter: exclude locked wallets, sort by name
    final walletDocs = walletSnap.docs
        .where((d) => d.data()['locked'] != true)
        .toList()
      ..sort((a, b) {
        final na = a.data()['name'] as String? ?? '';
        final nb = b.data()['name'] as String? ?? '';
        return na.compareTo(nb);
      });

    if (!mounted) return;

    final ctrl = TextEditingController();
    String? selWalletId;
    String? selWalletName;
    double  selWalletBal = 0;

    final fmt = NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark  = Theme.of(ctx).brightness == Brightness.dark;
        final sheetBg = isDark ? const Color(0xFF1F2937) : Colors.white;
        final lblClr  = isDark ? Colors.white60  : AppTheme.lightMuted;
        final txtClr  = isDark ? Colors.white    : const Color(0xFF1F2937);
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: StatefulBuilder(builder: (_, setSt) => Container(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            decoration: BoxDecoration(
              color: sheetBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
              // Handle bar
              Container(width: 40, height: 4,
                  decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 20),
              Text(l.contributeGoal,
                  style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w800, fontSize: 17, color: txtClr)),
              const SizedBox(height: 20),

              // ── Amount input ─────────────────────────
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.number,
                autofocus: true,
                onChanged: (_) => setSt(() {}),  // rebuild for real-time balance warning
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w700, color: txtClr),
                decoration: InputDecoration(
                  labelText: l.amount,
                  prefixText: '₫ ',
                  labelStyle: TextStyle(color: lblClr),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                      borderSide: const BorderSide(color: AppTheme.primary, width: 2)),
                ),
              ),
              const SizedBox(height: 16),

              // ── Wallet chips (pre-loaded, stable) ────
              if (walletDocs.isNotEmpty) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l.isVi ? 'Trừ từ ví (tuỳ chọn):' : 'Deduct from wallet (optional):',
                    style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w600, color: lblClr),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: walletDocs.length,
                    itemBuilder: (_, i) {
                      final w    = walletDocs[i].data() as Map<String, dynamic>;
                      final wid  = walletDocs[i].id;
                      final name = w['name'] as String? ?? '';
                      final bal  = (w['balance'] as num? ?? 0).toDouble();
                      final sel  = selWalletId == wid;
                      return GestureDetector(
                        onTap: () => setSt(() {
                          if (sel) {
                            selWalletId  = null;
                            selWalletName = null;
                            selWalletBal  = 0;
                          } else {
                            selWalletId   = wid;
                            selWalletName = name;
                            selWalletBal  = bal;
                          }
                        }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: sel ? AppTheme.primary : (isDark ? Colors.white12 : Colors.grey.shade100),
                            borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                            border: Border.all(
                                color: sel ? AppTheme.primary : (isDark ? Colors.white24 : Colors.grey.shade300)),
                          ),
                          child: Text(name, style: TextStyle(fontFamily: 'Montserrat', fontSize: 12,
                              fontWeight: FontWeight.w600, color: sel ? Colors.white : txtClr)),
                        ),
                      );
                    },
                  ),
                ),
                if (selWalletId != null) ...[
                  const SizedBox(height: 6),
                  Builder(builder: (_) {
                    final enteredAmt = double.tryParse(
                        (ctrl.text).replaceAll(',', '').replaceAll('.', '')) ?? 0;
                    final insufficient = enteredAmt > 0 && enteredAmt > selWalletBal;
                    return Row(children: [
                      Icon(
                        insufficient ? Icons.warning_amber_rounded : Icons.account_balance_wallet_outlined,
                        size: 13,
                        color: insufficient ? AppTheme.expense : AppTheme.income,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        insufficient
                            ? 'Không đủ! Số dư: ${fmt.format(selWalletBal)}'
                            : '${selWalletName ?? ''}: ${fmt.format(selWalletBal)}',
                        style: TextStyle(
                          fontFamily: 'Montserrat', fontSize: 11,
                          fontWeight: insufficient ? FontWeight.w700 : FontWeight.normal,
                          color: insufficient ? AppTheme.expense : AppTheme.income,
                        ),
                      ),
                    ]);
                  }),
                ],
                const SizedBox(height: 16),
              ],

              // ── Save button ──────────────────────────
              AppTheme.gradientButton(
                label: l.save,
                onTap: () async {
                  final raw = ctrl.text.replaceAll(',', '').replaceAll('.', '');
                  final amt = double.tryParse(raw);
                  if (amt == null || amt <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(l.isVi ? 'Vui lòng nhập số tiền hợp lệ' : 'Please enter a valid amount',
                          style: const TextStyle(fontFamily: 'Montserrat')),
                      backgroundColor: AppTheme.expense, behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                    ));
                    return;
                  }

                  // ⚠️ Check insufficient balance if wallet selected
                  if (selWalletId != null && amt > selWalletBal) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(
                        l.isVi
                            ? 'Số dư ví "${selWalletName ?? ""}" không đủ! Cần: ${NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0).format(amt)} — Có: ${NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0).format(selWalletBal)}'
                            : 'Số dư không đủ! Cần: ${NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0).format(amt)} — Có: ${NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0).format(selWalletBal)}',
                        style: const TextStyle(fontFamily: 'Montserrat', fontSize: 13),
                      ),
                      backgroundColor: AppTheme.expense,
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 3),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                    ));
                    return;
                  }

                  // 1. Update goal progress
                  await _service.updateGoalProgress(id, amt);
                  // ⭐ Push in-app notification — chỉ khi thực sự hoàn thành
                  try {
                    final snap = await FirebaseFirestore.instance
                        .collection('users').doc(_email).collection('goals').doc(id).get();
                    if (snap.exists) {
                      final data    = snap.data() ?? {};
                      final current = (data['currentAmount'] as num? ?? 0).toDouble();
                      final target  = (data['targetAmount']  as num? ?? 1).toDouble();
                      if (current >= target && target > 0) {
                        // Hoàn thành mục tiêu
                        await NotificationService.onGoalCompleted(goalTitle: goalTitle);
                      } else if (current > 0 && target > 0) {
                        // Chưa hoàn thành — báo tiến độ
                        final pct = (current / target * 100).toStringAsFixed(0);
                        await NotificationService.sendProgressNotif(
                          goalTitle: goalTitle,
                          current: current,
                          target: target,
                          pct: pct,
                        );
                      }
                    }
                  } catch (_) {}

                  // 2. Deduct from wallet + record transaction
                  if (selWalletId != null) {
                    final db   = FirebaseFirestore.instance;
                    final wRef = db.collection('users').doc(_email)
                        .collection('wallets').doc(selWalletId);
                    // Re-check balance from server to avoid race condition
                    final ws  = await wRef.get();
                    final cur = (ws.data()?['balance'] as num? ?? 0).toDouble();
                    if (cur < amt) {
                      // Balance changed between check and save — abort wallet deduction
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(l.isVi ? 'Số dư ví vừa thay đổi. Đóng góp vào mục tiêu mà không trừ ví.' : 'Wallet balance changed. Goal updated without deduction.',
                            style: const TextStyle(fontFamily: 'Montserrat', fontSize: 12)),
                        backgroundColor: AppTheme.warning, behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                      ));
                    } else {
                      // ⭐ Deduct from wallet
                      await wRef.update({'balance': cur - amt});
                      // ⭐ Save to transaction history
                      await db.collection('users').doc(_email)
                          .collection('transactions').add({
                        'amount':     amt,
                        'type':       'expense',
                        'category':   'Tiết kiệm',
                        'note':       'Đóng góp: $goalTitle',
                        'walletId':   selWalletId,
                        'walletName': selWalletName ?? '',
                        'date':       FieldValue.serverTimestamp(),
                      });
                    }
                  }

                  // 3. Record streak activity
                  _recordSavingActivity();
                  if (mounted) Navigator.pop(context);
                },
              ),
              const SizedBox(height: 8),
            ])),
          )),
        );
      },
    );
  }
}