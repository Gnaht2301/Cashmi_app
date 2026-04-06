import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../models/app_theme.dart';
import '../models/gold_provider.dart';
import '../models/app_config.dart';
import 'package:provider/provider.dart';

class WalletsScreen extends StatefulWidget {
  const WalletsScreen({super.key});
  @override State<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends State<WalletsScreen> {
  final _db  = FirebaseFirestore.instance;
  final _fmt = NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);
  String? get _userEmail => FirebaseAuth.instance.currentUser?.email;

  // _freeLimit now comes from AppConfig (remote config)

  // Wallet type configs
  static const _walletTypes = [
    _WType('cash',   'Tiền mặt',      Icons.money_rounded,              Color(0xFF10B981)),
    _WType('bank',   'Ngân hàng',     Icons.account_balance_rounded,    Color(0xFF6366F1)),
    _WType('card',   'Thẻ tín dụng', Icons.credit_card_rounded,        Color(0xFF06B6D4)),
    _WType('ewallet','Ví điện tử',    Icons.phone_android_rounded,      Color(0xFFF59E0B)),
    _WType('crypto', 'Crypto',        Icons.currency_bitcoin_rounded,   Color(0xFFFF8C00)),
    _WType('invest', 'Đầu tư',        Icons.trending_up_rounded,        Color(0xFF845EC2)),
  ];

  _WType _typeConfig(String type) =>
      _walletTypes.firstWhere((t) => t.key == type, orElse: () => _walletTypes.first);

  Stream<List<Map<String, dynamic>>> _walletStream() {
    if (_userEmail == null) return const Stream.empty();
    return _db.collection('users').doc(_userEmail!).collection('wallets')
        .snapshots()
        .map((s) {
      final list = s.docs.map((d) => {...d.data(), 'id': d.id}).toList();
      // Sort client-side to avoid Firestore index requirement
      list.sort((a, b) {
        final ta = (a['createdAt'] as dynamic)?.millisecondsSinceEpoch ?? 0;
        final tb = (b['createdAt'] as dynamic)?.millisecondsSinceEpoch ?? 0;
        return ta.compareTo(tb);
      });
      return list;
    });
  }

  // _isGold() replaced by context.read<GoldProvider>().isGold


  Future<void> _showAddSheet({Map<String, dynamic>? existing}) async {
    // Use GoldProvider (sync) instead of async Firestore read
    final isGold    = context.read<GoldProvider>().isGold;
    final freeLimit = context.read<AppConfig>().freeWalletLimit;
    final wallets   = await _db.collection('users').doc(_userEmail!).collection('wallets').get();
    final activeCount = wallets.docs.where((d) => d.data()['locked'] != true).length;
    if (!isGold && existing == null && activeCount >= freeLimit) {
      _showGoldGate(); return;
    }
    if (!mounted) return;
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (_) => _AddWalletSheet(
        existing: existing,
        walletTypes: _walletTypes,
        onSave: (name, balance, type) => _saveWallet(name, balance, type, existing?['id']),
      ),
    );
  }

  Future<void> _saveWallet(String name, double balance, String type, String? docId) async {
    if (_userEmail == null) return;
    if (docId != null) {
      // Edit: update name and type only (don't overwrite balance)
      await _db.collection('users').doc(_userEmail!).collection('wallets')
          .doc(docId).update({'name': name, 'type': type});
    } else {
      // Create: save all fields including initial balance
      await _db.collection('users').doc(_userEmail!).collection('wallets').add({
        'name':      name,
        'balance':   balance,   // ← initial balance saved correctly
        'type':      type,
        'color':     _typeConfig(type).color.toARGB32(),
        'icon':      'account_balance_wallet',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    HapticFeedback.mediumImpact();
  }

  Future<void> _deleteWallet(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
        title: const Text('Xoá ví?', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700)),
        content: const Text('Ví sẽ bị xoá. Lịch sử giao dịch vẫn được giữ lại.', style: TextStyle(fontFamily: 'Montserrat')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Huỷ')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.expense),
            child: const Text('Xoá', style: TextStyle(fontFamily: 'Montserrat')),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _db.collection('users').doc(_userEmail!).collection('wallets').doc(id).delete();
    }
  }

  void _showGoldGate() {
    showModalBottomSheet(
      context: context, backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.all(28),
        decoration: const BoxDecoration(
          color: Color(0xFF0D0D1A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 24),
          Container(width: 64, height: 64,
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFF8C00)]), borderRadius: BorderRadius.circular(20)),
              child: const Icon(Icons.workspace_premium, color: Colors.white, size: 34)),
          const SizedBox(height: 16),
          const Text('Tính năng Gold', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('Gói Free chỉ hỗ trợ \${context.read<AppConfig>().freeWalletLimit} ví.\nNâng cấp Gold để tạo ví không giới hạn!',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.5), fontSize: 13, height: 1.6)),
          const SizedBox(height: 24),
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              height: 52, decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFF8C00)]), borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
              child: const Center(child: Text('Xem Gold Member', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15))),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(onPressed: () => Navigator.pop(context),
              child: Text('Để sau', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.35)))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg     = isDark ? AppTheme.darkBg    : AppTheme.lightBg;
    final card   = isDark ? AppTheme.darkCard   : Colors.white;
    final border = isDark ? AppTheme.darkBorder : AppTheme.lightBorder;
    final txt    = isDark ? Colors.white        : const Color(0xFF1F2937);
    final muted  = isDark ? Colors.white54      : AppTheme.lightMuted;

    return Scaffold(
      backgroundColor: bg,
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _walletStream(),
        builder: (ctx, snap) {
          final wallets       = snap.data ?? [];
          final activeWallets = wallets.where((w) => w['locked'] != true).toList();
          final lockedWallets = wallets.where((w) => w['locked'] == true).toList();
          final totalBal      = activeWallets.fold(0.0, (s, w) => s + (w['balance'] as num? ?? 0).toDouble());

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 56, 20, 28),
                  decoration: const BoxDecoration(
                    gradient: AppTheme.headerGradient,
                    borderRadius: BorderRadius.only(bottomLeft: Radius.circular(32), bottomRight: Radius.circular(32)),
                  ),
                  child: Column(children: [
                    Row(children: [
                      GestureDetector(onTap: () => Navigator.pop(context),
                          child: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), shape: BoxShape.circle),
                              child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20))),
                      const SizedBox(width: 12),
                      const Expanded(child: Text('Quản lý ví', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700))),
                      GestureDetector(
                        onTap: () => _showAddSheet(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(AppTheme.radiusFull), border: Border.all(color: Colors.white.withValues(alpha: 0.3))),
                          child: const Row(children: [
                            Icon(Icons.add_rounded, color: Colors.white, size: 16),
                            SizedBox(width: 4),
                            Text('Thêm ví', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                          ]),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 24),
                    Column(children: [
                      const Text('Tổng số dư', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white60, fontSize: 13)),
                      const SizedBox(height: 6),
                      Text(_fmt.format(totalBal), style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text('${activeWallets.length} ví hoạt động${lockedWallets.isNotEmpty ? " · ${lockedWallets.length} khoá" : ""}', style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white54, fontSize: 12)),
                    ]),
                  ]),
                ),
              ),

              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                sliver: SliverList(delegate: SliverChildListDelegate([
                  if (snap.connectionState == ConnectionState.waiting)
                    const Center(child: CircularProgressIndicator(color: AppTheme.primary))
                  else if (wallets.isEmpty)
                    _EmptyWallet(onAdd: _showAddSheet, isDark: isDark)
                  else ...[
                      // Group by type
                      ..._walletTypes.map((typeConfig) {
                        final group = wallets.where((w) => (w['type'] as String? ?? 'cash') == typeConfig.key).toList();
                        if (group.isEmpty) return const SizedBox.shrink();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(children: [
                                Container(width: 6, height: 6, decoration: BoxDecoration(color: typeConfig.color, shape: BoxShape.circle)),
                                const SizedBox(width: 8),
                                Text(typeConfig.label, style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, fontWeight: FontWeight.w700, color: muted, letterSpacing: 1)),
                              ]),
                            ),
                            ...group.map((w) => _WalletCard(
                              wallet: w, typeConfig: typeConfig, fmt: _fmt,
                              isDark: isDark, card: card, border: border, txt: txt, muted: muted,
                              onEdit: () => _showAddSheet(existing: w),
                              onDelete: () => _deleteWallet(w['id']),
                            )),
                            const SizedBox(height: 16),
                          ],
                        );
                      }),

                      // Free limit notice — sync from GoldProvider + AppConfig
                      if (!context.watch<GoldProvider>().isGold)
                        Builder(builder: (ctx) {
                          final limit = ctx.read<AppConfig>().freeWalletLimit;
                          return Container(
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1A1040),
                              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                              border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.3)),
                            ),
                            child: Row(children: [
                              const Icon(Icons.lock_outline_rounded, color: Color(0xFFFFD700), size: 18),
                              const SizedBox(width: 10),
                              Expanded(child: Text(
                                'Gói Free: \${activeWallets.length}/\$limit ví. Nâng cấp Gold để thêm không giới hạn.',
                                style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white70, fontSize: 12),
                              )),
                            ]),
                          );
                        }),
                    ],
                ])),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Wallet Card ────────────────────────────────────────────
class _WalletCard extends StatelessWidget {
  final Map<String, dynamic> wallet;
  final _WType typeConfig;
  final NumberFormat fmt;
  final bool isDark; final Color card, border, txt, muted;
  final VoidCallback onEdit, onDelete;
  const _WalletCard({required this.wallet, required this.typeConfig, required this.fmt, required this.isDark, required this.card, required this.border, required this.txt, required this.muted, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final bal  = (wallet['balance'] as num? ?? 0).toDouble();
    final name = wallet['name'] as String? ?? 'Ví';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: border),
        boxShadow: isDark ? null : AppTheme.cardShadow,
      ),
      child: Row(
        children: [
          Container(width: 48, height: 48,
              decoration: BoxDecoration(color: typeConfig.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
              child: Icon(typeConfig.icon, color: typeConfig.color, size: 24)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: TextStyle(fontFamily: 'Montserrat', fontSize: 14, fontWeight: FontWeight.w700, color: txt)),
            const SizedBox(height: 3),
            Text(typeConfig.label, style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: muted)),
          ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(fmt.format(bal), style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w800, color: bal >= 0 ? typeConfig.color : AppTheme.expense)),
            const SizedBox(height: 6),
            Row(children: [
              GestureDetector(onTap: onEdit,
                  child: Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.edit_outlined, size: 14, color: AppTheme.primary))),
              const SizedBox(width: 6),
              GestureDetector(onTap: onDelete,
                  child: Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: AppTheme.expense.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.delete_outline_rounded, size: 14, color: AppTheme.expense))),
            ]),
          ]),
        ],
      ),
    );
  }
}

// ── Add Wallet Sheet ───────────────────────────────────────
class _AddWalletSheet extends StatefulWidget {
  final Map<String, dynamic>? existing;
  final List<_WType> walletTypes;
  final void Function(String name, double balance, String type) onSave;
  const _AddWalletSheet({this.existing, required this.walletTypes, required this.onSave});
  @override State<_AddWalletSheet> createState() => _AddWalletSheetState();
}

class _AddWalletSheetState extends State<_AddWalletSheet> {
  late TextEditingController _nameCtrl;
  late TextEditingController _balCtrl;
  late String _selectedType;

  @override
  void initState() {
    super.initState();
    _nameCtrl     = TextEditingController(text: widget.existing?['name'] ?? '');
    _balCtrl      = TextEditingController(text: widget.existing != null ? (widget.existing!['balance'] as num).toStringAsFixed(0) : '');
    _selectedType = widget.existing?['type'] ?? 'cash';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card   = isDark ? AppTheme.darkCard : Colors.white;
    final border = isDark ? AppTheme.darkBorder : AppTheme.lightBorder;
    final txt    = isDark ? Colors.white : const Color(0xFF1F2937);
    final isEdit = widget.existing != null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: card, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 20),
          Text(isEdit ? 'Chỉnh sửa ví' : 'Thêm ví mới', style: TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w700, color: txt)),
          const SizedBox(height: 20),

          // Wallet type chips
          Text('Loại ví', style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: Colors.grey.shade500, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: ListView(scrollDirection: Axis.horizontal, children: widget.walletTypes.map((t) {
              final sel = _selectedType == t.key;
              return GestureDetector(
                onTap: () => setState(() => _selectedType = t.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: sel ? t.color : t.color.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                    border: Border.all(color: sel ? t.color : t.color.withValues(alpha: 0.3)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(t.icon, size: 14, color: sel ? Colors.white : t.color),
                    const SizedBox(width: 6),
                    Text(t.label, style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w600, color: sel ? Colors.white : t.color)),
                  ]),
                ),
              );
            }).toList()),
          ),
          const SizedBox(height: 16),

          // Name
          TextField(controller: _nameCtrl,
              style: TextStyle(fontFamily: 'Montserrat', color: txt, fontSize: 14),
              decoration: InputDecoration(
                labelText: 'Tên ví', prefixIcon: const Icon(Icons.label_outline_rounded, size: 20),
                filled: true, fillColor: isDark ? AppTheme.darkBg : AppTheme.lightBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: border)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.primary, width: 2)),
              )),
          const SizedBox(height: 12),

          // Balance (only new)
          if (!isEdit) TextField(controller: _balCtrl,
              keyboardType: TextInputType.number,
              style: TextStyle(fontFamily: 'Montserrat', color: txt, fontSize: 14),
              decoration: InputDecoration(
                labelText: 'Số dư ban đầu', prefixIcon: const Icon(Icons.attach_money_rounded, size: 20),
                filled: true, fillColor: isDark ? AppTheme.darkBg : AppTheme.lightBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: border)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.primary, width: 2)),
              )),

          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd))),
              child: Text('Huỷ', style: TextStyle(fontFamily: 'Montserrat', color: txt)),
            )),
            const SizedBox(width: 12),
            Expanded(child: AppTheme.gradientButton(
              label: isEdit ? 'Lưu' : 'Thêm ví',
              onTap: () {
                final name = _nameCtrl.text.trim();
                if (name.isEmpty) return;
                final bal = double.tryParse(_balCtrl.text.replaceAll(',', '')) ?? 0;
                Navigator.pop(context);
                widget.onSave(name, bal, _selectedType);
              },
            )),
          ]),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

class _EmptyWallet extends StatelessWidget {
  final Future<void> Function() onAdd;
  final bool isDark;
  const _EmptyWallet({required this.onAdd, required this.isDark});
  @override
  Widget build(BuildContext context) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    const SizedBox(height: 60),
    Icon(Icons.account_balance_wallet_outlined, size: 64, color: Colors.grey.shade400),
    const SizedBox(height: 16),
    Text('Chưa có ví nào', style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w700, color: Colors.grey.shade600)),
    const SizedBox(height: 8),
    Text('Thêm ví để bắt đầu quản lý tài chính', style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, color: Colors.grey.shade500)),
    const SizedBox(height: 24),
    AppTheme.gradientButton(label: 'Thêm ví đầu tiên', onTap: onAdd, width: 200),
  ]);
}

class _WType {
  final String key, label;
  final IconData icon;
  final Color color;
  const _WType(this.key, this.label, this.icon, this.color);
}