import 'package:flutter/material.dart';
import '../models/app_theme.dart';

class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  final List<Map<String, String>> _faqs = [
    {
      "q": "Làm thế nào để thêm giao dịch?",
      "a": "Nhấn vào tab Giao dịch ở thanh điều hướng và nhập thông tin chi tiêu hoặc thu nhập."
    },
    {
      "q": "Làm sao tạo ngân sách?",
      "a": "Vào mục Ngân sách và nhấn nút thêm để tạo ngân sách mới theo danh mục."
    },
    {
      "q": "Làm thế nào để đặt mục tiêu tiết kiệm?",
      "a": "Trong trang Tiết kiệm, nhấn thêm mục tiêu, điền tên và số tiền cần đạt được."
    },
    {
      "q": "Dữ liệu của tôi có an toàn không?",
      "a": "Tất cả dữ liệu được lưu trữ an toàn trên hệ thống Firebase với mã hóa đầu cuối."
    },
    {
      "q": "Làm sao xuất dữ liệu?",
      "a": "Vào phần Thống kê và nhấn nút xuất báo cáo để tải về file PDF hoặc Excel."
    },
    {
      "q": "MoneyAI là gì?",
      "a": "MoneyAI là tính năng phân tích thông minh giúp bạn hiểu thói quen chi tiêu và đưa ra gợi ý tiết kiệm."
    },
  ];

  @override
  Widget build(BuildContext context) {
    final filtered = _query.isEmpty
        ? _faqs
        : _faqs
        .where((f) =>
        f['q']!.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return Scaffold(
      backgroundColor: AppTheme.lightBg,
      appBar: AppBar(
        title: const Text(
          "Trợ giúp",
          style: TextStyle(
            color: Color(0xFF111827), // FIX màu
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF111827)),
      ),
      body: Column(
        children: [
          /// SEARCH
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _query = v),
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 14,
                color: Color(0xFF111827), // FIX
              ),
              decoration: InputDecoration(
                hintText: "Tìm câu hỏi...",
                hintStyle: const TextStyle(
                  color: Color(0xFF9CA3AF),
                ),
                prefixIcon:
                const Icon(Icons.search_rounded, size: 20, color: Color(0xFF6B7280)),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                )
                    : null,
                filled: true,
                fillColor: Colors.white, // FIX
                border: OutlineInputBorder(
                  borderRadius:
                  BorderRadius.circular(AppTheme.radiusMd),
                  borderSide:
                  const BorderSide(color: Color(0xFFE5E7EB)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius:
                  BorderRadius.circular(AppTheme.radiusMd),
                  borderSide:
                  const BorderSide(color: Color(0xFFE5E7EB)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius:
                  BorderRadius.circular(AppTheme.radiusMd),
                  borderSide: const BorderSide(
                      color: AppTheme.primary, width: 2),
                ),
              ),
            ),
          ),

          /// CONTENT
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                /// TITLE
                const Text(
                  "Câu hỏi thường gặp",
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827), // FIX
                  ),
                ),

                const SizedBox(height: 8),

                /// FAQ BOX
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white, // FIX
                    borderRadius:
                    BorderRadius.circular(AppTheme.radiusLg),
                    boxShadow: AppTheme.cardShadow,
                  ),
                  child: Column(
                    children: filtered.asMap().entries.map((entry) {
                      final i = entry.key;
                      final f = entry.value;

                      return Column(
                        children: [
                          Theme(
                            data: Theme.of(context).copyWith(
                                dividerColor: Colors.transparent),
                            child: ExpansionTile(
                              tilePadding:
                              const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 4),
                              childrenPadding:
                              const EdgeInsets.fromLTRB(
                                  18, 0, 18, 16),

                              /// ICON
                              leading: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: AppTheme.primary
                                      .withValues(alpha: 0.08),
                                  borderRadius:
                                  BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.help_outline_rounded,
                                  color: AppTheme.primary,
                                  size: 16,
                                ),
                              ),

                              /// QUESTION
                              title: Text(
                                f['q']!,
                                style: const TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  color: Color(0xFF111827), // FIX
                                ),
                              ),

                              /// ANSWER
                              children: [
                                Text(
                                  f['a']!,
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 13,
                                    height: 1.5,
                                    color: Color(0xFF374151), // FIX
                                  ),
                                ),
                              ],
                            ),
                          ),

                          if (i < filtered.length - 1)
                            const Divider(
                              height: 1,
                              indent: 18,
                              endIndent: 18,
                              color: Color(0xFFE5E7EB),
                            ),
                        ],
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 24),

                /// SUPPORT BOX
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white, // FIX
                    borderRadius:
                    BorderRadius.circular(AppTheme.radiusLg),
                    boxShadow: AppTheme.cardShadow,
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppTheme.primary
                              .withValues(alpha: 0.08),
                          borderRadius:
                          BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.support_agent_rounded,
                          size: 28,
                          color: AppTheme.primary,
                        ),
                      ),
                      const SizedBox(height: 12),

                      const Text(
                        "Không tìm thấy câu trả lời?",
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: Color(0xFF111827), // FIX
                        ),
                      ),

                      const SizedBox(height: 6),

                      const Text(
                        "Liên hệ đội hỗ trợ của chúng tôi",
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 13,
                          color: Color(0xFF6B7280), // FIX
                        ),
                      ),

                      const SizedBox(height: 16),

                      AppTheme.gradientButton(
                        label: "Liên hệ hỗ trợ",
                        icon: Icons.email_outlined,
                        onTap: () {},
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
      ),
    );
  }
}