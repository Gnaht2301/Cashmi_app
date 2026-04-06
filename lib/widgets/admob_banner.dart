import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// AdMob Banner Widget — Test IDs (đổi sang prod ID khi release)
///
/// Test IDs:
///   Android: ca-app-pub-3940256099942544/6300978111
///   iOS:     ca-app-pub-3940256099942544/2934735716
///
/// Prod IDs: điền vào _prodAndroidId / _prodIosId bên dưới
class AdmobBanner extends StatefulWidget {
  final bool testMode;
  const AdmobBanner({super.key, this.testMode = true});
  @override
  State<AdmobBanner> createState() => _AdmobBannerState();
}

class _AdmobBannerState extends State<AdmobBanner> {
  BannerAd? _ad;
  bool _loaded = false;

  // ── Ad Unit IDs ──────────────────────────────────────────
  static const _testAndroid = 'ca-app-pub-3940256099942544/6300978111';
  static const _testIos     = 'ca-app-pub-3940256099942544/2934735716';
  static const _prodAndroid = 'ca-app-pub-3940256099942544/6300978111'; // ← thay ID thật
  static const _prodIos     = 'ca-app-pub-3940256099942544/2934735716'; // ← thay ID thật

  String get _adUnitId {
    if (widget.testMode) {
      return Theme.of(context).platform == TargetPlatform.iOS
          ? _testIos : _testAndroid;
    }
    return Theme.of(context).platform == TargetPlatform.iOS
        ? _prodIos : _prodAndroid;
  }

  @override
  void initState() {
    super.initState();
    _loadAd();
  }

  Future<void> _loadAd() async {
    // Initialize MobileAds if not already done
    await MobileAds.instance.initialize();

    final ad = BannerAd(
      adUnitId: _adUnitId,
      size:     AdSize.banner,
      request:  const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('AdMob failed: ${error.message}');
          ad.dispose();
          if (mounted) setState(() => _loaded = false);
        },
      ),
    );
    await ad.load();
    if (mounted) setState(() => _ad = ad);
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Show placeholder while loading to avoid layout jump
    if (!_loaded || _ad == null) {
      return const SizedBox(height: 50);
    }
    return SizedBox(
      width:  _ad!.size.width.toDouble(),
      height: _ad!.size.height.toDouble(),
      child:  AdWidget(ad: _ad!),
    );
  }
}