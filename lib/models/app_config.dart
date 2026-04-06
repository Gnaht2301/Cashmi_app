import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// AppConfig — đọc từ Firestore admin_config/app_settings
/// Admin thay đổi → tất cả app nhận ngay qua stream
///
/// Dùng: context.watch<AppConfig>().freeWalletLimit
class AppConfig extends ChangeNotifier {
  // ── Default values (dùng khi chưa load được từ Firestore) ──
  int    freeWalletLimit  = 2;
  int    goldMonthlyPrice = 49000;
  int    goldYearlyPrice  = 299000;
  int    trialDays        = 7;
  bool   admobTestMode    = true;
  bool   maintenanceMode  = false;
  String maintenanceMsg   = 'Ứng dụng đang bảo trì. Vui lòng thử lại sau.';
  String appVersionMin    = '1.0.0';

  bool _loaded = false;
  bool get loaded => _loaded;

  AppConfig() { _listen(); }

  // ── Lắng nghe thay đổi realtime ──────────────────────────
  void _listen() {
    FirebaseFirestore.instance
        .collection('admin_config')
        .doc('app_settings')
        .snapshots()
        .listen((doc) {
      if (!doc.exists) return;
      final d = doc.data() ?? {};
      freeWalletLimit  = (d['free_wallet_limit']  as num?)?.toInt() ?? freeWalletLimit;
      goldMonthlyPrice = (d['gold_monthly_price'] as num?)?.toInt() ?? goldMonthlyPrice;
      goldYearlyPrice  = (d['gold_yearly_price']  as num?)?.toInt() ?? goldYearlyPrice;
      trialDays        = (d['trial_days']          as num?)?.toInt() ?? trialDays;
      admobTestMode    = d['admob_test_mode']    as bool? ?? admobTestMode;
      maintenanceMode  = d['maintenance_mode']   as bool? ?? maintenanceMode;
      maintenanceMsg   = d['maintenance_msg']    as String? ?? maintenanceMsg;
      appVersionMin    = d['app_version_min']    as String? ?? appVersionMin;
      _loaded = true;
      notifyListeners();
    });
  }

  /// Formatted price strings
  String get monthlyLabel => '${_fmt(goldMonthlyPrice)} ₫ / tháng';
  String get yearlyLabel  => '${_fmt(goldYearlyPrice)} ₫ / năm';

  static String _fmt(int v) {
    final s = v.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}