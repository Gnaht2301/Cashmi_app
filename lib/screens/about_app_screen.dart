// ============================================================
// ABOUT APP SCREEN
// ============================================================
import 'package:flutter/material.dart';
import '../models/app_theme.dart';

class AboutAppScreen extends StatelessWidget {
  const AboutAppScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightBg,
      appBar: AppBar(
        title: const Text("Giới thiệu"),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: const Color(0xFF1F2937),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Logo card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                boxShadow: AppTheme.elevatedShadow,
              ),
              child: Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Icon(Icons.account_balance_wallet_rounded, size: 42, color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  const Text("Cashmi",
                      style: TextStyle(fontFamily: 'Montserrat', fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 6),
                  Text("Ứng dụng quản lý chi tiêu cá nhân",
                      style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.7), fontSize: 13)),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                    ),
                    child: const Text("Phiên bản 1.0.0",
                        style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12)),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Description
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.lightSurface,
                borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                boxShadow: AppTheme.cardShadow,
              ),
              child: const Text(
                "Cashmi giúp bạn quản lý chi tiêu, theo dõi ngân sách và đạt được mục tiêu tài chính dễ dàng hơn. Ứng dụng cung cấp báo cáo chi tiết và công cụ phân tích giúp bạn kiểm soát tài chính cá nhân hiệu quả.",
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Montserrat', color: Color(0xFF6B7280), fontSize: 14, height: 1.6),
              ),
            ),

            const SizedBox(height: 24),
            AppTheme.sectionLabel("Tính năng chính"),
            const SizedBox(height: 8),

            ...[
              [Icons.account_balance_wallet_rounded, "Quản lý ngân sách", "Theo dõi thu chi mọi lúc"],
              [Icons.receipt_long_rounded, "Lịch sử giao dịch", "Chi tiết từng khoản chi tiêu"],
              [Icons.savings_rounded, "Mục tiêu tiết kiệm", "Đặt mục tiêu và theo dõi tiến độ"],
              [Icons.bar_chart_rounded, "Báo cáo thống kê", "Biểu đồ trực quan, rõ ràng"],
              [Icons.auto_awesome_rounded, "MoneyAI", "Phân tích tài chính thông minh"],
            ].map((item) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppTheme.lightSurface,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                boxShadow: AppTheme.cardShadow,
              ),
              child: Row(
                children: [
                  Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(item[0] as IconData, color: AppTheme.primary, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item[1] as String, style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 14)),
                      Text(item[2] as String, style: const TextStyle(fontFamily: 'Montserrat', color: AppTheme.lightMuted, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            )),

            const SizedBox(height: 24),

            AppTheme.gradientButton(label: "Liên hệ hỗ trợ", icon: Icons.email_outlined, onTap: () {}),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.star_rounded, color: AppTheme.primary),
              label: const Text("Đánh giá ứng dụng", style: TextStyle(fontFamily: 'Montserrat', color: AppTheme.primary, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
                side: const BorderSide(color: AppTheme.primary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}