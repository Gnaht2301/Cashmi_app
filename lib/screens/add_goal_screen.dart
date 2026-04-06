import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/firestore_service.dart';
import '../models/app_theme.dart';

class AddGoalScreen extends StatefulWidget {
  const AddGoalScreen({super.key});
  @override State<AddGoalScreen> createState() => _AddGoalScreenState();
}

class _AddGoalScreenState extends State<AddGoalScreen> {
  final _formKey     = GlobalKey<FormState>();
  final _nameCtrl    = TextEditingController();
  final _amountCtrl  = TextEditingController();
  DateTime? _deadline;
  bool _isSaving = false;

  // Suggested goals
  final _suggestions = ["Mua xe", "Du lịch", "Mua nhà", "Quỹ khẩn cấp", "Học phí", "Mua laptop"];

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AppTheme.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _deadline = picked);
  }

  Future<void> _saveGoal() async {
    if (!_formKey.currentState!.validate()) return;
    if (_deadline == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Vui lòng chọn ngày hoàn thành", style: TextStyle(fontFamily: 'Montserrat')),
          backgroundColor: AppTheme.expense,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
        ),
      );
      return;
    }
    setState(() => _isSaving = true);
    await FirestoreService().addGoal(
      name: _nameCtrl.text.trim(),
      target: double.parse(_amountCtrl.text.trim()),
      deadline: _deadline!,
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightBg,
      appBar: AppBar(
        title: const Text("Thêm mục tiêu"),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: const Color(0xFF1F2937),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Suggestions
              AppTheme.sectionLabel("Gợi ý nhanh"),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _suggestions.map((s) => GestureDetector(
                  onTap: () => setState(() => _nameCtrl.text = s),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: _nameCtrl.text == s ? AppTheme.primary : AppTheme.lightSurface,
                      borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                      border: Border.all(color: _nameCtrl.text == s ? AppTheme.primary : AppTheme.lightBorder),
                    ),
                    child: Text(s,
                        style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w500,
                            color: _nameCtrl.text == s ? Colors.white : const Color(0xFF374151))),
                  ),
                )).toList(),
              ),

              const SizedBox(height: 24),
              AppTheme.sectionLabel("Chi tiết mục tiêu"),
              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.lightSurface,
                  borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: Column(
                  children: [
                    // Name
                    TextFormField(
                      controller: _nameCtrl,
                      style: const TextStyle(fontFamily: 'Montserrat', fontSize: 14),
                      validator: (v) => (v == null || v.isEmpty) ? "Vui lòng nhập tên mục tiêu" : null,
                      decoration: InputDecoration(
                        labelText: "Tên mục tiêu",
                        prefixIcon: const Icon(Icons.flag_rounded, size: 20),
                        filled: true, fillColor: AppTheme.lightBg,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.lightBorder)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.lightBorder)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.primary, width: 2)),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Amount
                    TextFormField(
                      controller: _amountCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.primary),
                      validator: (v) {
                        if (v == null || v.isEmpty) return "Vui lòng nhập số tiền";
                        if (double.tryParse(v) == null) return "Số tiền không hợp lệ";
                        return null;
                      },
                      decoration: InputDecoration(
                        labelText: "Số tiền mục tiêu",
                        prefixText: "₫  ",
                        prefixStyle: const TextStyle(fontFamily: 'Montserrat', color: AppTheme.primary, fontSize: 16, fontWeight: FontWeight.w700),
                        prefixIcon: const Icon(Icons.savings_rounded, size: 20),
                        filled: true, fillColor: AppTheme.primary.withValues(alpha: 0.04),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: AppTheme.primary.withValues(alpha: 0.2))),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: AppTheme.primary.withValues(alpha: 0.2))),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.primary, width: 2)),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Deadline
                    GestureDetector(
                      onTap: _pickDate,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                        decoration: BoxDecoration(
                          color: _deadline != null ? AppTheme.primary.withValues(alpha: 0.04) : AppTheme.lightBg,
                          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                          border: Border.all(color: _deadline != null ? AppTheme.primary.withValues(alpha: 0.3) : AppTheme.lightBorder),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.calendar_today_rounded, size: 20,
                                color: _deadline != null ? AppTheme.primary : AppTheme.lightMuted),
                            const SizedBox(width: 12),
                            Text(
                              _deadline == null ? "Chọn ngày hoàn thành" : DateFormat('dd/MM/yyyy').format(_deadline!),
                              style: TextStyle(
                                fontFamily: 'Montserrat', fontSize: 14,
                                color: _deadline != null ? AppTheme.primary : AppTheme.lightMuted,
                                fontWeight: _deadline != null ? FontWeight.w600 : FontWeight.normal,
                              ),
                            ),
                            const Spacer(),
                            Icon(Icons.chevron_right_rounded, color: AppTheme.lightMuted, size: 20),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 30),

              _isSaving
                  ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
                  : AppTheme.gradientButton(label: "Tạo mục tiêu", icon: Icons.check_rounded, onTap: _saveGoal),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}