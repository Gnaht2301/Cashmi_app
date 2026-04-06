import 'dart:convert';
import 'dart:io';

class MarketAsset {
  final String symbol, name, currency, type;
  final double price, changePercent24h;
  const MarketAsset({
    required this.symbol, required this.name,
    required this.price,  required this.changePercent24h,
    required this.currency, required this.type,
  });
  bool get isUp => changePercent24h >= 0;
}

class MarketService {
  static const _geckoBase = 'https://api.coingecko.com/api/v3';
  static const _fxBase    = 'https://api.frankfurter.app';

  static Future<List<MarketAsset>> fetchAll() async {
    final results = await Future.wait([_fetchCrypto(), _fetchForex()]);
    return [...results[0], ...results[1]];
  }

  // ── helpers ──────────────────────────────────────────────
  static Future<String?> _get(String url) async {
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
      final req    = await client.getUrl(Uri.parse(url));
      req.headers.set('Accept', 'application/json');
      final res    = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) { client.close(); return null; }
      final body   = await res.transform(utf8.decoder).join();
      client.close();
      return body;
    } catch (_) { return null; }
  }

  static Future<List<MarketAsset>> _fetchCrypto() async {
    final body = await _get(
        '$_geckoBase/coins/markets?vs_currency=usd&ids=bitcoin,ethereum,binancecoin,solana'
            '&order=market_cap_desc&per_page=4&page=1&sparkline=false&price_change_percentage=24h');
    if (body == null) return _cryptoFallback();
    try {
      final data = json.decode(body) as List;
      return data.map((c) => MarketAsset(
        symbol:           (c['symbol'] as String).toUpperCase(),
        name:             c['name']          as String,
        price:            (c['current_price']              as num).toDouble(),
        changePercent24h: (c['price_change_percentage_24h'] as num? ?? 0).toDouble(),
        currency: 'USD', type: 'crypto',
      )).toList();
    } catch (_) { return _cryptoFallback(); }
  }

  static Future<List<MarketAsset>> _fetchForex() async {
    final body = await _get('$_fxBase/latest?from=USD&to=VND');
    if (body == null) return _forexFallback();
    try {
      final data = json.decode(body) as Map;
      final vnd  = (data['rates']?['VND'] as num?)?.toDouble() ?? 25000;
      return [MarketAsset(symbol: 'USD', name: 'Đô la Mỹ', price: vnd,
          changePercent24h: 0, currency: 'VND', type: 'forex')];
    } catch (_) { return _forexFallback(); }
  }

  static List<MarketAsset> _cryptoFallback() => const [
    MarketAsset(symbol: 'BTC', name: 'Bitcoin',  price: 67500, changePercent24h:  2.4, currency: 'USD', type: 'crypto'),
    MarketAsset(symbol: 'ETH', name: 'Ethereum', price: 3400,  changePercent24h:  1.8, currency: 'USD', type: 'crypto'),
    MarketAsset(symbol: 'BNB', name: 'BNB',      price: 580,   changePercent24h: -0.5, currency: 'USD', type: 'crypto'),
    MarketAsset(symbol: 'SOL', name: 'Solana',   price: 165,   changePercent24h:  3.2, currency: 'USD', type: 'crypto'),
  ];

  static List<MarketAsset> _forexFallback() => const [
    MarketAsset(symbol: 'USD', name: 'Đô la Mỹ', price: 25450, changePercent24h: 0.1, currency: 'VND', type: 'forex'),
  ];
}