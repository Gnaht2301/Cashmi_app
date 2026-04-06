import 'package:flutter/material.dart';

/// Hệ thống đa ngôn ngữ VI / EN
/// Dùng: AppLocalizations.of(context).homeTitle
class AppLocalizations {
  final Locale locale;
  AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  bool get isVi => locale.languageCode == 'vi';

  // ── General ──────────────────────────────────────────────
  String get appName          => 'Cashmi';
  String get ok               => isVi ? 'OK' : 'OK';
  String get cancel           => isVi ? 'Huỷ' : 'Cancel';
  String get save             => isVi ? 'Lưu' : 'Save';
  String get add              => isVi ? 'Thêm': 'Add';
  String get delete           => isVi ? 'Xoá' : 'Delete';
  String get edit             => isVi ? 'Chỉnh sửa' : 'Edit';
  String get close            => isVi ? 'Đóng' : 'Close';
  String get confirm          => isVi ? 'Xác nhận' : 'Confirm';
  String get loading          => isVi ? 'Đang tải...' : 'Loading...';
  String get noData           => isVi ? 'Chưa có dữ liệu' : 'No data yet';
  String get error            => isVi ? 'Lỗi' : 'Error';

  // ── Auth ─────────────────────────────────────────────────
  String get welcome          => isVi ? 'Xin chào!' : 'Welcome!';
  String get login            => isVi ? 'Đăng nhập' : 'Sign In';
  String get register         => isVi ? 'Đăng ký' : 'Sign Up';
  String get logout           => isVi ? 'Đăng xuất' : 'Sign Out';
  String get email            => isVi ? 'Email' : 'Email';
  String get password         => isVi ? 'Mật khẩu' : 'Password';
  String get fullName         => isVi ? 'Họ và tên' : 'Full Name';
  String get continueGoogle   => isVi ? 'Tiếp tục với Google' : 'Continue with Google';
  String get alreadyHaveAcc   => isVi ? 'Đã có tài khoản? ' : 'Already have an account? ';
  String get noAccount        => isVi ? 'Chưa có tài khoản? ' : "Don't have an account? ";
  String get signInNow        => isVi ? 'Đăng nhập' : 'Sign in';
  String get signUpNow        => isVi ? 'Đăng ký ngay' : 'Sign up';
  String get loginFailed      => isVi ? 'Email hoặc mật khẩu không đúng' : 'Invalid email or password';
  String get registerFailed   => isVi ? 'Không thể tạo tài khoản' : 'Could not create account';
  String get googleFailed     => isVi ? 'Đăng nhập Google thất bại' : 'Google sign-in failed';
  String get createAccount    => isVi ? 'Tạo tài khoản' : 'Create Account';
  String get manageSmarter    => isVi ? 'Đăng ký để quản lý tài chính thông minh' : 'Sign up to manage finances smarter';
  String get signInToContinue => isVi ? 'Đăng nhập để tiếp tục' : 'Sign in to continue';

  // ── Nav ──────────────────────────────────────────────────
  String get navHome          => isVi ? 'Trang chủ' : 'Home';
  String get navStats         => isVi ? 'Thống kê' : 'Stats';
  String get navSavings       => isVi ? 'Tiết kiệm' : 'Savings';
  String get navTransact      => isVi ? 'Giao dịch' : 'Transact';
  String get navProfile       => isVi ? 'Hồ sơ' : 'Profile';

  // ── Home ─────────────────────────────────────────────────
  String get totalBalance     => isVi ? 'Tổng số dư' : 'Total Balance';
  String get totalIncome      => isVi ? 'Tổng thu' : 'Income';
  String get totalExpense     => isVi ? 'Tổng chi' : 'Expenses';
  String get todayExpense     => isVi ? 'Chi tiêu hôm nay' : "Today's Spending";
  String get thisWeek         => isVi ? 'Tuần này' : 'This Week';
  String get addIncome        => isVi ? 'Thu nhập' : 'Income';
  String get addExpense       => isVi ? 'Chi tiêu' : 'Expense';
  String get recentTx         => isVi ? 'Giao dịch gần đây' : 'Recent Transactions';
  String get seeAll           => isVi ? 'Xem tất cả' : 'See all';
  String get budgetOverview   => isVi ? 'Ngân sách tháng' : 'Monthly Budget';
  String get helloUser        => isVi ? 'Xin chào' : 'Hello';
  String get goodMorning      => isVi ? 'Chào buổi sáng' : 'Good morning';
  String get goodAfternoon    => isVi ? 'Chào buổi chiều' : 'Good afternoon';
  String get goodEvening      => isVi ? 'Chào buổi tối' : 'Good evening';

  // ── Transactions ─────────────────────────────────────────
  String get income           => isVi ? 'Thu nhập' : 'Income';
  String get expense          => isVi ? 'Chi tiêu' : 'Expense';
  String get amount           => isVi ? 'Số tiền' : 'Amount';
  String get category         => isVi ? 'Danh mục' : 'Category';
  String get note             => isVi ? 'Ghi chú' : 'Note';
  String get wallet           => isVi ? 'Ví' : 'Wallet';
  String get addTransaction   => isVi ? 'Thêm giao dịch' : 'Add Transaction';
  String get editTransaction  => isVi ? 'Sửa giao dịch' : 'Edit Transaction';
  String get deleteTransaction=> isVi ? 'Xoá giao dịch' : 'Delete Transaction';
  String get confirmDelete    => isVi ? 'Bạn có chắc muốn xoá?' : 'Are you sure you want to delete?';
  String get noTransactions   => isVi ? 'Chưa có giao dịch nào' : 'No transactions yet';
  String get startAdding      => isVi ? 'Bắt đầu thêm thu chi để theo dõi tài chính' : 'Start adding transactions to track finances';

  // ── Savings ──────────────────────────────────────────────
  String get savingsTitle     => isVi ? 'Tiết kiệm' : 'Savings';
  String get savingsSubtitle  => isVi ? 'Theo dõi mục tiêu tài chính' : 'Track your financial goals';
  String get addGoal          => isVi ? 'Thêm mục tiêu' : 'Add Goal';
  String get goalName         => isVi ? 'Tên mục tiêu' : 'Goal Name';
  String get targetAmount     => isVi ? 'Số tiền mục tiêu' : 'Target Amount';
  String get currentAmount    => isVi ? 'Đã tiết kiệm' : 'Amount Saved';
  String get deadline         => isVi ? 'Hạn chót' : 'Deadline';
  String get progress         => isVi ? 'Tiến độ' : 'Progress';
  String get completed        => isVi ? 'Hoàn thành' : 'Completed';
  String get daysLeft         => isVi ? 'ngày còn lại' : 'days left';
  String get streakTitle      => isVi ? 'Chuỗi tiết kiệm' : 'Savings Streak';
  String get streakDays       => isVi ? 'ngày liên tiếp' : 'days in a row';
  String get streakMotivate   => isVi ? 'Bạn đang duy trì rất tốt! 🔥' : 'You\'re on a roll! 🔥';
  String get streakStart      => isVi ? 'Bắt đầu chuỗi hôm nay!' : 'Start your streak today!';
  String get contributeGoal   => isVi ? 'Đóng góp vào mục tiêu' : 'Contribute to goal';
  String get deleteGoal       => isVi ? 'Xoá mục tiêu' : 'Delete Goal';

  // ── Budget ───────────────────────────────────────────────
  String get budgetTitle      => isVi ? 'Ngân sách' : 'Budget';
  String get monthlyIncome    => isVi ? 'Thu nhập tháng' : 'Monthly Income';
  String get budgetUsed       => isVi ? 'Đã dùng' : 'Used';
  String get budgetRemain     => isVi ? 'Còn lại' : 'Remaining';
  String get overBudget       => isVi ? 'Vượt ngân sách' : 'Over Budget';

  // ── Wallets ──────────────────────────────────────────────
  String get allWallets       => isVi ? 'Tất cả ví' : 'allWallets';
  String get walletsTitle     => isVi ? 'Ví của tôi' : 'My Wallets';
  String get addWallet        => isVi ? 'Thêm ví' : 'Add Wallet';
  String get walletName       => isVi ? 'Tên ví' : 'Wallet Name';
  String get balance          => isVi ? 'Số dư' : 'Balance';
  String get cash             => isVi ? 'Tiền mặt' : 'Cash';
  String get bank             => isVi ? 'Ngân hàng' : 'Bank';
  String get card             => isVi ? 'Thẻ' : 'Card';

  // ── Profile ──────────────────────────────────────────────
  String get profileTitle     => isVi ? 'Hồ sơ' : 'Profile';
  String get accountInfo      => isVi ? 'Thông tin tài khoản' : 'Account Info';
  String get settings         => isVi ? 'Cài đặt' : 'Settings';
  String get helpSupport      => isVi ? 'Hỗ trợ' : 'Help & Support';
  String get aboutApp         => isVi ? 'Về ứng dụng' : 'About App';
  String get language         => isVi ? 'Ngôn ngữ' : 'Language';
  String get theme            => isVi ? 'Giao diện' : 'Theme';
  String get notifications    => isVi ? 'Thông báo' : 'Notifications';
  String get goldMember       => isVi ? 'Gold Member ✨' : 'Gold Member ✨';
  String get upgradeGold      => isVi ? 'Nâng cấp Gold' : 'Upgrade to Gold';

  // ── Gold ─────────────────────────────────────────────────
  String get goldTitle        => isVi ? 'Cashmi Gold' : 'Cashmi Gold';
  String get goldSubtitle     => isVi ? 'Mở khoá toàn bộ tính năng cao cấp' : 'Unlock all premium features';
  String get goldFeatureAI    => isVi ? 'MoneyAI không giới hạn' : 'Unlimited MoneyAI';
  String get goldFeatureAIDesc=> isVi ? 'Phân tích tài chính bằng AI mỗi ngày' : 'Daily AI financial analysis';
  String get goldFeatureExport=> isVi ? 'Xuất báo cáo PDF / Excel' : 'Export PDF / Excel reports';
  String get goldFeatureExportDesc => isVi ? 'Lưu và chia sẻ báo cáo tài chính' : 'Save and share financial reports';
  String get goldFeatureWidget=> isVi ? 'Widget màn hình chính' : 'Home Screen Widget';
  String get goldFeatureWidgetDesc => isVi ? 'Xem chi tiêu ngay ngoài màn hình' : 'See spending without opening app';
  String get goldFeatureTheme => isVi ? 'Giao diện cao cấp' : 'Premium Themes';
  String get goldFeatureThemeDesc => isVi ? 'Tuỳ chỉnh màu sắc độc quyền' : 'Exclusive color customization';
  String get goldFeatureNoAds => isVi ? 'Không quảng cáo' : 'Ad-Free Experience';
  String get goldFeatureNoAdsDesc => isVi ? 'Trải nghiệm hoàn toàn không gián đoạn' : 'Completely uninterrupted experience';
  String get goldFeatureBudget=> isVi ? 'Lập kế hoạch ngân sách' : 'Smart Budget Planning';
  String get goldFeatureBudgetDesc => isVi ? 'Phân tích và tối ưu ngân sách' : 'Analyze and optimize your budget';
  String get goldContact      => isVi ? 'Liên hệ admin để nâng cấp' : 'Contact admin to upgrade';
  String get goldLocked       => isVi ? 'Tính năng Gold' : 'Gold Feature';
  String get goldLockedDesc   => isVi ? 'Nâng cấp Gold để sử dụng tính năng này' : 'Upgrade to Gold to unlock this feature';

  // ── Stats ────────────────────────────────────────────────
  String get statsTitle       => isVi ? 'Thống kê' : 'Statistics';
  String get byCategory       => isVi ? 'Theo danh mục' : 'By Category';
  String get byTime           => isVi ? 'Theo thời gian' : 'By Time';
  String get weekly           => isVi ? 'Tuần' : 'Week';
  String get monthly          => isVi ? 'Tháng' : 'Month';
  String get yearly           => isVi ? 'Năm' : 'Year';

  // ── Widget (home screen) ─────────────────────────────────
  String get widgetTitle      => isVi ? 'Cashmi Widget' : 'Cashmi Widget';
  String get widgetBalance    => isVi ? 'Số dư' : 'Balance';
  String get widgetToday      => isVi ? 'Hôm nay' : 'Today';
  String get widgetSetup      => isVi ? 'Thiết lập Widget' : 'Setup Widget';
  String get widgetSetupDesc  => isVi ? 'Thêm widget Cashmi vào màn hình chính để xem nhanh tài chính' : 'Add Cashmi widget to home screen for quick finance overview';
  String get widgetPin        => isVi ? 'Ghim ra màn hình' : 'Pin to Home Screen';

  // ── Misc ─────────────────────────────────────────────────
  String get vietnamese       => isVi ? 'Tiếng Việt' : 'Vietnamese';
  String get english          => isVi ? 'Tiếng Anh' : 'English';
  String get darkMode         => isVi ? 'Chế độ tối' : 'Dark Mode';
  String get lightMode        => isVi ? 'Chế độ sáng' : 'Light Mode';
  String get version          => isVi ? 'Phiên bản' : 'Version';
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => ['vi', 'en'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async => AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}