import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_theme.dart';
import '../models/theme_provider.dart';
import '../services/export_service.dart';
import '../widgets/gold_gate.dart';
import 'gold_plan_screen.dart';
import 'package:provider/provider.dart';
import '../models/gold_provider.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});
  @override State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  DateTime _selectedMonth = DateTime.now();
  int _selectedTab = 2; // default = tháng
  int  _touchedIndex = -1;
  bool _isGold       = false;  // ← loaded from Firestore

  final _fmt = NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);

  @override
  void initState() {
    super.initState();
    _loadGoldStatus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<GoldProvider>().addListener(_onGoldChanged);
      }
    });
  }

  void _onGoldChanged() {
    try {
      final p = context.read<GoldProvider>();
      if (mounted && p.isGold != _isGold) setState(() => _isGold = p.isGold);
    } catch (_) {}
  }

  @override
  void dispose() {
    try { context.read<GoldProvider>().removeListener(_onGoldChanged); } catch (_) {}
    super.dispose();
  }

  Future<void> _loadGoldStatus() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return;
    final doc = await FirebaseFirestore.instance.collection('users').doc(email).get();
    if (mounted) setState(() => _isGold = doc.data()?['isGold'] ?? false);
  }

  static const _catColors = <String, Color>{
    'Ăn uống':   Color(0xFFFF6B6B), 'Mua sắm':   Color(0xFF845EC2),
    'Di chuyển':  Color(0xFF4D96FF), 'Hóa đơn':   Color(0xFFFFA62B),
    'Giải trí':  Color(0xFF06B6D4), 'Sức khỏe':  Color(0xFF10B981),
    'Giáo dục':  Color(0xFFF43F5E), 'Lương':     Color(0xFF10B981),
    'Thưởng':    Color(0xFFFFD700), 'Đầu tư':    Color(0xFF4D96FF),
  };
  Color _catColor(String c) => _catColors[c] ?? const Color(0xFF9CA3AF);

  Stream<QuerySnapshot> _txStream() {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return const Stream.empty();

    DateTime start;
    DateTime end;

    final now = DateTime.now();

    switch (_selectedTab) {
      case 0: // Ngày
        start = DateTime(now.year, now.month, now.day);
        end = start.add(const Duration(days: 1));
        break;

      case 1: // Tuần
        start = now.subtract(Duration(days: now.weekday - 1));
        end = start.add(const Duration(days: 7));
        break;

      case 2: // Tháng
        start = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
        end = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1);
        break;

      case 3: // Năm
        start = DateTime(now.year, 1, 1);
        end = DateTime(now.year + 1, 1, 1);
        break;

      case 4: // Tất cả
        start = DateTime(2000);
        end = now.add(const Duration(days: 1));
        break;

      default:
        start = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
        end = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1);
    }

    return FirebaseFirestore.instance
        .collection('users')
        .doc(email)
        .collection('transactions')
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('date', isLessThan: Timestamp.fromDate(end))
        .snapshots();
  }

  Future<List<Map<String, dynamic>>> _lastMonthTx() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return [];
    // FIX: DateTime handles month=0 by rolling to Dec of prev year automatically, but be explicit
    // Dart rolls month=0 → prev Dec automatically, but explicit is cleaner
    final prevMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1, 1);
    final last  = DateTime(prevMonth.year, prevMonth.month);
    final start = DateTime(last.year, last.month, 1);
    final end   = DateTime(last.year, last.month + 1, 1);
    final snap = await FirebaseFirestore.instance
        .collection('users').doc(email!).collection('transactions')
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('date', isLessThan: Timestamp.fromDate(end))
        .get();
    return snap.docs.map((d) => d.data()).toList();
  }

  void _prevMonth() => setState(() => _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1));
  void _nextMonth() {
    final next = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
    if (next.isBefore(DateTime.now().add(const Duration(days: 1)))) {
      setState(() => _selectedMonth = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg     = isDark ? AppTheme.darkBg     : AppTheme.lightBg;
    final card   = isDark ? AppTheme.darkCard    : Colors.white;
    final border = isDark ? AppTheme.darkBorder  : AppTheme.lightBorder;
    final txt    = isDark ? Colors.white         : const Color(0xFF1F2937);
    final muted  = isDark ? Colors.white54       : AppTheme.lightMuted;

    return Scaffold(
      backgroundColor: bg,
      body: StreamBuilder<QuerySnapshot>(
        stream: _txStream(),
        builder: (ctx, snap) {
          final docs = snap.data?.docs ?? [];
          final txs  = docs.map((d) => d.data() as Map<String, dynamic>).toList();

          double totalE = 0, totalI = 0;
          final Map<String, double> catMap = {};
          final Map<int, double>    dayMap = {};
          final List<double> weekly = [0, 0, 0, 0];

          for (final tx in txs) {
            final amt  = (tx['amount'] as num).toDouble();
            final type = tx['type'] as String? ?? 'expense';
            final cat  = tx['category'] as String? ?? 'Khác';
            final date = (tx['date'] as Timestamp).toDate();
            if (type == 'expense') {
              totalE += amt;
              catMap[cat] = (catMap[cat] ?? 0) + amt;
              dayMap[date.day] = (dayMap[date.day] ?? 0) + amt;
              final w = ((date.day - 1) / 7).floor().clamp(0, 3);
              weekly[w] += amt;
            } else {
              totalI += amt;
            }
          }

          final sortedCats = catMap.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
          final netSaving  = totalI - totalE;

          return CustomScrollView(
            slivers: [
              // ── Header ──────────────────────────────────
              SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
                  decoration: BoxDecoration(
                    gradient: context.watch<ThemeProvider>().headerGradient,
                    borderRadius: BorderRadius.only(bottomLeft: Radius.circular(32), bottomRight: Radius.circular(32)),
                  ),
                  child: Column(children: [
                    // Month picker
                    Row(children: [
                      GestureDetector(onTap: _prevMonth,
                          child: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), shape: BoxShape.circle),
                              child: const Icon(Icons.chevron_left, color: Colors.white, size: 20))),
                      const SizedBox(width: 12),
                      Expanded(child: Text(
                        DateFormat('MMMM yyyy', 'vi').format(_selectedMonth),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                      )),
                      const SizedBox(width: 12),
                      GestureDetector(onTap: _nextMonth,
                          child: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), shape: BoxShape.circle),
                              child: const Icon(Icons.chevron_right, color: Colors.white, size: 20))),
                      const SizedBox(width: 8),
                      // Export button — Gold only
                      GestureDetector(
                        onTap: () {
                          if (_isGold) {
                            _showExportSheet(context, isDark, card, border, txt);
                          } else {
                            GoldGate.show(context);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]),
                            borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                          ),
                          child: Row(children: [
                            const Icon(Icons.download_rounded, color: Colors.white, size: 14),
                            const SizedBox(width: 4),
                            Text(_isGold ? 'Xuất' : 'Gold', style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 20),

                    // Summary cards
                    Row(children: [
                      Expanded(child: _HeaderStat(label: 'Thu nhập', value: _fmt.format(totalI), color: AppTheme.income, icon: Icons.arrow_downward_rounded)),
                      const SizedBox(width: 10),
                      Expanded(child: _HeaderStat(label: 'Chi tiêu', value: _fmt.format(totalE), color: AppTheme.expense, icon: Icons.arrow_upward_rounded)),
                      const SizedBox(width: 10),
                      Expanded(child: _HeaderStat(
                        label: netSaving >= 0 ? 'Tiết kiệm' : 'Thiếu hụt',
                        value: _fmt.format(netSaving.abs()),
                        color: netSaving >= 0 ? Colors.white : AppTheme.warning,
                        icon: netSaving >= 0 ? Icons.savings_rounded : Icons.warning_amber_rounded,
                      )),
                    ]),
                  ]),
                ),
              ),

              SliverPadding(
                padding: const EdgeInsets.all(20),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([

                    // ── Tab selector ──────────────────────────
                    _TabSelector(
                      selected: _selectedTab,
                      onTab: (i) => setState(() => _selectedTab = i),
                      isDark: isDark,
                      card: card,
                      border: border,
                      txt: txt,
                      muted: muted,
                    ),
                    const SizedBox(height: 20),

                    // ── Tab content ───────────────────────────

                    /// 🟡🟢🔵⚪ (0→4) = NGÀY / TUẦN / THÁNG / NĂM / TẤT CẢ
                    if (_selectedTab <= 4) ...[
                      if (catMap.isNotEmpty) ...[
                        _DonutChart(
                          catMap: catMap,
                          sortedCats: sortedCats,
                          totalE: totalE,
                          touchedIndex: _touchedIndex,
                          onTouch: (i) => setState(() => _touchedIndex = i),
                          catColor: _catColor,
                          fmt: _fmt,
                          isDark: isDark,
                          card: card,
                          border: border,
                          txt: txt,
                          muted: muted,
                        ),
                        const SizedBox(height: 20),
                        _TopCategories(
                          sortedCats: sortedCats,
                          totalE: totalE,
                          catColor: _catColor,
                          fmt: _fmt,
                          isDark: isDark,
                          card: card,
                          border: border,
                          txt: txt,
                          muted: muted,
                        ),
                      ] else
                        _EmptyState(
                          msg: 'Không có dữ liệu',
                          isDark: isDark,
                        ),
                    ],

                    /// 🔴 5 - SO SÁNH (giữ riêng)
                    if (_selectedTab == 5)
                      _ComparisonView(
                        currentMonth: _selectedMonth,
                        currentTx: txs,
                        lastMonthFuture: _lastMonthTx(),
                        fmt: _fmt,
                        isDark: isDark,
                        card: card,
                        border: border,
                        txt: txt,
                        muted: muted,
                      ),

                    const SizedBox(height: 100),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ── Fetch transactions for export ───────────────────────
  Future<Map<String, dynamic>> _fetchExportData() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return {};
    final start = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
    final end   = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1);
    final snap  = await FirebaseFirestore.instance
        .collection('users').doc(email).collection('transactions')
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('date', isLessThan: Timestamp.fromDate(end))
        .get();
    final txs     = snap.docs.map((d) => d.data()).toList();
    double totalI = 0, totalE = 0;
    final Map<String, double> catBreakdown = {};
    for (final tx in txs) {
      final amt  = (tx['amount'] as num).toDouble();
      final type = tx['type'] as String? ?? 'expense';
      final cat  = tx['category'] as String? ?? 'Khác';
      if (type == 'expense') { totalE += amt; catBreakdown[cat] = (catBreakdown[cat] ?? 0) + amt; }
      else { totalI += amt; }
    }
    return {'txs': txs, 'totalI': totalI, 'totalE': totalE, 'cats': catBreakdown};
  }

  void _showExportSheet(BuildContext ctx, bool isDark, Color card, Color border, Color txt) {
    final monthLabel = '${_selectedMonth.month.toString().padLeft(2, '0')}-${_selectedMonth.year}';
    showModalBottomSheet(
      context: ctx, backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: card, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          const Text('Xuất báo cáo', style: TextStyle(fontFamily: 'Montserrat', fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('Tháng $monthLabel — Gold Member', style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: Colors.grey.shade500)),
          const SizedBox(height: 20),
          // PDF
          _ExportOption(icon: Icons.picture_as_pdf_rounded, label: 'Xuất PDF', subtitle: 'Báo cáo đẹp, có thể in', color: AppTheme.expense, txt: txt,
              onTap: () async {
                Navigator.pop(ctx);
                _showExporting('PDF');
                final data = await _fetchExportData();
                await ExportService.exportPDF(monthLabel: monthLabel,
                    totalIncome: data['totalI'], totalExpense: data['totalE'],
                    transactions: List<Map<String,dynamic>>.from(data['txs']),
                    categoryBreakdown: Map<String,double>.from(data['cats']));
              }),
          const SizedBox(height: 10),
          // Excel
          _ExportOption(icon: Icons.table_chart_rounded, label: 'Xuất Excel', subtitle: 'Dữ liệu đầy đủ cho phân tích', color: AppTheme.income, txt: txt,
              onTap: () async {
                Navigator.pop(ctx);
                _showExporting('Excel');
                final data = await _fetchExportData();
                await ExportService.exportExcel(monthLabel: monthLabel,
                    totalIncome: data['totalI'], totalExpense: data['totalE'],
                    transactions: List<Map<String,dynamic>>.from(data['txs']),
                    categoryBreakdown: Map<String,double>.from(data['cats']));
              }),
          const SizedBox(height: 10),
          // CSV
          _ExportOption(icon: Icons.description_rounded, label: 'Xuất CSV', subtitle: 'Nhỏ gọn, dễ xử lý', color: AppTheme.primary, txt: txt,
              onTap: () async {
                Navigator.pop(ctx);
                _showExporting('CSV');
                final data = await _fetchExportData();
                await ExportService.exportCSV(monthLabel: monthLabel,
                    transactions: List<Map<String,dynamic>>.from(data['txs']));
              }),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  void _showExporting(String type) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text('Đang xuất $type... ✨', style: const TextStyle(fontFamily: 'Montserrat')),
    backgroundColor: AppTheme.primary, behavior: SnackBarBehavior.floating,
    duration: const Duration(seconds: 2),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
  ));
}

// ── Tab Selector ───────────────────────────────────────────
class _TabSelector extends StatelessWidget {
  final int selected; final void Function(int) onTab;
  final bool isDark; final Color card, border, txt, muted;
  const _TabSelector({required this.selected, required this.onTab, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  @override
  Widget build(BuildContext context) {
    final tabs = ['Ngày', 'Tuần', 'Tháng', 'Năm', 'Tất cả', 'So sánh'];
    return Container(
      height: 44, padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(14), border: Border.all(color: border)),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final sel = selected == i;
          return Expanded(
            child: GestureDetector(
              onTap: () => onTab(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  gradient: sel ? AppTheme.primaryGradient : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(child: Text(tabs[i], style: TextStyle(
                  fontFamily: 'Montserrat', fontSize: 12, fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                  color: sel ? Colors.white : muted,
                ))),
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ── Header Stat ────────────────────────────────────────────
class _HeaderStat extends StatelessWidget {
  final String label, value; final Color color; final IconData icon;
  const _HeaderStat({required this.label, required this.value, required this.color, required this.icon});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
    child: Column(children: [
      Icon(icon, color: color, size: 16),
      const SizedBox(height: 4),
      Text(value, style: TextStyle(fontFamily: 'Montserrat', color: color, fontSize: 12, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
      Text(label, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white54, fontSize: 10)),
    ]),
  );
}

// ── Donut Chart ────────────────────────────────────────────
class _DonutChart extends StatelessWidget {
  final Map<String, double> catMap;
  final List<MapEntry<String, double>> sortedCats;
  final double totalE; final int touchedIndex;
  final void Function(int) onTouch;
  final Color Function(String) catColor;
  final NumberFormat fmt;
  final bool isDark; final Color card, border, txt, muted;
  const _DonutChart({required this.catMap, required this.sortedCats, required this.totalE, required this.touchedIndex, required this.onTouch, required this.catColor, required this.fmt, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: border), boxShadow: isDark ? null : AppTheme.cardShadow),
      child: Row(
        children: [
          SizedBox(
            width: 140, height: 140,
            child: PieChart(PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 40,
              pieTouchData: PieTouchData(
                touchCallback: (_, res) {
                  final idx = res?.touchedSection?.touchedSectionIndex ?? -1;
                  onTouch(idx);
                },
              ),
              sections: sortedCats.take(6).toList().asMap().entries.map((entry) {
                final i = entry.key; final e = entry.value;
                final isTouched = touchedIndex == i;
                return PieChartSectionData(
                  value: e.value,
                  color: catColor(e.key),
                  radius: isTouched ? 52 : 44,
                  title: isTouched ? '${(e.value / totalE * 100).toStringAsFixed(0)}%' : '',
                  titleStyle: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                );
              }).toList(),
            )),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: sortedCats.take(5).toList().asMap().entries.map((entry) {
                final e = entry.value;
                final pct = (e.value / totalE * 100);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: catColor(e.key), shape: BoxShape.circle)),
                    const SizedBox(width: 7),
                    Expanded(child: Text(e.key, style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, fontWeight: FontWeight.w600, color: txt), overflow: TextOverflow.ellipsis)),
                    Text('${pct.toStringAsFixed(0)}%', style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: muted)),
                  ]),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Top Categories ─────────────────────────────────────────
class _TopCategories extends StatelessWidget {
  final List<MapEntry<String, double>> sortedCats;
  final double totalE; final Color Function(String) catColor;
  final NumberFormat fmt;
  final bool isDark; final Color card, border, txt, muted;
  const _TopCategories({required this.sortedCats, required this.totalE, required this.catColor, required this.fmt, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: border), boxShadow: isDark ? null : AppTheme.cardShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Top chi tiêu', style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w700, color: txt)),
        const SizedBox(height: 14),
        ...sortedCats.take(5).toList().asMap().entries.map((entry) {
          final i = entry.key; final e = entry.value;
          final pct = totalE > 0 ? e.value / totalE : 0.0;
          final color = catColor(e.key);
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(children: [
              Row(children: [
                Container(
                  width: 28, height: 28,
                  decoration: BoxDecoration(
                    color: i == 0 ? color : color.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Center(child: Text('${i + 1}', style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w800, color: i == 0 ? Colors.white : color))),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(e.key, style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w600, color: txt))),
                Text(fmt.format(e.value), style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w700, color: color)),
              ]),
              const SizedBox(height: 6),
              ClipRRect(borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: pct.clamp(0, 1), minHeight: 5,
                  backgroundColor: color.withValues(alpha: 0.1),
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
            ]),
          );
        }),
      ]),
    );
  }
}

// ── Weekly View ────────────────────────────────────────────
class _WeeklyView extends StatelessWidget {
  final List<double> weekly; final NumberFormat fmt;
  final bool isDark; final Color card, border, txt, muted;
  const _WeeklyView({required this.weekly, required this.fmt, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  @override
  Widget build(BuildContext context) {
    final maxV = weekly.fold(0.0, (m, v) => v > m ? v : m);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: border), boxShadow: isDark ? null : AppTheme.cardShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Chi tiêu theo tuần', style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w700, color: txt)),
        const SizedBox(height: 20),
        SizedBox(
          height: 130,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(4, (i) {
              final val  = weekly[i];
              final frac = maxV > 0 ? val / maxV : 0.0;
              final isMax = val == maxV && val > 0;
              return Expanded(child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  if (val > 0) Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(_short(val), style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, fontWeight: FontWeight.w700, color: isMax ? AppTheme.expense : muted)),
                  ),
                  AnimatedContainer(
                    duration: Duration(milliseconds: 400 + i * 100),
                    height: (frac * 90).clamp(4, 90),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isMax ? [AppTheme.expense, const Color(0xFFFF8C00)] : [AppTheme.primary.withValues(alpha: 0.6), AppTheme.primary],
                        begin: Alignment.topCenter, end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('T${i + 1}', style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w600, color: isMax ? AppTheme.expense : muted)),
                  Text(fmt.format(val), style: TextStyle(fontFamily: 'Montserrat', fontSize: 9, color: muted), overflow: TextOverflow.ellipsis),
                ]),
              ));
            }),
          ),
        ),
      ]),
    );
  }
  String _short(double v) => v >= 1e6 ? '${(v/1e6).toStringAsFixed(1)}Tr' : v >= 1e3 ? '${(v/1e3).toStringAsFixed(0)}K' : v.toStringAsFixed(0);
}

// ── Comparison View ────────────────────────────────────────
class _ComparisonView extends StatelessWidget {
  final DateTime currentMonth;
  final List<Map<String, dynamic>> currentTx;
  final Future<List<Map<String, dynamic>>> lastMonthFuture;
  final NumberFormat fmt;
  final bool isDark; final Color card, border, txt, muted;
  const _ComparisonView({required this.currentMonth, required this.currentTx, required this.lastMonthFuture, required this.fmt, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  double _sumExpense(List<Map<String, dynamic>> txs) =>
      txs.where((t) => t['type'] == 'expense').fold(0.0, (s, t) => s + (t['amount'] as num).toDouble());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: lastMonthFuture,
      builder: (_, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: AppTheme.primary));
        final curE  = _sumExpense(currentTx);
        final lastE = _sumExpense(snap.data!);
        final diff  = curE - lastE;
        final pct   = lastE > 0 ? (diff / lastE * 100) : 0.0;
        final last  = DateTime(currentMonth.year, currentMonth.month - 1);

        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: border), boxShadow: isDark ? null : AppTheme.cardShadow),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('So sánh chi tiêu', style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w700, color: txt)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _CompareBar(
                label: DateFormat('MM/yyyy').format(last), value: lastE,
                maxValue: curE > lastE ? curE : lastE,
                color: muted, fmt: fmt, txt: txt, muted: muted,
              )),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _CompareBar(
                label: DateFormat('MM/yyyy').format(currentMonth), value: curE,
                maxValue: curE > lastE ? curE : lastE,
                color: AppTheme.primary, fmt: fmt, txt: txt, muted: muted,
              )),
            ]),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: (diff >= 0 ? AppTheme.expense : AppTheme.income).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: (diff >= 0 ? AppTheme.expense : AppTheme.income).withValues(alpha: 0.2)),
              ),
              child: Row(children: [
                Icon(diff >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                    color: diff >= 0 ? AppTheme.expense : AppTheme.income, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(
                  diff >= 0
                      ? 'Tháng này tăng ${pct.toStringAsFixed(1)}% (+${fmt.format(diff.abs())})'
                      : 'Tháng này giảm ${pct.abs().toStringAsFixed(1)}% (-${fmt.format(diff.abs())})',
                  style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w600,
                      color: diff >= 0 ? AppTheme.expense : AppTheme.income),
                )),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

class _CompareBar extends StatelessWidget {
  final String label; final double value, maxValue;
  final Color color, txt, muted; final NumberFormat fmt;
  const _CompareBar({required this.label, required this.value, required this.maxValue, required this.color, required this.txt, required this.muted, required this.fmt});
  @override
  Widget build(BuildContext context) {
    final frac = maxValue > 0 ? (value / maxValue).clamp(0.0, 1.0) : 0.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(label, style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: muted)),
        const Spacer(),
        Text(fmt.format(value), style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w700, color: txt)),
      ]),
      const SizedBox(height: 6),
      ClipRRect(borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(value: frac, minHeight: 10, backgroundColor: color.withValues(alpha: 0.1), valueColor: AlwaysStoppedAnimation(color)),
      ),
    ]);
  }
}

class _ExportOption extends StatelessWidget {
  final IconData icon; final String label, subtitle;
  final Color color, txt;
  final VoidCallback? onTap;
  const _ExportOption({required this.icon, required this.label, required this.subtitle, required this.color, required this.txt, this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(AppTheme.radiusMd), border: Border.all(color: color.withValues(alpha: 0.2))),
      child: Row(children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 20)),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w700, color: txt)),
          Text(subtitle, style: const TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: AppTheme.lightMuted)),
        ])),
        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
            child: const Text('Gold', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700))),
      ]),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  final String msg; final bool isDark;
  const _EmptyState({required this.msg, required this.isDark});
  @override
  Widget build(BuildContext context) => Container(
    height: 160,
    decoration: BoxDecoration(color: isDark ? AppTheme.darkCard : Colors.white, borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
    child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.bar_chart_outlined, size: 40, color: Colors.grey.shade400),
      const SizedBox(height: 10),
      Text(msg, style: TextStyle(fontFamily: 'Montserrat', color: Colors.grey.shade500, fontSize: 13)),
    ])),
  );
}

class _DailyView extends StatelessWidget {
  final List<Map<String, dynamic>> txs;
  final NumberFormat fmt;

  const _DailyView({required this.txs, required this.fmt});

  @override
  Widget build(BuildContext context) {
    final Map<int, double> hourMap = {};

    for (final tx in txs) {
      if (tx['type'] == 'expense') {
        final date = (tx['date'] as Timestamp).toDate();
        final h = date.hour;
        hourMap[h] = (hourMap[h] ?? 0) + (tx['amount'] as num).toDouble();
      }
    }

    return Column(
      children: hourMap.entries.map((e) {
        return ListTile(
          leading: Text('${e.key}h'),
          title: LinearProgressIndicator(value: e.value / 1000000),
          trailing: Text(fmt.format(e.value)),
        );
      }).toList(),
    );
  }
}
class _YearlyView extends StatelessWidget {
  final List<Map<String, dynamic>> txs;
  final NumberFormat fmt;

  const _YearlyView({required this.txs, required this.fmt});

  @override
  Widget build(BuildContext context) {
    final Map<int, double> monthMap = {};

    for (final tx in txs) {
      if (tx['type'] == 'expense') {
        final date = (tx['date'] as Timestamp).toDate();
        final m = date.month;
        monthMap[m] = (monthMap[m] ?? 0) + (tx['amount'] as num).toDouble();
      }
    }

    return Column(
      children: monthMap.entries.map((e) {
        return ListTile(
          leading: Text('Tháng ${e.key}'),
          title: LinearProgressIndicator(value: e.value / 10000000),
          trailing: Text(fmt.format(e.value)),
        );
      }).toList(),
    );
  }
}