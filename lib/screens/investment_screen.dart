import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../models/app_theme.dart';
import '../widgets/market_widget.dart';

// ── Compact number format (prevents overflow in tight spaces) ─
String _compactFmt(double v) {
  final sign = v < 0 ? '-' : '';
  final abs  = v.abs();
  if (abs >= 1e9)  return '$sign${(abs / 1e9).toStringAsFixed(1)}B ₫';
  if (abs >= 1e6)  return '$sign${(abs / 1e6).toStringAsFixed(1)}M ₫';
  if (abs >= 1e3)  return '$sign${(abs / 1e3).toStringAsFixed(0)}K ₫';
  return '$sign${abs.toStringAsFixed(0)} ₫';
}

class InvestmentScreen extends StatefulWidget {
  const InvestmentScreen({super.key});
  @override State<InvestmentScreen> createState() => _InvestmentScreenState();
}

class _InvestmentScreenState extends State<InvestmentScreen> {
  final _db  = FirebaseFirestore.instance;
  final _fmt = NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);
  String? get _userEmail => FirebaseAuth.instance.currentUser?.email;

  // Compact format: 1,200,000 → "1.2M ₫" to prevent overflow
  String _fmtCompact(double v) {
    final sign = v < 0 ? '-' : '';
    final abs  = v.abs();
    if (abs >= 1e9)  return '$sign${(abs / 1e9).toStringAsFixed(1)}B ₫';
    if (abs >= 1e6)  return '$sign${(abs / 1e6).toStringAsFixed(1)}M ₫';
    if (abs >= 1e3)  return '$sign${(abs / 1e3).toStringAsFixed(0)}K ₫';
    return '$sign${abs.toStringAsFixed(0)} ₫';
  }

  static const _categories = [
    _InvCategory('crypto', 'Crypto',    Icons.currency_bitcoin_rounded,  Color(0xFFFF8C00)),
    _InvCategory('stock',  'Cổ phiếu', Icons.show_chart_rounded,         Color(0xFF6366F1)),
    _InvCategory('gold',   'Vàng',      Icons.star_rounded,               Color(0xFFFFD700)),
    _InvCategory('fund',   'Quỹ',       Icons.pie_chart_rounded,          Color(0xFF10B981)),
    _InvCategory('other',  'Khác',      Icons.account_balance_rounded,    Color(0xFF06B6D4)),
  ];

  _InvCategory _catFor(String key) => _categories.firstWhere((c) => c.key == key, orElse: () => _categories.last);

  Stream<List<Map<String, dynamic>>> _stream() {
    if (_userEmail == null) return const Stream.empty();
    return _db.collection('users').doc(_userEmail!).collection('investments')
        .orderBy('createdAt', descending: true).snapshots()
        .map((s) => s.docs.map((d) => {...d.data(), 'id': d.id}).toList());
  }

  Future<void> _showAddSheet({Map<String, dynamic>? existing}) async {
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (_) => _AddInvestmentSheet(
        existing: existing, categories: _categories,
        onSave: (name, amount, currentValue, cat, note) =>
            _save(name, amount, currentValue, cat, note, existing?['id']),
      ),
    );
  }

  Future<void> _save(String name, double amount, double currentValue, String cat, String note, String? docId) async {
    if (_userEmail == null) return;
    final data = {
      'name': name, 'amount': amount, 'currentValue': currentValue,
      'category': cat, 'note': note,
      'createdAt': FieldValue.serverTimestamp(),
    };
    if (docId != null) {
      await _db.collection('users').doc(_userEmail!).collection('investments').doc(docId).update({
        'name': name, 'currentValue': currentValue, 'note': note,
      });
    } else {
      await _db.collection('users').doc(_userEmail!).collection('investments').add(data);
    }
    HapticFeedback.mediumImpact();
  }

  Future<void> _delete(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
        title: const Text('Xoá khoản đầu tư?', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Huỷ')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.expense),
              child: const Text('Xoá', style: TextStyle(fontFamily: 'Montserrat'))),
        ],
      ),
    );
    if (ok == true) await _db.collection('users').doc(_userEmail!).collection('investments').doc(id).delete();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg     = isDark ? AppTheme.darkBg    : AppTheme.lightBg;
    final card   = isDark ? AppTheme.darkCard   : Colors.white;
    final border = isDark ? AppTheme.darkBorder : AppTheme.lightBorder;
    final txt    = isDark ? Colors.white        : const Color(0xFF1F2937);
    final muted  = isDark ? Colors.white54      : AppTheme.lightMuted;

    return Scaffold(
      backgroundColor: bg,
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _stream(),
        builder: (ctx, snap) {
          final items     = snap.data ?? [];
          final totalCost = items.fold(0.0, (s, i) => s + (i['amount'] as num? ?? 0).toDouble());
          final totalVal  = items.fold(0.0, (s, i) => s + (i['currentValue'] as num? ?? 0).toDouble());
          final totalPnL  = totalVal - totalCost;
          final pnlPct    = totalCost > 0 ? (totalPnL / totalCost * 100) : 0.0;

          return CustomScrollView(
            slivers: [
              // ── Header ──────────────────────────────────
              SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 56, 20, 28),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF0F0C29), Color(0xFF302B63), Color(0xFF24243E)],
                      begin: Alignment.topLeft, end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.only(bottomLeft: Radius.circular(32), bottomRight: Radius.circular(32)),
                  ),
                  child: Column(children: [
                    Row(children: [
                      GestureDetector(onTap: () => Navigator.pop(context),
                          child: Container(padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), shape: BoxShape.circle),
                              child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20))),
                      const SizedBox(width: 12),
                      const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Danh mục đầu tư', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                        Text('Theo dõi tài sản đầu tư', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white38, fontSize: 11)),
                      ])),
                      GestureDetector(
                        onTap: () => _showAddSheet(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF9333EA)]),
                            borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                          ),
                          child: const Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.add_rounded, color: Colors.white, size: 15),
                            SizedBox(width: 4),
                            Text('Thêm', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 28),

                    // Portfolio summary
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withValues(alpha: 0.1))),
                      child: Column(children: [
                        const Text('Tổng danh mục', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white54, fontSize: 12)),
                        const SizedBox(height: 8),
                        Text(_fmt.format(totalVal), style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(totalPnL >= 0 ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
                              color: totalPnL >= 0 ? AppTheme.income : AppTheme.expense, size: 20),
                          Flexible(
                            child: Text(
                              '${totalPnL >= 0 ? '+' : ''}${_fmtCompact(totalPnL)}',
                              style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w700,
                                  color: totalPnL >= 0 ? AppTheme.income : AppTheme.expense),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '(${pnlPct >= 0 ? '+' : ''}${pnlPct.toStringAsFixed(1)}%)',
                            style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w600,
                                color: totalPnL >= 0 ? AppTheme.income : AppTheme.expense),
                          ),
                        ]),
                        const SizedBox(height: 16),
                        Row(children: [
                          Expanded(child: _PortStat(label: 'Vốn đầu tư', value: _fmtCompact(totalCost), color: Colors.white70)),
                          Container(width: 1, height: 30, color: Colors.white12),
                          Expanded(child: _PortStat(label: 'Số tài sản', value: '${items.length}', color: Colors.white70)),
                          Container(width: 1, height: 30, color: Colors.white12),
                          Expanded(child: _PortStat(label: 'P&L', value: '${pnlPct >= 0 ? '+' : ''}${pnlPct.toStringAsFixed(1)}%',
                              color: totalPnL >= 0 ? AppTheme.income : AppTheme.expense)),
                        ]),
                      ]),
                    ),
                  ]),
                ),
              ),

              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                sliver: SliverList(delegate: SliverChildListDelegate([
                  if (snap.connectionState == ConnectionState.waiting)
                    const Center(child: CircularProgressIndicator(color: AppTheme.primary))
                  else ...[
                    // ── Thị trường realtime (luôn hiện) ──
                    const MarketTicker(),
                    const SizedBox(height: 20),

                    if (items.isEmpty)
                      _EmptyInvestment(onAdd: _showAddSheet, isDark: isDark)
                    else ...[
                      // Category breakdown mini bar
                      _CategoryAllocation(items: items, categories: _categories, isDark: isDark, card: card, border: border, txt: txt, muted: muted),
                      const SizedBox(height: 20),

                      // Group by category
                      ..._categories.map((cat) {
                        final group = items.where((i) => (i['category'] as String? ?? 'other') == cat.key).toList();
                        if (group.isEmpty) return const SizedBox.shrink();
                        final groupVal  = group.fold(0.0, (s, i) => s + (i['currentValue'] as num? ?? 0).toDouble());
                        final groupCost = group.fold(0.0, (s, i) => s + (i['amount'] as num? ?? 0).toDouble());
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(children: [
                                Container(width: 28, height: 28, decoration: BoxDecoration(color: cat.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                                    child: Icon(cat.icon, color: cat.color, size: 15)),
                                const SizedBox(width: 8),
                                Text(cat.label, style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w700, color: txt)),
                                const Spacer(),
                                Text(_fmt.format(groupVal), style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w700,
                                    color: groupVal >= groupCost ? AppTheme.income : AppTheme.expense)),
                              ]),
                            ),
                            ...group.map((item) => _InvestmentCard(
                              item: item, catConfig: cat, fmt: _fmt,
                              isDark: isDark, card: card, border: border, txt: txt, muted: muted,
                              onEdit: () => _showAddSheet(existing: item),
                              onDelete: () => _delete(item['id']),
                            )),
                            const SizedBox(height: 16),
                          ],
                        );
                      }),
                    ], // end items.isNotEmpty
                  ], // end outer else
                ])),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Portfolio stat ─────────────────────────────────────────
class _PortStat extends StatelessWidget {
  final String label, value; final Color color;
  const _PortStat({required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) => Column(children: [
    Text(value,
        style: TextStyle(fontFamily: 'Montserrat', color: color, fontSize: 12, fontWeight: FontWeight.w800),
        overflow: TextOverflow.ellipsis, maxLines: 1, textAlign: TextAlign.center),
    const SizedBox(height: 2),
    Text(label, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white38, fontSize: 9),
        overflow: TextOverflow.ellipsis, maxLines: 1, textAlign: TextAlign.center),
  ]);
}

// ── Category allocation bar ────────────────────────────────
class _CategoryAllocation extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final List<_InvCategory> categories;
  final bool isDark; final Color card, border, txt, muted;
  const _CategoryAllocation({required this.items, required this.categories, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  @override
  Widget build(BuildContext context) {
    final total = items.fold(0.0, (s, i) => s + (i['currentValue'] as num? ?? 0).toDouble());
    if (total == 0) return const SizedBox.shrink();

    final catTotals = <String, double>{};
    for (final i in items) {
      final cat = i['category'] as String? ?? 'other';
      catTotals[cat] = (catTotals[cat] ?? 0) + (i['currentValue'] as num? ?? 0).toDouble();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: border), boxShadow: isDark ? null : AppTheme.cardShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Phân bổ danh mục', style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w700, color: txt)),
        const SizedBox(height: 12),
        // Stacked bar
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: Row(
              children: categories.where((c) => catTotals.containsKey(c.key)).map((c) {
                final frac = (catTotals[c.key] ?? 0) / total;
                return Flexible(flex: (frac * 100).round(), child: Container(color: c.color));
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12, runSpacing: 6,
          children: categories.where((c) => catTotals.containsKey(c.key)).map((c) {
            final pct = total > 0 ? (catTotals[c.key]! / total * 100) : 0.0;
            return Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: c.color, shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Text('${c.label} ${pct.toStringAsFixed(0)}%', style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: muted)),
            ]);
          }).toList(),
        ),
      ]),
    );
  }
}

// ── Investment Card ────────────────────────────────────────
class _InvestmentCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final _InvCategory catConfig;
  final NumberFormat fmt;
  final bool isDark; final Color card, border, txt, muted;
  final VoidCallback onEdit, onDelete;
  const _InvestmentCard({required this.item, required this.catConfig, required this.fmt, required this.isDark, required this.card, required this.border, required this.txt, required this.muted, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final cost    = (item['amount'] as num? ?? 0).toDouble();
    final current = (item['currentValue'] as num? ?? 0).toDouble();
    final pnl     = current - cost;
    final pnlPct  = cost > 0 ? (pnl / cost * 100) : 0.0;
    final isUp    = pnl >= 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: border),
        boxShadow: isDark ? null : AppTheme.cardShadow,
      ),
      child: Row(
        children: [
          Container(width: 44, height: 44,
              decoration: BoxDecoration(color: catConfig.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(catConfig.icon, color: catConfig.color, size: 22)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item['name'] as String? ?? '', style: TextStyle(fontFamily: 'Montserrat', fontSize: 14, fontWeight: FontWeight.w700, color: txt), overflow: TextOverflow.ellipsis, maxLines: 1),
            const SizedBox(height: 3),
            Text('Vốn: ${_compactFmt(cost)}', style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: muted)),
            if ((item['note'] as String? ?? '').isNotEmpty)
              Text(item['note'] as String, style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: muted.withValues(alpha: 0.6))),
          ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(_compactFmt(current), style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w800, color: txt), overflow: TextOverflow.ellipsis, maxLines: 1),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: (isUp ? AppTheme.income : AppTheme.expense).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(isUp ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                    size: 10, color: isUp ? AppTheme.income : AppTheme.expense),
                const SizedBox(width: 3),
                Text('${isUp ? '+' : ''}${pnlPct.toStringAsFixed(2)}%',
                    style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, fontWeight: FontWeight.w700,
                        color: isUp ? AppTheme.income : AppTheme.expense)),
              ]),
            ),
            const SizedBox(height: 6),
            Row(children: [
              GestureDetector(onTap: onEdit,
                  child: Container(padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(7)),
                      child: const Icon(Icons.edit_outlined, size: 13, color: AppTheme.primary))),
              const SizedBox(width: 5),
              GestureDetector(onTap: onDelete,
                  child: Container(padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: AppTheme.expense.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(7)),
                      child: const Icon(Icons.delete_outline_rounded, size: 13, color: AppTheme.expense))),
            ]),
          ]),
        ],
      ),
    );
  }
}

// ── Add Sheet ──────────────────────────────────────────────
class _AddInvestmentSheet extends StatefulWidget {
  final Map<String, dynamic>? existing;
  final List<_InvCategory> categories;
  final void Function(String name, double amount, double currentValue, String cat, String note) onSave;
  const _AddInvestmentSheet({this.existing, required this.categories, required this.onSave});
  @override State<_AddInvestmentSheet> createState() => _AddInvestmentSheetState();
}

class _AddInvestmentSheetState extends State<_AddInvestmentSheet> {
  late TextEditingController _nameCtrl, _amountCtrl, _currentCtrl, _noteCtrl;
  late String _selectedCat;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl    = TextEditingController(text: e?['name'] ?? '');
    _amountCtrl  = TextEditingController(text: e != null ? (e['amount'] as num).toStringAsFixed(0) : '');
    _currentCtrl = TextEditingController(text: e != null ? (e['currentValue'] as num).toStringAsFixed(0) : '');
    _noteCtrl    = TextEditingController(text: e?['note'] ?? '');
    _selectedCat = e?['category'] ?? 'crypto';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card   = isDark ? AppTheme.darkCard : Colors.white;
    final border = isDark ? AppTheme.darkBorder : AppTheme.lightBorder;
    final txt    = isDark ? Colors.white : const Color(0xFF1F2937);
    final isEdit = widget.existing != null;

    InputDecoration _deco(String label, IconData icon) => InputDecoration(
      labelText: label, prefixIcon: Icon(icon, size: 18),
      filled: true, fillColor: isDark ? AppTheme.darkBg : AppTheme.lightBg,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.primary, width: 2)),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: card, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 20),
          Text(isEdit ? 'Cập nhật đầu tư' : 'Thêm tài sản đầu tư',
              style: TextStyle(fontFamily: 'Montserrat', fontSize: 17, fontWeight: FontWeight.w700, color: txt)),
          const SizedBox(height: 16),

          // Category chips
          SizedBox(height: 44,
            child: ListView(scrollDirection: Axis.horizontal, children: widget.categories.map((c) {
              final sel = _selectedCat == c.key;
              return GestureDetector(
                onTap: () => setState(() => _selectedCat = c.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: sel ? c.color : c.color.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                    border: Border.all(color: sel ? c.color : c.color.withValues(alpha: 0.25)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(c.icon, size: 14, color: sel ? Colors.white : c.color),
                    const SizedBox(width: 5),
                    Text(c.label, style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w600, color: sel ? Colors.white : c.color)),
                  ]),
                ),
              );
            }).toList()),
          ),
          const SizedBox(height: 14),

          TextField(controller: _nameCtrl, style: TextStyle(fontFamily: 'Montserrat', color: txt, fontSize: 13), decoration: _deco('Tên tài sản (VD: Bitcoin, VCB, Vàng 9999)', Icons.label_outline_rounded)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: TextField(controller: _amountCtrl, keyboardType: TextInputType.number, enabled: !isEdit,
                style: TextStyle(fontFamily: 'Montserrat', color: txt, fontSize: 13), decoration: _deco('Vốn đầu tư (₫)', Icons.input_rounded))),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: _currentCtrl, keyboardType: TextInputType.number,
                style: TextStyle(fontFamily: 'Montserrat', color: txt, fontSize: 13), decoration: _deco('Giá trị hiện tại (₫)', Icons.trending_up_rounded))),
          ]),
          const SizedBox(height: 10),
          TextField(controller: _noteCtrl, style: TextStyle(fontFamily: 'Montserrat', color: txt, fontSize: 13), decoration: _deco('Ghi chú (tuỳ chọn)', Icons.notes_rounded)),
          const SizedBox(height: 18),

          Row(children: [
            Expanded(child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd))),
              child: Text('Huỷ', style: TextStyle(fontFamily: 'Montserrat', color: txt)),
            )),
            const SizedBox(width: 12),
            Expanded(child: AppTheme.gradientButton(
              label: isEdit ? 'Cập nhật' : 'Thêm',
              onTap: () {
                final name = _nameCtrl.text.trim();
                if (name.isEmpty) return;
                final amount  = double.tryParse(_amountCtrl.text.replaceAll(',', '')) ?? 0;
                final current = double.tryParse(_currentCtrl.text.replaceAll(',', '')) ?? 0;
                Navigator.pop(context);
                widget.onSave(name, amount, current, _selectedCat, _noteCtrl.text.trim());
              },
            )),
          ]),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

class _EmptyInvestment extends StatelessWidget {
  final Future<void> Function() onAdd; final bool isDark;
  const _EmptyInvestment({required this.onAdd, required this.isDark});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 60),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(Icons.show_chart_rounded, size: 64, color: Colors.grey.shade400),
      const SizedBox(height: 16),
      Text('Chưa có tài sản đầu tư', style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w700, color: Colors.grey.shade600)),
      const SizedBox(height: 8),
      Text('Thêm Crypto, Cổ phiếu, Vàng...', style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, color: Colors.grey.shade500)),
      const SizedBox(height: 24),
      AppTheme.gradientButton(label: 'Thêm tài sản đầu tiên', onTap: onAdd, width: 220),
    ]),
  );
}

class _InvCategory {
  final String key, label; final IconData icon; final Color color;
  const _InvCategory(this.key, this.label, this.icon, this.color);
}