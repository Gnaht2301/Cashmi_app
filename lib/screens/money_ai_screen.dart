import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../services/money_ai_service.dart';
import '../models/money_ai_result.dart';
import '../models/app_theme.dart';

class MoneyAIScreen extends StatefulWidget {
  const MoneyAIScreen({super.key});
  @override State<MoneyAIScreen> createState() => _MoneyAIScreenState();
}

class _MoneyAIScreenState extends State<MoneyAIScreen> {
  final _service      = MoneyAIService();
  final _chatCtrl     = TextEditingController();
  final _scrollCtrl   = ScrollController();
  final _currency     = NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);

  late Future<MoneyAIResult> _future;
  MoneyAIResult? _result;
  final _chatHistory  = <_ChatMsg>[];
  bool _chatLoading   = false;
  bool _chatOpen      = false;

  @override
  void initState() {
    super.initState();
    _future = _service.analyzeCurrentMonth()..then((r) => setState(() => _result = r));
  }

  @override
  void dispose() {
    _chatCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendChat(String q) async {
    if (q.trim().isEmpty || _result == null) return;
    setState(() {
      _chatHistory.add(_ChatMsg(text: q, isUser: true));
      _chatLoading = true;
      _chatCtrl.clear();
    });
    await Future.delayed(const Duration(milliseconds: 600));
    final reply = await _service.chat(q, _result!);
    setState(() {
      _chatHistory.add(_ChatMsg(text: reply, isUser: false));
      _chatLoading = false;
    });
    await Future.delayed(const Duration(milliseconds: 100));
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(_scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg     = isDark ? AppTheme.darkBg      : AppTheme.lightBg;
    final card   = isDark ? AppTheme.darkCard     : Colors.white;
    final border = isDark ? AppTheme.darkBorder   : AppTheme.lightBorder;
    final txt    = isDark ? Colors.white          : const Color(0xFF1F2937);
    final muted  = isDark ? Colors.white54        : AppTheme.lightMuted;

    return Scaffold(
      backgroundColor: bg,
      body: FutureBuilder<MoneyAIResult>(
        future: _future,
        builder: (ctx, snap) {
          final loading = snap.connectionState == ConnectionState.waiting;
          final r       = snap.data;

          return CustomScrollView(
            slivers: [
              // ── Header ──────────────────────────────────
              SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 56, 20, 28),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFF9333EA)],
                      begin: Alignment.topLeft, end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.only(bottomLeft: Radius.circular(32), bottomRight: Radius.circular(32)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          // ── Back button ─────────────────
                          GestureDetector(
                            onTap: () => Navigator.maybePop(context),
                            child: Container(
                              width: 38, height: 38,
                              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), shape: BoxShape.circle),
                              child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
                            child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 22),
                          ),
                          const SizedBox(width: 12),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Money AI', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                              Text('Phân tích tài chính thông minh', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white60, fontSize: 12)),
                            ],
                          ),
                          const Spacer(),
                          // Chat button
                          GestureDetector(
                            onTap: () => setState(() => _chatOpen = !_chatOpen),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: _chatOpen ? Colors.white : Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.chat_bubble_outline_rounded, size: 15,
                                      color: _chatOpen ? const Color(0xFF6366F1) : Colors.white),
                                  const SizedBox(width: 6),
                                  Text('AI Chat', style: TextStyle(
                                    fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w700,
                                    color: _chatOpen ? const Color(0xFF6366F1) : Colors.white,
                                  )),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (!loading && r != null) ...[
                        const SizedBox(height: 24),
                        // Score ring
                        Row(
                          children: [
                            _ScoreRing(score: r.score),
                            const SizedBox(width: 20),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_scoreLabel(r.score), style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 6),
                                  Text(r.insight, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white70, fontSize: 12, height: 1.5)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (loading) ...[
                        const SizedBox(height: 24),
                        const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
                        const SizedBox(height: 8),
                        const Center(child: Text('Đang phân tích...', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white60, fontSize: 12))),
                      ],
                    ],
                  ),
                ),
              ),

              if (loading) const SliverFillRemaining(child: Center(child: SizedBox.shrink())),

              if (!loading && r != null) ...[
                SliverPadding(
                  padding: const EdgeInsets.all(20),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([

                      // ── AI Chat ───────────────────────────
                      if (_chatOpen) ...[
                        _AIChatWidget(
                          history: _chatHistory,
                          loading: _chatLoading,
                          ctrl: _chatCtrl,
                          scrollCtrl: _scrollCtrl,
                          onSend: _sendChat,
                          isDark: isDark,
                          card: card,
                          border: border,
                          txt: txt,
                          muted: muted,
                        ),
                        const SizedBox(height: 20),
                      ],

                      // ── Alerts ────────────────────────────
                      if (r.alerts.isNotEmpty) ...[
                        _sectionTitle('Cảnh báo thông minh', Icons.warning_amber_rounded, const Color(0xFFF59E0B), txt),
                        const SizedBox(height: 10),
                        ...r.alerts.map((a) => _AlertCard(alert: a, isDark: isDark, card: card, border: border, txt: txt)),
                        const SizedBox(height: 20),
                      ],

                      // ── Financial Summary ─────────────────
                      _sectionTitle('Tóm tắt tài chính', Icons.account_balance_wallet_outlined, AppTheme.primary, txt),
                      const SizedBox(height: 10),
                      _SummaryRow(r: r, currency: _currency, isDark: isDark, card: card, border: border, txt: txt, muted: muted),
                      const SizedBox(height: 20),

                      // ── AI Insight Card ───────────────────
                      _sectionTitle('AI Insight', Icons.lightbulb_outline_rounded, const Color(0xFF845EC2), txt),
                      const SizedBox(height: 10),
                      _InsightCard(r: r, currency: _currency, isDark: isDark, card: card, border: border, txt: txt, muted: muted),
                      const SizedBox(height: 20),

                      // ── Spending Prediction ───────────────
                      _sectionTitle('Dự đoán cuối tháng', Icons.trending_up_rounded, AppTheme.income, txt),
                      const SizedBox(height: 10),
                      _PredictionCard(r: r, currency: _currency, isDark: isDark, card: card, border: border, txt: txt, muted: muted),
                      const SizedBox(height: 20),

                      // ── Category Breakdown ────────────────
                      if (r.categoryBreakdown.isNotEmpty) ...[
                        _sectionTitle('Phân tích danh mục', Icons.pie_chart_outline_rounded, AppTheme.accent, txt),
                        const SizedBox(height: 10),
                        _CategoryBreakdown(r: r, currency: _currency, isDark: isDark, card: card, border: border, txt: txt, muted: muted),
                        const SizedBox(height: 20),
                      ],

                      // ── Weekly Trend ──────────────────────
                      _sectionTitle('Xu hướng theo tuần', Icons.show_chart_rounded, const Color(0xFF4D96FF), txt),
                      const SizedBox(height: 10),
                      _WeeklyTrend(r: r, currency: _currency, isDark: isDark, card: card, border: border, txt: txt, muted: muted),
                      const SizedBox(height: 20),

                      // ── Smart Budget Suggestions ──────────
                      _sectionTitle('Gợi ý ngân sách AI', Icons.auto_fix_high_rounded, AppTheme.income, txt),
                      const SizedBox(height: 10),
                      _SmartBudgetCard(r: r, currency: _currency, isDark: isDark, card: card, border: border, txt: txt, muted: muted),

                      const SizedBox(height: 100),
                    ]),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _sectionTitle(String title, IconData icon, Color color, Color txt) => Row(
    children: [
      Container(width: 32, height: 32,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)),
          child: Icon(icon, color: color, size: 17)),
      const SizedBox(width: 10),
      Text(title, style: TextStyle(fontFamily: 'Montserrat', fontSize: 14, fontWeight: FontWeight.w700, color: txt)),
    ],
  );

  String _scoreLabel(int s) {
    if (s >= 90) return 'Xuất sắc 🏆';
    if (s >= 75) return 'Tốt 👍';
    if (s >= 55) return 'Trung bình ⚠️';
    return 'Cần cải thiện 🔴';
  }
}

// ── Score Ring ─────────────────────────────────────────────
class _ScoreRing extends StatelessWidget {
  final int score;
  const _ScoreRing({required this.score});
  @override
  Widget build(BuildContext context) {
    final color = score >= 75 ? AppTheme.income : score >= 55 ? AppTheme.warning : AppTheme.expense;
    return SizedBox(
      width: 72, height: 72,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: score / 100,
            strokeWidth: 6,
            backgroundColor: Colors.white.withValues(alpha: 0.2),
            valueColor: AlwaysStoppedAnimation(color),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$score', style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
              const Text('/ 100', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white54, fontSize: 9)),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Alert Card ─────────────────────────────────────────────
class _AlertCard extends StatelessWidget {
  final SpendingAlert alert;
  final bool isDark; final Color card, border, txt;
  const _AlertCard({required this.alert, required this.isDark, required this.card, required this.border, required this.txt});
  @override
  Widget build(BuildContext context) {
    final color = alert.type == 'spike' ? AppTheme.expense : alert.type == 'prediction' ? AppTheme.income : AppTheme.warning;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Text(alert.emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 12),
          Expanded(child: Text(alert.message, style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, color: txt, height: 1.4))),
        ],
      ),
    );
  }
}

// ── Summary Row ────────────────────────────────────────────
class _SummaryRow extends StatelessWidget {
  final MoneyAIResult r;
  final NumberFormat currency;
  final bool isDark; final Color card, border, txt, muted;
  const _SummaryRow({required this.r, required this.currency, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _StatBox(label: 'Thu nhập', value: currency.format(r.totalIncome), color: AppTheme.income, icon: Icons.arrow_downward_rounded, isDark: isDark, card: card, border: border, txt: txt, muted: muted)),
        const SizedBox(width: 10),
        Expanded(child: _StatBox(label: 'Chi tiêu', value: currency.format(r.totalExpense), color: AppTheme.expense, icon: Icons.arrow_upward_rounded, isDark: isDark, card: card, border: border, txt: txt, muted: muted)),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label, value; final Color color; final IconData icon;
  final bool isDark; final Color card, border, txt, muted;
  const _StatBox({required this.label, required this.value, required this.color, required this.icon, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: border), boxShadow: isDark ? null : AppTheme.cardShadow),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 28, height: 28, decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: color, size: 14)),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: muted, fontWeight: FontWeight.w500)),
      ]),
      const SizedBox(height: 8),
      Text(value, style: TextStyle(fontFamily: 'Montserrat', fontSize: 15, fontWeight: FontWeight.w800, color: color)),
    ]),
  );
}

// ── Insight Card ───────────────────────────────────────────
class _InsightCard extends StatelessWidget {
  final MoneyAIResult r; final NumberFormat currency;
  final bool isDark; final Color card, border, txt, muted;
  const _InsightCard({required this.r, required this.currency, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF1A1040), Color(0xFF2D1B6E)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: [BoxShadow(color: const Color(0xFF6366F1).withValues(alpha: 0.25), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.auto_awesome_rounded, color: Color(0xFFFFD700), size: 18),
            const SizedBox(width: 8),
            const Text('AI Insight', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
              child: Text('Tháng ${DateTime.now().month}', style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white54, fontSize: 10)),
            ),
          ]),
          const SizedBox(height: 14),

          // Top category highlight
          if (r.topCategory.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                const Icon(Icons.restaurant_rounded, color: Color(0xFFFF6B6B), size: 20),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Danh mục chi tiêu nhiều nhất', style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white54, fontSize: 11)),
                  const SizedBox(height: 2),
                  Text('${r.topCategory}  •  ${r.topCategoryPercent.toStringAsFixed(0)}% tổng chi',
                      style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                ])),
                Text(currency.format(r.topCategoryAmount),
                    style: const TextStyle(fontFamily: 'Montserrat', color: Color(0xFFFF6B6B), fontWeight: FontWeight.w800, fontSize: 13)),
              ]),
            ),
            const SizedBox(height: 10),
          ],

          // Trend
          Row(children: [
            Icon(r.percentChange >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                color: r.percentChange >= 0 ? AppTheme.expense : AppTheme.income, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(
              r.percentChange == 0
                  ? 'Không đổi so với tháng trước'
                  : '${r.percentChange >= 0 ? "Tăng" : "Giảm"} ${r.percentChange.abs().toStringAsFixed(1)}% so với tháng trước',
              style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white70, fontSize: 12),
            )),
          ]),

          if (r.suggestedReduction > 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: AppTheme.income.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10), border: Border.all(color: AppTheme.income.withValues(alpha: 0.3))),
              child: Row(children: [
                const Icon(Icons.lightbulb_rounded, color: AppTheme.income, size: 15),
                const SizedBox(width: 8),
                Expanded(child: Text(
                  'Gợi ý: Giảm ${r.topCategory} ${currency.format(r.suggestedReduction)} để tiết kiệm tốt hơn',
                  style: const TextStyle(fontFamily: 'Montserrat', color: AppTheme.income, fontSize: 12, fontWeight: FontWeight.w600),
                )),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Prediction Card ────────────────────────────────────────
class _PredictionCard extends StatelessWidget {
  final MoneyAIResult r; final NumberFormat currency;
  final bool isDark; final Color card, border, txt, muted;
  const _PredictionCard({required this.r, required this.currency, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  @override
  Widget build(BuildContext context) {
    final willSave = r.predictedSavings > 0;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: border),
        boxShadow: isDark ? null : AppTheme.cardShadow,
      ),
      child: Column(
        children: [
          Row(children: [
            Container(width: 40, height: 40,
                decoration: BoxDecoration(color: AppTheme.income.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.insights_rounded, color: AppTheme.income, size: 20)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Dự đoán cuối tháng ${DateTime.now().month}', style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w700, color: txt)),
              Text('Dựa trên ${DateTime.now().day} ngày hiện tại', style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: muted)),
            ])),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: _PredBox(label: 'Chi tiêu dự kiến', value: currency.format(r.predictedExpense), color: AppTheme.expense, txt: txt, muted: muted)),
            const SizedBox(width: 10),
            Expanded(child: _PredBox(
              label: willSave ? 'Tiết kiệm được' : 'Thiếu hụt',
              value: currency.format(r.predictedSavings.abs()),
              color: willSave ? AppTheme.income : AppTheme.expense, txt: txt, muted: muted,
            )),
          ]),
          if (!willSave) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppTheme.expense.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10), border: Border.all(color: AppTheme.expense.withValues(alpha: 0.2))),
              child: Row(children: [
                const Icon(Icons.warning_amber_rounded, color: AppTheme.expense, size: 16),
                const SizedBox(width: 8),
                const Expanded(child: Text('Chi tiêu dự kiến vượt thu nhập tháng này!',
                    style: TextStyle(fontFamily: 'Montserrat', color: AppTheme.expense, fontSize: 12, fontWeight: FontWeight.w600))),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

class _PredBox extends StatelessWidget {
  final String label, value; final Color color, txt, muted;
  const _PredBox({required this.label, required this.value, required this.color, required this.txt, required this.muted});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withValues(alpha: 0.2))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: muted, fontWeight: FontWeight.w500)),
      const SizedBox(height: 4),
      Text(value, style: TextStyle(fontFamily: 'Montserrat', fontSize: 14, fontWeight: FontWeight.w800, color: color)),
    ]),
  );
}

// ── Category Breakdown ─────────────────────────────────────
class _CategoryBreakdown extends StatelessWidget {
  final MoneyAIResult r; final NumberFormat currency;
  final bool isDark; final Color card, border, txt, muted;
  const _CategoryBreakdown({required this.r, required this.currency, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  static const _catColors = {
    'Ăn uống': Color(0xFFFF6B6B), 'Mua sắm': Color(0xFF845EC2),
    'Di chuyển': Color(0xFF4D96FF), 'Hóa đơn': Color(0xFFFFA62B),
    'Giải trí': Color(0xFF06B6D4), 'Sức khỏe': Color(0xFF10B981),
    'Giáo dục': Color(0xFFF43F5E),
  };

  @override
  Widget build(BuildContext context) {
    final sorted = r.categoryBreakdown.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: border), boxShadow: isDark ? null : AppTheme.cardShadow),
      child: Column(
        children: sorted.take(6).toList().asMap().entries.map((entry) {
          final i = entry.key; final e = entry.value;
          final pct = r.totalExpense > 0 ? e.value / r.totalExpense : 0.0;
          final color = _catColors[e.key] ?? const Color(0xFF9CA3AF);
          return Padding(
            padding: EdgeInsets.only(bottom: i < sorted.length - 1 ? 12 : 0),
            child: Column(
              children: [
                Row(children: [
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(e.key, style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w600, color: txt))),
                  Text('${(pct * 100).toStringAsFixed(0)}%', style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: muted)),
                  const SizedBox(width: 8),
                  Text(currency.format(e.value), style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w700, color: txt)),
                ]),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pct.clamp(0.0, 1.0), minHeight: 6,
                    backgroundColor: color.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── Weekly Trend ───────────────────────────────────────────
class _WeeklyTrend extends StatelessWidget {
  final MoneyAIResult r; final NumberFormat currency;
  final bool isDark; final Color card, border, txt, muted;
  const _WeeklyTrend({required this.r, required this.currency, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  @override
  Widget build(BuildContext context) {
    final weeks  = r.weeklyExpenses;
    final maxVal = weeks.fold(0.0, (m, v) => v > m ? v : m);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: border), boxShadow: isDark ? null : AppTheme.cardShadow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 100,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(4, (i) {
                final val  = weeks[i];
                final frac = maxVal > 0 ? val / maxVal : 0.0;
                final isMax = val == maxVal && val > 0;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (val > 0) Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(_shortFmt(val), style: TextStyle(fontFamily: 'Montserrat', fontSize: 9, color: isMax ? AppTheme.expense : muted, fontWeight: FontWeight.w600)),
                        ),
                        AnimatedContainer(
                          duration: Duration(milliseconds: 400 + i * 100),
                          height: (frac * 70).clamp(4, 70),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: isMax
                                  ? [AppTheme.expense, const Color(0xFFFF8C00)]
                                  : [AppTheme.primary.withValues(alpha: 0.7), AppTheme.primary],
                              begin: Alignment.topCenter, end: Alignment.bottomCenter,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: List.generate(4, (i) => Expanded(
              child: Center(child: Text('Tuần ${i + 1}', style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: muted))),
            )),
          ),
        ],
      ),
    );
  }

  String _shortFmt(double v) {
    if (v >= 1e6) return '${(v / 1e6).toStringAsFixed(1)}Tr';
    if (v >= 1e3) return '${(v / 1e3).toStringAsFixed(0)}K';
    return v.toStringAsFixed(0);
  }
}

// ── Smart Budget Suggestions ───────────────────────────────
class _SmartBudgetCard extends StatelessWidget {
  final MoneyAIResult r; final NumberFormat currency;
  final bool isDark; final Color card, border, txt, muted;
  const _SmartBudgetCard({required this.r, required this.currency, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  @override
  Widget build(BuildContext context) {
    final income = r.totalIncome;
    if (income <= 0) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: border)),
        child: Center(child: Text('Ghi nhận thu nhập để nhận gợi ý ngân sách AI', style: TextStyle(fontFamily: 'Montserrat', color: muted, fontSize: 13))),
      );
    }

    final suggestions = [
      _BudgetSuggestion('Ăn uống',    income * 0.30, Icons.restaurant_rounded,         const Color(0xFFFF6B6B)),
      _BudgetSuggestion('Di chuyển',  income * 0.10, Icons.directions_car_rounded,      const Color(0xFF4D96FF)),
      _BudgetSuggestion('Mua sắm',    income * 0.15, Icons.shopping_bag_rounded,        const Color(0xFF845EC2)),
      _BudgetSuggestion('Tiết kiệm',  income * 0.20, Icons.savings_rounded,             AppTheme.income),
      _BudgetSuggestion('Hóa đơn',    income * 0.10, Icons.receipt_long_rounded,        const Color(0xFFFFA62B)),
      _BudgetSuggestion('Giải trí',   income * 0.05, Icons.sports_esports_rounded,      const Color(0xFF06B6D4)),
      _BudgetSuggestion('Dự phòng',   income * 0.10, Icons.health_and_safety_rounded,   const Color(0xFF10B981)),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: border), boxShadow: isDark ? null : AppTheme.cardShadow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppTheme.income.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12), border: Border.all(color: AppTheme.income.withValues(alpha: 0.2))),
            child: Row(children: [
              const Icon(Icons.auto_fix_high_rounded, color: AppTheme.income, size: 16),
              const SizedBox(width: 8),
              Expanded(child: Text(
                'Dựa trên thu nhập ${currency.format(income)} — Quy tắc 50/30/20',
                style: const TextStyle(fontFamily: 'Montserrat', color: AppTheme.income, fontSize: 12, fontWeight: FontWeight.w600),
              )),
            ]),
          ),
          const SizedBox(height: 14),
          ...suggestions.map((s) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              Container(width: 34, height: 34,
                  decoration: BoxDecoration(color: s.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: Icon(s.icon, color: s.color, size: 17)),
              const SizedBox(width: 12),
              Expanded(child: Text(s.label, style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w600, color: txt))),
              Text(currency.format(s.amount), style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w700, color: s.color)),
            ]),
          )),
        ],
      ),
    );
  }
}

class _BudgetSuggestion {
  final String label; final double amount; final IconData icon; final Color color;
  const _BudgetSuggestion(this.label, this.amount, this.icon, this.color);
}

// ── AI Chat Widget ─────────────────────────────────────────
class _AIChatWidget extends StatelessWidget {
  final List<_ChatMsg> history;
  final bool loading;
  final TextEditingController ctrl;
  final ScrollController scrollCtrl;
  final Future<void> Function(String) onSend;
  final bool isDark; final Color card, border, txt, muted;
  const _AIChatWidget({required this.history, required this.loading, required this.ctrl, required this.scrollCtrl, required this.onSend, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  static const _quickReplies = ['Chi nhiều nhất?', 'Dự đoán cuối tháng', 'Gợi ý tiết kiệm', 'So với tháng trước', 'Điểm tài chính'];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0D1117) : const Color(0xFFF0F4FF),
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)]),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppTheme.radiusLg)),
            ),
            child: const Row(
              children: [
                Icon(Icons.smart_toy_rounded, color: Colors.white, size: 18),
                SizedBox(width: 8),
                Text('Money AI Chat', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                Spacer(),
                Text('Hỏi gì cũng được 💬', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white54, fontSize: 10)),
              ],
            ),
          ),

          // Messages
          if (history.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: Color(0xFF845EC2), size: 32),
                  const SizedBox(height: 8),
                  Text('Hỏi AI về tài chính của bạn', style: TextStyle(fontFamily: 'Montserrat', color: muted, fontSize: 13)),
                ],
              ),
            )
          else
            SizedBox(
              height: 220,
              child: ListView.builder(
                controller: scrollCtrl,
                padding: const EdgeInsets.all(12),
                itemCount: history.length + (loading ? 1 : 0),
                itemBuilder: (_, i) {
                  if (i == history.length) return _TypingIndicator(isDark: isDark);
                  final msg = history[i];
                  return Align(
                    alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 260),
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: msg.isUser ? AppTheme.primary : card,
                        borderRadius: BorderRadius.circular(14),
                        border: msg.isUser ? null : Border.all(color: border),
                      ),
                      child: Text(msg.text, style: TextStyle(
                        fontFamily: 'Montserrat', fontSize: 12, height: 1.5,
                        color: msg.isUser ? Colors.white : txt,
                      )),
                    ),
                  );
                },
              ),
            ),

          // Quick replies
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: _quickReplies.map((q) => GestureDetector(
                onTap: () => onSend(q),
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                    border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
                  ),
                  child: Text(q, style: const TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: AppTheme.primary, fontWeight: FontWeight.w600)),
                ),
              )).toList(),
            ),
          ),
          const SizedBox(height: 8),

          // Input
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: ctrl,
                    style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, color: txt),
                    decoration: InputDecoration(
                      hintText: 'Hỏi AI về tài chính...',
                      hintStyle: TextStyle(fontFamily: 'Montserrat', color: muted, fontSize: 12),
                      filled: true, fillColor: card,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusFull), borderSide: BorderSide(color: border)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusFull), borderSide: BorderSide(color: border)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusFull), borderSide: const BorderSide(color: AppTheme.primary, width: 2)),
                    ),
                    onSubmitted: onSend,
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () { HapticFeedback.lightImpact(); onSend(ctrl.text); },
                  child: Container(
                    width: 40, height: 40,
                    decoration: const BoxDecoration(gradient: AppTheme.primaryGradient, shape: BoxShape.circle),
                    child: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  final bool isDark;
  const _TypingIndicator({required this.isDark});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? AppTheme.darkCard : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isDark ? AppTheme.darkBorder : AppTheme.lightBorder),
        ),
        child: Row(children: [
          _Dot(delay: 0), _Dot(delay: 200), _Dot(delay: 400),
        ]),
      ),
    ]),
  );
}

class _Dot extends StatefulWidget {
  final int delay;
  const _Dot({required this.delay});
  @override State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late Animation<double> _a;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))
      ..repeat(reverse: true);
    _a = CurvedAnimation(parent: _c, curve: Curves.easeInOut);
    Future.delayed(Duration(milliseconds: widget.delay), () { if (mounted) _c.forward(); });
  }
  @override void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _a,
    builder: (_, __) => Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      width: 6, height: 6,
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.4 + _a.value * 0.6),
        shape: BoxShape.circle,
      ),
    ),
  );
}

class _ChatMsg { final String text; final bool isUser; const _ChatMsg({required this.text, required this.isUser}); }