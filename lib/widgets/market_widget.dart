import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/market_service.dart';
import '../models/app_theme.dart';

class MarketTicker extends StatefulWidget {
  const MarketTicker({super.key});
  @override State<MarketTicker> createState() => _MarketTickerState();
}

class _MarketTickerState extends State<MarketTicker> {
  List<MarketAsset> _assets = [];
  bool  _loading  = true;
  bool  _hasError = false;
  Timer? _timer;

  final _priceFmt = NumberFormat('#,##0.##');
  final _vndFmt   = NumberFormat('#,##0', 'vi_VN');

  @override
  void initState() {
    super.initState();
    _load();
    // Refresh every 60 seconds
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await MarketService.fetchAll();
      if (mounted) setState(() { _assets = data; _loading = false; _hasError = false; });
    } catch (_) {
      if (mounted) setState(() { _loading = false; _hasError = true; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card   = isDark ? AppTheme.darkCard   : Colors.white;
    final border = isDark ? AppTheme.darkBorder : AppTheme.lightBorder;
    final txt    = isDark ? Colors.white        : const Color(0xFF1F2937);
    final muted  = isDark ? Colors.white54      : AppTheme.lightMuted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Container(width: 6, height: 6,
              decoration: BoxDecoration(color: _loading ? AppTheme.warning : (_hasError ? Colors.grey : AppTheme.income), shape: BoxShape.circle)),
          const SizedBox(width: 7),
          Text('Thị trường', style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w700, color: muted, letterSpacing: 0.5)),
          const Spacer(),
          if (!_loading && !_hasError)
            Text('Cập nhật mỗi 60s', style: TextStyle(fontFamily: 'Montserrat', fontSize: 9, color: muted.withValues(alpha: 0.6))),
          if (_hasError)
            GestureDetector(
              onTap: () { setState(() => _loading = true); _load(); },
              child: Text('Thử lại', style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: AppTheme.primary, fontWeight: FontWeight.w600)),
            ),
        ]),
        const SizedBox(height: 10),

        if (_loading)
          SizedBox(
            height: 72,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 4,
              itemBuilder: (_, i) => _SkeletonCard(isDark: isDark, card: card, border: border),
            ),
          )
        else if (_hasError)
          Container(
            height: 56, alignment: Alignment.center,
            decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusMd), border: Border.all(color: border)),
            child: Text('Không thể tải dữ liệu thị trường', style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: muted)),
          )
        else
          ClipRect(  // ⚠️ FIX: prevent bottom overflow from card shadows
            child: SizedBox(
              height: 84,  // extra 8px for shadow
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _assets.length,
                itemBuilder: (_, i) {
                  final a = _assets[i];
                  final formatted = a.type == 'forex'
                      ? '${_vndFmt.format(a.price)}₫'
                      : '\$${_priceFmt.format(a.price)}';
                  return _AssetCard(
                    asset: a, price: formatted,
                    isDark: isDark, card: card, border: border, txt: txt, muted: muted,
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _AssetCard extends StatelessWidget {
  final MarketAsset asset;
  final String price;
  final bool isDark; final Color card, border, txt, muted;
  const _AssetCard({required this.asset, required this.price, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  static const _icons = {
    'BTC': '₿', 'ETH': 'Ξ', 'BNB': 'B', 'SOL': '◎',
    'USD': '\$', 'EUR': '€', 'XAU': '🥇',
  };
  static const _colors = {
    'BTC': Color(0xFFFF8C00), 'ETH': Color(0xFF627EEA),
    'BNB': Color(0xFFFFD700), 'SOL': Color(0xFF9945FF),
    'USD': Color(0xFF2E86AB), 'EUR': Color(0xFF003087),
    'XAU': Color(0xFFFFD700),
  };

  @override
  Widget build(BuildContext context) {
    final isUp   = asset.isUp;
    final color  = _colors[asset.symbol] ?? AppTheme.primary;
    final pctStr = '${isUp ? '+' : ''}${asset.changePercent24h.toStringAsFixed(2)}%';

    return Container(
      width: 116,
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: border),
        boxShadow: isDark ? null : AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 24, height: 24,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(7)),
              child: Center(child: Text(_icons[asset.symbol] ?? asset.symbol[0],
                  style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w800))),
            ),
            const SizedBox(width: 5),
            Expanded(child: Text(asset.symbol,
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w700, color: txt),
                overflow: TextOverflow.ellipsis)),
          ]),
          const SizedBox(height: 6),
          Text(price,
              style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, fontWeight: FontWeight.w700, color: txt),
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 3),
          // Only show % change for crypto/stocks, not forex
          if (asset.type != 'forex' || asset.changePercent24h != 0)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(isUp ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
                  color: isUp ? AppTheme.income : AppTheme.expense, size: 14),
              Text(pctStr, style: TextStyle(fontFamily: 'Montserrat', fontSize: 9, fontWeight: FontWeight.w700,
                  color: isUp ? AppTheme.income : AppTheme.expense)),
            ]),
        ],
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  final bool isDark; final Color card, border;
  const _SkeletonCard({required this.isDark, required this.card, required this.border});
  @override
  Widget build(BuildContext context) => Container(
    width: 116, margin: const EdgeInsets.only(right: 10),
    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: border)),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 40, height: 10, decoration: BoxDecoration(color: isDark ? Colors.white12 : Colors.grey.shade200, borderRadius: BorderRadius.circular(4))),
        const SizedBox(height: 8),
        Container(width: 80, height: 10, decoration: BoxDecoration(color: isDark ? Colors.white12 : Colors.grey.shade200, borderRadius: BorderRadius.circular(4))),
        const SizedBox(height: 6),
        Container(width: 50, height: 8, decoration: BoxDecoration(color: isDark ? Colors.white12 : Colors.grey.shade200, borderRadius: BorderRadius.circular(4))),
      ]),
    ),
  );
}