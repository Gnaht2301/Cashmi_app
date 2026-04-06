import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AddTransactionScreen extends StatefulWidget {
  final List<String> categories;
  const AddTransactionScreen({Key? key, required this.categories}) : super(key: key);

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  final _formKey          = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController   = TextEditingController();

  String? get _userEmail => FirebaseAuth.instance.currentUser?.email;

  String  _type              = 'expense';
  String? _selectedCategory;
  String? _selectedWalletId;
  String  _selectedWalletName = '';
  String  _selectedWalletType = 'cash';
  bool    _saving             = false;

  // ── Danh mục chi tiêu ──────────────────────────────────
  static const Map<String, IconData> _expenseCats = {
    'Ăn uống':   Icons.restaurant_rounded,
    'Di chuyển':  Icons.directions_car_rounded,
    'Mua sắm':   Icons.shopping_bag_rounded,
    'Giải trí':  Icons.sports_esports_rounded,
    'Hóa đơn':   Icons.receipt_long_rounded,
    'Sức khỏe':  Icons.favorite_rounded,
    'Giáo dục':  Icons.school_rounded,
    'Khác':      Icons.more_horiz_rounded,
  };

  // ── Danh mục thu nhập ──────────────────────────────────
  static const Map<String, IconData> _incomeCats = {
    'Lương':       Icons.work_rounded,
    'Thưởng':      Icons.card_giftcard_rounded,
    'Đầu tư':      Icons.trending_up_rounded,
    'Bán hàng':    Icons.storefront_rounded,
    'Tiết kiệm':   Icons.savings_rounded,
    'Quà tặng':    Icons.redeem_rounded,
    'Freelance':   Icons.laptop_rounded,
    'Khác':        Icons.more_horiz_rounded,
  };

  // ── Loại ví ────────────────────────────────────────────
  static const _walletTypes = [
    _WalletType('cash', 'Tiền mặt',    Icons.money_rounded,           Color(0xFF10B981)),
    _WalletType('bank', 'Ngân hàng',   Icons.account_balance_rounded, Color(0xFF6366F1)),
    _WalletType('card', 'Thẻ tín dụng',Icons.credit_card_rounded,     Color(0xFF06B6D4)),
  ];

  @override
  void initState() {
    super.initState();
    _selectedCategory = _expenseCats.keys.first;
    _loadDefaultWallet();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  // Load ví mặc định (loại cash)
  Future<void> _loadDefaultWallet() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return;
    final snap = await FirebaseFirestore.instance
        .collection('users').doc(_userEmail!).collection('wallets')
        .where('type', isEqualTo: 'cash').limit(1).get();
    if (snap.docs.isNotEmpty && mounted) {
      setState(() {
        _selectedWalletId   = snap.docs.first.id;
        _selectedWalletName = snap.docs.first['name'] ?? 'Tiền mặt';
        _selectedWalletType = 'cash';
      });
    }
  }

  void _onTypeChange(String type) {
    setState(() {
      _type = type;
      // Reset về category đầu tiên của loại tương ứng
      _selectedCategory = type == 'expense'
          ? _expenseCats.keys.first
          : _incomeCats.keys.first;
    });
  }

  // ── Chọn ví theo loại ──────────────────────────────────
  Future<void> _pickWallet() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return;
    final snap = await FirebaseFirestore.instance
        .collection('users').doc(_userEmail!).collection('wallets').get();
    final wallets = snap.docs;
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _WalletPickerSheet(
        wallets: wallets,
        selectedId: _selectedWalletId,
        onSelect: (id, name, type) {
          setState(() {
            _selectedWalletId   = id;
            _selectedWalletName = name;
            _selectedWalletType = type;
          });
          Navigator.pop(context);
        },
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedWalletId == null) {
      _showSnack('Vui lòng chọn ví', isError: true);
      return;
    }
    setState(() => _saving = true);

    try {
      final uid    = FirebaseAuth.instance.currentUser!.uid;
      final amount = double.parse(_amountController.text.replaceAll(',', ''));
      final db     = FirebaseFirestore.instance;
      final walletRef = db.collection('users').doc(_userEmail!).collection('wallets').doc(_selectedWalletId);
      final transRef  = db.collection('users').doc(_userEmail!).collection('transactions').doc();

      await db.runTransaction((txn) async {
        final wSnap = await txn.get(walletRef);
        final bal   = (wSnap['balance'] as num).toDouble();
        final newBal = _type == 'income' ? bal + amount : bal - amount;
        txn.update(walletRef, {'balance': newBal});
        txn.set(transRef, {
          'amount':     amount,
          'type':       _type,
          'category':   _selectedCategory,
          'note':       _noteController.text.trim(),
          'walletId':   _selectedWalletId,
          'walletType': _selectedWalletType,
          'walletName': _selectedWalletName,
          'date':       Timestamp.now(),
        });
      });

      HapticFeedback.mediumImpact();
      if (mounted) {
        _showSnack(_type == 'income' ? 'Đã lưu thu nhập ✓' : 'Đã lưu chi tiêu ✓');
        await Future.delayed(const Duration(milliseconds: 400));
        // Clear form để nhập tiếp thay vì pop
        _amountController.clear();
        _noteController.clear();
        setState(() => _saving = false);
      }
    } catch (e) {
      setState(() => _saving = false);
      _showSnack('Lỗi: $e', isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600)),
      backgroundColor: isError ? AppTheme.expense : AppTheme.income,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
      duration: const Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark    = Theme.of(context).brightness == Brightness.dark;
    final isIncome  = _type == 'income';
    final accentColor = isIncome ? AppTheme.income : AppTheme.expense;
    final cats      = isIncome ? _incomeCats : _expenseCats;

    final bgColor      = isDark ? AppTheme.darkBg      : AppTheme.lightBg;
    final cardColor    = isDark ? AppTheme.darkCard     : AppTheme.lightSurface;
    final borderColor  = isDark ? AppTheme.darkBorder   : AppTheme.lightBorder;
    final labelColor   = isDark ? Colors.white60        : const Color(0xFF6B7280);
    final textColor    = isDark ? Colors.white          : const Color(0xFF1F2937);

    return Scaffold(
      backgroundColor: bgColor,
      body: Column(
        children: [
          // ── Header gradient ─────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(20, 56, 20, 20),
            decoration: BoxDecoration(
              gradient: isIncome ? AppTheme.incomeGradient : AppTheme.expenseGradient,
              borderRadius: const BorderRadius.only(
                bottomLeft:  Radius.circular(32),
                bottomRight: Radius.circular(32),
              ),
            ),
            child: Column(
              children: [
                // Title (no back button - accessed from bottom nav)
                const Center(
                  child: Text('Thêm giao dịch',
                      style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 20),

                // Type toggle
                Container(
                  height: 46,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      _typeBtn('Chi tiêu', 'expense', accentColor),
                      _typeBtn('Thu nhập', 'income',  accentColor),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),

          // ── Form ────────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    // Amount
                    _label('Số tiền', labelColor),
                    TextFormField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: false),
                      style: TextStyle(fontFamily: 'Montserrat', fontSize: 28, fontWeight: FontWeight.w800, color: accentColor),
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Nhập số tiền';
                        if (double.tryParse(v.replaceAll(',', '')) == null) return 'Số không hợp lệ';
                        return null;
                      },
                      decoration: InputDecoration(
                        hintText: '0',
                        hintStyle: TextStyle(color: accentColor.withValues(alpha: 0.3), fontSize: 28, fontWeight: FontWeight.w800, fontFamily: 'Montserrat'),
                        prefixText: '₫  ',
                        prefixStyle: TextStyle(fontFamily: 'Montserrat', color: accentColor.withValues(alpha: 0.7), fontSize: 20, fontWeight: FontWeight.w700),
                        filled: true,
                        fillColor: accentColor.withValues(alpha: 0.07),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: accentColor.withValues(alpha: 0.2))),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: accentColor.withValues(alpha: 0.2))),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: accentColor, width: 2)),
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Category
                    _label(isIncome ? 'Nguồn thu nhập' : 'Danh mục chi tiêu', labelColor),
                    Wrap(
                      spacing: 8, runSpacing: 8,
                      children: cats.entries.map((e) {
                        final sel = _selectedCategory == e.key;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedCategory = e.key),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: sel ? accentColor : cardColor,
                              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                              border: Border.all(color: sel ? accentColor : borderColor),
                              boxShadow: sel ? [BoxShadow(color: accentColor.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))] : null,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(e.value, size: 15, color: sel ? Colors.white : accentColor),
                                const SizedBox(width: 6),
                                Text(e.key, style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w600, color: sel ? Colors.white : textColor)),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 22),

                    // Wallet picker
                    _label(isIncome ? 'Nhận vào' : 'Thanh toán từ', labelColor),
                    GestureDetector(
                      onTap: _pickWallet,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38, height: 38,
                              decoration: BoxDecoration(
                                color: _walletColor(_selectedWalletType).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(_walletIcon(_selectedWalletType), color: _walletColor(_selectedWalletType), size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _selectedWalletId == null ? 'Chọn ví' : _selectedWalletName,
                                    style: TextStyle(fontFamily: 'Montserrat', fontSize: 14, fontWeight: FontWeight.w600, color: textColor),
                                  ),
                                  Text(
                                    _walletLabel(_selectedWalletType),
                                    style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: labelColor),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.keyboard_arrow_down_rounded, color: labelColor, size: 22),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Note
                    _label('Ghi chú', labelColor),
                    TextFormField(
                      controller: _noteController,
                      maxLines: 2,
                      style: TextStyle(fontFamily: 'Montserrat', fontSize: 14, color: textColor),
                      decoration: InputDecoration(
                        hintText: 'Thêm ghi chú...',
                        prefixIcon: const Icon(Icons.edit_note_rounded, size: 22),
                        filled: true,
                        fillColor: cardColor,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: borderColor)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: borderColor)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.primary, width: 2)),
                      ),
                    ),
                    const SizedBox(height: 30),

                    // Save button
                    GestureDetector(
                      onTap: _saving ? null : _save,
                      child: Container(
                        height: 56,
                        decoration: BoxDecoration(
                          gradient: isIncome ? AppTheme.incomeGradient : AppTheme.expenseGradient,
                          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                          boxShadow: [BoxShadow(color: accentColor.withValues(alpha: 0.35), blurRadius: 20, offset: const Offset(0, 8))],
                        ),
                        child: Center(
                          child: _saving
                              ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                              : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(isIncome ? Icons.add_circle_outline_rounded : Icons.remove_circle_outline_rounded, color: Colors.white, size: 20),
                              const SizedBox(width: 10),
                              Text(isIncome ? 'Lưu thu nhập' : 'Lưu chi tiêu',
                                  style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String text, Color color) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(text, style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w600, color: color, letterSpacing: 0.3)),
  );

  Widget _typeBtn(String label, String type, Color activeColor) {
    final sel = _type == type;
    return Expanded(
      child: GestureDetector(
        onTap: () => _onTypeChange(type),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: double.infinity,
          decoration: BoxDecoration(
            color: sel ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(label, style: TextStyle(
              fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 14,
              color: sel ? activeColor : Colors.white.withValues(alpha: 0.75),
            )),
          ),
        ),
      ),
    );
  }

  IconData _walletIcon(String type) {
    switch (type) {
      case 'bank': return Icons.account_balance_rounded;
      case 'card': return Icons.credit_card_rounded;
      default:     return Icons.money_rounded;
    }
  }

  Color _walletColor(String type) {
    switch (type) {
      case 'bank': return AppTheme.primary;
      case 'card': return AppTheme.accent;
      default:     return AppTheme.income;
    }
  }

  String _walletLabel(String type) {
    switch (type) {
      case 'bank': return 'Ngân hàng';
      case 'card': return 'Thẻ tín dụng';
      default:     return 'Tiền mặt';
    }
  }
}

// ── Wallet Picker Sheet ────────────────────────────────────
class _WalletPickerSheet extends StatelessWidget {
  final List<QueryDocumentSnapshot> wallets;
  final String? selectedId;
  final void Function(String id, String name, String type) onSelect;
  const _WalletPickerSheet({required this.wallets, required this.selectedId, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg     = isDark ? AppTheme.darkCard : AppTheme.lightSurface;
    final border = isDark ? AppTheme.darkBorder : AppTheme.lightBorder;

    return Container(
      decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          const Text('Chọn ví', style: TextStyle(fontFamily: 'Montserrat', fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          if (wallets.isEmpty)
            const Padding(padding: EdgeInsets.all(20), child: Text('Chưa có ví nào', style: TextStyle(fontFamily: 'Montserrat')))
          else
            ...wallets.map((doc) {
              final data  = doc.data() as Map<String, dynamic>;
              final id    = doc.id;
              final name  = data['name'] as String? ?? 'Ví';
              final type  = data['type'] as String? ?? 'cash';
              final bal   = (data['balance'] as num?)?.toDouble() ?? 0.0;
              final isSelected = id == selectedId;

              final IconData icon;
              final Color color;
              switch (type) {
                case 'bank': icon = Icons.account_balance_rounded;  color = AppTheme.primary; break;
                case 'card': icon = Icons.credit_card_rounded;       color = AppTheme.accent;  break;
                default:     icon = Icons.money_rounded;             color = AppTheme.income;
              }
              final typeLabel = type == 'bank' ? 'Ngân hàng' : type == 'card' ? 'Thẻ tín dụng' : 'Tiền mặt';

              return GestureDetector(
                onTap: () => onSelect(id, name, type),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isSelected ? AppTheme.primary.withValues(alpha: 0.08) : bg,
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    border: Border.all(color: isSelected ? AppTheme.primary : border, width: isSelected ? 2 : 1),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44, height: 44,
                        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                        child: Icon(icon, color: color, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 14)),
                            const SizedBox(height: 2),
                            Text(typeLabel, style: const TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: AppTheme.lightMuted)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${_fmt(bal)}₫',
                            style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 14, color: bal >= 0 ? AppTheme.income : AppTheme.expense),
                          ),
                          if (isSelected) const Icon(Icons.check_circle_rounded, color: AppTheme.primary, size: 18),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  String _fmt(double v) {
    if (v >= 1e9)  return '${(v / 1e9).toStringAsFixed(1)}T';
    if (v >= 1e6)  return '${(v / 1e6).toStringAsFixed(1)}Tr';
    if (v >= 1e3)  return '${(v / 1e3).toStringAsFixed(0)}K';
    return v.toStringAsFixed(0);
  }
}

class _WalletType {
  final String type, label;
  final IconData icon;
  final Color color;
  const _WalletType(this.type, this.label, this.icon, this.color);
}