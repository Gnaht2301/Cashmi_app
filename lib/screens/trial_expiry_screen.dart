import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/app_theme.dart';
import '../services/gold_subscription_service.dart';

/// Hiển thị khi trial hết hạn và user có nhiều hơn 2 ví.
/// Cho phép user chọn 2 ví muốn giữ lại — ví còn lại bị khoá (không xoá).
class TrialExpiryScreen extends StatefulWidget {
  final TrialExpiryResult result;
  const TrialExpiryScreen({super.key, required this.result});
  @override State<TrialExpiryScreen> createState() => _TrialExpiryScreenState();
}

class _TrialExpiryScreenState extends State<TrialExpiryScreen> {
  final Set<String> _keepIds = {};
  bool _submitting = false;
  final _fmt = NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);

  int get _freeLimit => widget.result.freeLimit;
  List<Map<String, dynamic>> get _wallets => widget.result.wallets;

  bool get _canConfirm => _keepIds.length == _freeLimit;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightBg,
      body: SafeArea(
        child: Column(children: [
          // ── Header ──────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFD97706)]),
              borderRadius: BorderRadius.only(bottomLeft: Radius.circular(28), bottomRight: Radius.circular(28)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.warning_rounded, color: Colors.white, size: 36),
              const SizedBox(height: 12),
              const Text('Trial đã hết hạn', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                'Bạn đang có ${_wallets.length} ví. Gói Free chỉ cho phép $_freeLimit ví.\nHãy chọn $_freeLimit ví muốn giữ hoạt động.\nCác ví còn lại sẽ bị khoá (dữ liệu vẫn còn — nâng cấp Gold để mở lại).',
                style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.85), fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 12),
              // Progress indicator
              Row(children: [
                Text('Đã chọn: ', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.7), fontSize: 12)),
                Text('${_keepIds.length} / $_freeLimit ví', style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
              ]),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _keepIds.length / _freeLimit,
                  minHeight: 6,
                  backgroundColor: Colors.white.withValues(alpha: 0.3),
                  valueColor: const AlwaysStoppedAnimation(Colors.white),
                ),
              ),
            ]),
          ),

          // ── Wallet list ───────────────────────────
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: _wallets.length,
              itemBuilder: (_, i) {
                final w       = _wallets[i];
                final id      = w['id'] as String;
                final name    = w['name'] as String? ?? 'Ví';
                final balance = (w['balance'] as num? ?? 0).toDouble();
                final type    = w['type'] as String? ?? 'cash';
                final isKept  = _keepIds.contains(id);

                return GestureDetector(
                  onTap: () => setState(() {
                    if (isKept) {
                      _keepIds.remove(id);
                    } else if (_keepIds.length < _freeLimit) {
                      _keepIds.add(id);
                    }
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isKept ? AppTheme.income.withValues(alpha: 0.06) : Colors.white,
                      borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                      border: Border.all(
                        color: isKept ? AppTheme.income : AppTheme.lightBorder,
                        width: isKept ? 2 : 1,
                      ),
                      boxShadow: isKept ? [BoxShadow(color: AppTheme.income.withValues(alpha: 0.15), blurRadius: 12)] : AppTheme.cardShadow,
                    ),
                    child: Row(children: [
                      // Icon
                      Container(
                        width: 44, height: 44,
                        decoration: BoxDecoration(
                          color: (isKept ? AppTheme.income : AppTheme.primary).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _walletIcon(type),
                          color: isKept ? AppTheme.income : AppTheme.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 15,
                            color: isKept ? const Color(0xFF059669) : const Color(0xFF1F2937))),
                        const SizedBox(height: 3),
                        Text(_fmt.format(balance), style: TextStyle(fontFamily: 'Montserrat', fontSize: 13,
                            fontWeight: FontWeight.w600, color: isKept ? AppTheme.income : AppTheme.lightMuted)),
                      ])),
                      // Check / Lock indicator
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: isKept
                            ? const Icon(Icons.check_circle_rounded, color: AppTheme.income, size: 26, key: ValueKey('check'))
                            : (_keepIds.length >= _freeLimit
                            ? Icon(Icons.lock_rounded, color: Colors.grey.shade300, size: 22, key: const ValueKey('lock'))
                            : Icon(Icons.radio_button_unchecked_rounded, color: Colors.grey.shade300, size: 24, key: const ValueKey('empty'))),
                      ),
                    ]),
                  ),
                );
              },
            ),
          ),

          // ── Info box ───────────────────────────────
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(color: Colors.blue.shade100),
            ),
            child: Row(children: [
              Icon(Icons.info_outline_rounded, color: Colors.blue.shade400, size: 18),
              const SizedBox(width: 10),
              Expanded(child: Text(
                'Ví bị khoá không bị xoá. Nâng cấp Gold bất kỳ lúc nào để mở lại tất cả.',
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: Colors.blue.shade700, height: 1.4),
              )),
            ]),
          ),

          const SizedBox(height: 12),

          // ── Confirm button ─────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: AppTheme.gradientButton(
              label: _canConfirm
                  ? 'Xác nhận — Giữ ${_keepIds.length} ví'
                  : 'Chọn đủ $_freeLimit ví để tiếp tục',
              onTap: _canConfirm && !_submitting ? _confirm : null,
              icon: _canConfirm ? Icons.check_rounded : null,
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _confirm() async {
    setState(() => _submitting = true);
    final lockIds = _wallets
        .map((w) => w['id'] as String)
        .where((id) => !_keepIds.contains(id))
        .toList();
    try {
      await GoldTrialService.lockExcessWallets(
          keepIds: _keepIds.toList(), lockIds: lockIds);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Lỗi: $e'), backgroundColor: AppTheme.expense,
        ));
      }
    }
  }

  IconData _walletIcon(String type) {
    switch (type) {
      case 'bank':    return Icons.account_balance_rounded;
      case 'card':    return Icons.credit_card_rounded;
      case 'ewallet': return Icons.phone_android_rounded;
      case 'crypto':  return Icons.currency_bitcoin_rounded;
      case 'invest':  return Icons.trending_up_rounded;
      default:        return Icons.money_rounded;
    }
  }
}