import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/app_theme.dart';
import '../services/admin_service.dart';
import '../services/notification_service.dart';
import '../l10n/app_localizations.dart';

/// Admin Panel — chỉ hiển thị khi isAdmin == true
/// Truy cập: Settings → phiên bản tap 5 lần → Admin Panel
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _fmt = DateFormat('dd/MM/yyyy HH:mm');

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
  }
  @override void dispose() { _tabs.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg   = dark ? AppTheme.darkBg : AppTheme.lightBg;

    return FutureBuilder<bool>(
      future: AdminService.checkIsAdmin(),
      builder: (ctx, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.data != true) {
          return const Scaffold(
            body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.lock_rounded, size: 48, color: Colors.grey),
              SizedBox(height: 12),
              Text('Không có quyền truy cập', style: TextStyle(fontFamily: 'Montserrat', color: Colors.grey)),
            ])),
          );
        }
        return _buildAdminContent(context, dark, bg);
      },
    );
  }

  Widget _buildAdminContent(BuildContext context, bool dark, Color bg) {

    return Scaffold(
      backgroundColor: bg,
      body: Column(children: [
        // ── Header ────────────────────────────────────
        Container(
          padding: const EdgeInsets.fromLTRB(20, 56, 20, 0),
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF1A0533), Color(0xFF2D1B69)]),
          ),
          child: Column(children: [
            Row(children: [
              GestureDetector(onTap: () => Navigator.pop(context),
                  child: Container(padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), shape: BoxShape.circle),
                      child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20))),
              const SizedBox(width: 14),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Admin Panel', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                Text('Cashmi Control Center', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white54, fontSize: 11)),
              ])),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                child: const Text('ADMIN', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
              ),
            ]),
            const SizedBox(height: 16),
            TabBar(
              controller: _tabs,
              labelStyle: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 12),
              unselectedLabelStyle: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w500, fontSize: 12),
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white54,
              indicatorColor: const Color(0xFFFFD700),
              indicatorWeight: 3,
              tabs: const [
                Tab(icon: Icon(Icons.people_outline, size: 18), text: 'Users'),
                Tab(icon: Icon(Icons.campaign_outlined, size: 18), text: 'Broadcast'),
                Tab(icon: Icon(Icons.notifications_outlined, size: 18), text: 'Messages'),
                Tab(icon: Icon(Icons.settings_outlined, size: 18), text: 'Config'),
              ],
            ),
          ]),
        ),

        // ── Tab Content ───────────────────────────────
        Expanded(child: TabBarView(
          controller: _tabs,
          children: [
            _UsersTab(fmt: _fmt),
            _BroadcastTab(fmt: _fmt),
            _MessagesTab(),
            _ConfigTab(),
          ],
        )),
      ]),
    );
  }
}

// ══════════════════════════════════════════════════════════
// TAB 1: USERS
// ══════════════════════════════════════════════════════════
class _UsersTab extends StatefulWidget {
  final DateFormat fmt;
  const _UsersTab({required this.fmt});
  @override State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final dark  = Theme.of(context).brightness == Brightness.dark;
    final card  = dark ? AppTheme.darkCard  : Colors.white;
    final bdr   = dark ? AppTheme.darkBorder: AppTheme.lightBorder;
    final txt   = dark ? Colors.white       : const Color(0xFF1F2937);
    final muted = dark ? Colors.white54     : AppTheme.lightMuted;

    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: TextField(
          onChanged: (v) => setState(() => _search = v.toLowerCase()),
          decoration: InputDecoration(
            hintText: 'Tìm kiếm user...',
            hintStyle: TextStyle(fontFamily: 'Montserrat', color: muted),
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
          ),
        ),
      ),
      Expanded(child: StreamBuilder<QuerySnapshot>(
        stream: AdminService.usersStream(),
        builder: (_, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          var docs = snap.data!.docs;
          if (_search.isNotEmpty) {
            docs = docs.where((d) {
              final data = d.data() as Map;
              return d.id.toLowerCase().contains(_search) ||
                  (data['name'] as String? ?? '').toLowerCase().contains(_search);
            }).toList();
          }
          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: docs.length,
            itemBuilder: (_, i) {
              final d     = docs[i].data() as Map<String, dynamic>;
              final email = docs[i].id;
              final isGold = d['isGold'] as bool? ?? false;
              final name   = d['name'] as String? ?? email.split('@').first;
              final ts     = (d['createdAt'] as Timestamp?)?.toDate();
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: bdr)),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                      gradient: isGold ? const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]) : null,
                      color: isGold ? null : AppTheme.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(isGold ? Icons.workspace_premium_rounded : Icons.person_outline_rounded,
                        color: isGold ? Colors.white : AppTheme.primary, size: 22),
                  ),
                  title: Text(name, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 14, color: txt)),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(email, style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: muted)),
                    if (ts != null)
                      Text('Tham gia: ${widget.fmt.format(ts)}', style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: muted)),
                  ]),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: (isGold ? const Color(0xFFFFD700) : Colors.grey).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                      ),
                      child: Text(isGold ? 'Gold' : 'Free',
                          style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, fontWeight: FontWeight.w700,
                              color: isGold ? const Color(0xFFB8860B) : Colors.grey)),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => _showUserActions(context, email, d, isGold),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                        child: const Icon(Icons.edit_rounded, color: AppTheme.primary, size: 16),
                      ),
                    ),
                  ]),
                ),
              );
            },
          );
        },
      )),
    ]);
  }

  void _showUserActions(BuildContext ctx, String email, Map data, bool isGold) {
    showModalBottomSheet(
      context: ctx, backgroundColor: Colors.transparent, isScrollControlled: true,
      builder: (_) => _UserActionSheet(email: email, data: data, isGold: isGold),
    );
  }
}

class _UserActionSheet extends StatefulWidget {
  final String email; final Map data; final bool isGold;
  const _UserActionSheet({required this.email, required this.data, required this.isGold});
  @override State<_UserActionSheet> createState() => _UserActionSheetState();
}

class _UserActionSheetState extends State<_UserActionSheet> {
  bool _loading = false;
  int  _goldDays = 30;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg   = dark ? AppTheme.darkCard : Colors.white;
    final txt  = dark ? Colors.white : const Color(0xFF1F2937);

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
      decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 16),
        Text(widget.email, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 15, color: txt)),
        Text('Rank: ${widget.isGold ? "Gold 👑" : "Standard"}', style: const TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: AppTheme.lightMuted)),
        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 8),
        // Gold days picker
        if (!widget.isGold) ...[
          Row(children: [
            Text('Cấp Gold:', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, color: txt)),
            const Spacer(),
            DropdownButton<int>(
              value: _goldDays,
              items: [7, 14, 30, 60, 90, 180, 365].map((d) =>
                  DropdownMenuItem(value: d, child: Text('$d ngày'))).toList(),
              onChanged: (v) => setState(() => _goldDays = v!),
            ),
          ]),
          const SizedBox(height: 12),
          _actionBtn(context, '⭐ Cấp Gold $_goldDays ngày', const Color(0xFFFFD700), () async {
            setState(() => _loading = true);
            await AdminService.setUserGold(widget.email, true, daysFromNow: _goldDays);
            if (mounted) { Navigator.pop(context); _snack(context, 'Đã cấp Gold cho ${widget.email}'); }
          }),
          const SizedBox(height: 8),
        ],
        if (widget.isGold)
          _actionBtn(context, '⬇️ Hạ về Standard', Colors.orange, () async {
            setState(() => _loading = true);
            await AdminService.setUserGold(widget.email, false);
            if (mounted) { Navigator.pop(context); _snack(context, 'Đã hạ xuống Standard'); }
          }),
        const SizedBox(height: 8),
        _actionBtn(context, '🗑️ Xoá lịch sử giao dịch', AppTheme.expense, () async {
          final ok = await _confirm(context, 'Xoá toàn bộ giao dịch của ${widget.email}?');
          if (ok) {
            await AdminService.resetUserData(widget.email, transactions: true);
            if (mounted) { Navigator.pop(context); _snack(context, 'Đã xoá giao dịch'); }
          }
        }),
        if (_loading) const Padding(padding: EdgeInsets.only(top: 16), child: CircularProgressIndicator()),
      ]),
    );
  }

  Widget _actionBtn(BuildContext ctx, String label, Color color, VoidCallback onTap) =>
      GestureDetector(
        onTap: _loading ? null : onTap,
        child: Container(
          width: double.infinity, height: 48,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppTheme.radiusMd), border: Border.all(color: color.withValues(alpha: 0.3))),
          child: Center(child: Text(label, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, color: color))),
        ),
      );

  Future<bool> _confirm(BuildContext ctx, String msg) async {
    final l = AppLocalizations.of(context);
    return await showDialog<bool>(context: ctx, builder: (_) => AlertDialog(
      title:  Text(l.confirm, style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700)),
      content: Text(msg, style: const TextStyle(fontFamily: 'Montserrat')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child:  Text(l.cancel)),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: AppTheme.expense), child:  Text(l.confirm, style: TextStyle(color: Colors.white))),
      ],
    )) ?? false;
  }

  void _snack(BuildContext ctx, String msg) => ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
    content: Text(msg, style: const TextStyle(fontFamily: 'Montserrat')),
    backgroundColor: AppTheme.income, behavior: SnackBarBehavior.floating,
  ));
}

// ══════════════════════════════════════════════════════════
// TAB 2: BROADCAST
// ══════════════════════════════════════════════════════════
class _BroadcastTab extends StatefulWidget {
  final DateFormat fmt;
  const _BroadcastTab({required this.fmt});
  @override State<_BroadcastTab> createState() => _BroadcastTabState();
}

class _BroadcastTabState extends State<_BroadcastTab> {
  final _titleCtrl   = TextEditingController();
  final _bodyCtrl    = TextEditingController();
  String _audience   = 'all';
  String _type       = 'announcement';
  bool   _sending    = false;

  static const _audiences = {'all': 'Tất cả', 'gold': 'Gold users', 'free': 'Free users'};
  static const _types     = {'announcement': '📢 Thông báo', 'promotion': '🎁 Khuyến mãi', 'warning': '⚠️ Cảnh báo', 'update': '🆕 Cập nhật'};

  @override
  Widget build(BuildContext context) {
    final dark  = Theme.of(context).brightness == Brightness.dark;
    final card  = dark ? AppTheme.darkCard  : Colors.white;
    final bdr   = dark ? AppTheme.darkBorder: AppTheme.lightBorder;
    final txt   = dark ? Colors.white       : const Color(0xFF1F2937);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // ── Compose ──────────────────────────────
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: bdr)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('📢 Gửi thông báo', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w800, fontSize: 15, color: txt)),
            const SizedBox(height: 14),
            // Target audience
            Row(children: _audiences.entries.map((e) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => setState(() => _audience = e.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _audience == e.key ? AppTheme.primary : AppTheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                  ),
                  child: Text(e.value, style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, fontWeight: FontWeight.w600, color: _audience == e.key ? Colors.white : AppTheme.primary)),
                ),
              ),
            )).toList()),
            const SizedBox(height: 12),
            // Type
            DropdownButtonFormField<String>(
              value: _type,
              items: _types.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, style: const TextStyle(fontFamily: 'Montserrat')))).toList(),
              onChanged: (v) => setState(() => _type = v!),
              decoration: InputDecoration(labelText: 'Loại thông báo', border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd))),
            ),
            const SizedBox(height: 12),
            // Title
            TextField(
              controller: _titleCtrl,
              style: TextStyle(fontFamily: 'Montserrat', color: txt),
              decoration: InputDecoration(labelText: 'Tiêu đề *', hintText: 'Vd: Cập nhật tính năng mới', border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd))),
            ),
            const SizedBox(height: 10),
            // Body
            TextField(
              controller: _bodyCtrl,
              maxLines: 3,
              style: TextStyle(fontFamily: 'Montserrat', color: txt),
              decoration: InputDecoration(labelText: 'Nội dung *', hintText: 'Nội dung chi tiết...', border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd))),
            ),
            const SizedBox(height: 16),
            // Send button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _sending ? null : _sendBroadcast,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                ),
                icon: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.send_rounded, color: Colors.white),
                label: Text(_sending ? 'Đang gửi...' : 'Gửi tới ${_audiences[_audience]}', style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ),

        const SizedBox(height: 20),
        Text('Lịch sử broadcast', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 13, color: txt)),
        const SizedBox(height: 10),

        // ── History ──────────────────────────────
        StreamBuilder<QuerySnapshot>(
          stream: AdminService.broadcastHistory(),
          builder: (_, snap) {
            final docs = snap.data?.docs ?? [];
            if (docs.isEmpty) return Text('Chưa có broadcast nào.', style: TextStyle(color: AppTheme.lightMuted));
            return Column(children: docs.map((d) {
              final data = d.data() as Map<String, dynamic>;
              final ts   = (data['createdAt'] as Timestamp?)?.toDate();
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusMd), border: Border.all(color: bdr)),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(data['title'] as String? ?? '', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 13, color: txt), maxLines: 1),
                    Text(data['body'] as String? ?? '', style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: AppTheme.lightMuted), maxLines: 2),
                    if (ts != null) Text(widget.fmt.format(ts), style: const TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: AppTheme.lightMuted)),
                  ])),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                    child: Text(_audiences[data['targetAudience']] ?? 'all', style: const TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: AppTheme.primary, fontWeight: FontWeight.w600)),
                  ),
                ]),
              );
            }).toList());
          },
        ),
      ]),
    );
  }

  Future<void> _sendBroadcast() async {
    if (_titleCtrl.text.trim().isEmpty || _bodyCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng nhập tiêu đề và nội dung')));
      return;
    }
    setState(() => _sending = true);
    await AdminService.sendBroadcast(
      title: _titleCtrl.text.trim(),
      body:  _bodyCtrl.text.trim(),
      targetAudience: _audience,
      type:           _type,
    );
    _titleCtrl.clear();
    _bodyCtrl.clear();
    if (mounted) {
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('✅ Đã gửi thông báo!', style: TextStyle(fontFamily: 'Montserrat')),
        backgroundColor: AppTheme.income, behavior: SnackBarBehavior.floating,
      ));
    }
  }
}

// ══════════════════════════════════════════════════════════
// TAB 3: NOTIFICATION MESSAGES
// ══════════════════════════════════════════════════════════
class _MessagesTab extends StatefulWidget {
  @override State<_MessagesTab> createState() => _MessagesTabState();
}

class _MessagesTabState extends State<_MessagesTab>
    with SingleTickerProviderStateMixin {
  late final TabController _slots;

  // Local editable message lists
  List<Map<String, String>> _morning  = [];
  List<Map<String, String>> _noon     = [];
  List<Map<String, String>> _evening  = [];
  bool _loading = true;
  bool _saving  = false;

  static const _slotNames = ['🌅 Sáng', '🍱 Trưa', '🌙 Tối'];

  @override
  void initState() {
    super.initState();
    _slots = TabController(length: 3, vsync: this);
    _loadMessages();
  }
  @override void dispose() { _slots.dispose(); super.dispose(); }

  Future<void> _loadMessages() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('admin_config').doc('notification_messages').get();
      final data = doc.data() ?? {};
      setState(() {
        _morning  = _toEditList(data['morning']);
        _noon     = _toEditList(data['noon']);
        _evening  = _toEditList(data['evening']);
        // Fill with defaults if empty
        if (_morning.isEmpty)  _morning  = _defaultList(NotificationService.defaultMorning);
        if (_noon.isEmpty)     _noon     = _defaultList(NotificationService.defaultNoon);
        if (_evening.isEmpty)  _evening  = _defaultList(NotificationService.defaultEvening);
        _loading = false;
      });
    } catch (_) {
      setState(() {
        _morning  = _defaultList(NotificationService.defaultMorning);
        _noon     = _defaultList(NotificationService.defaultNoon);
        _evening  = _defaultList(NotificationService.defaultEvening);
        _loading  = false;
      });
    }
  }

  List<Map<String, String>> _toEditList(dynamic raw) {
    if (raw == null) return [];
    try {
      return (raw as List).map((e) => {
        'title': e['title'] as String? ?? '',
        'body':  e['body']  as String? ?? '',
      }).toList();
    } catch (_) { return []; }
  }

  List<Map<String, String>> _defaultList(List<(String,String)> msgs) =>
      msgs.map((m) => {'title': m.$1, 'body': m.$2}).toList();

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final toTuples = (List<Map<String,String>> list) =>
          list.map((m) => (m['title'] ?? '', m['body'] ?? '')).toList();
      await NotificationService.saveMessagesToFirestore(
        morning: toTuples(_morning),
        noon:    toTuples(_noon),
        evening: toTuples(_evening),
      );
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('✅ Đã lưu & áp dụng ngay!', style: TextStyle(fontFamily: 'Montserrat')),
        backgroundColor: AppTheme.income, behavior: SnackBarBehavior.floating,
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('❌ Lỗi: $e'), backgroundColor: AppTheme.expense,
        behavior: SnackBarBehavior.floating,
      ));
    }
    if (mounted) setState(() => _saving = false);
  }

  List<Map<String,String>> _listForSlot(int i) {
    if (i == 0) return _morning;
    if (i == 1) return _noon;
    return _evening;
  }

  void _addMessage(int slot) {
    final l = AppLocalizations.of(context);
    final titleCtrl = TextEditingController();
    final bodyCtrl  = TextEditingController();
    showDialog(context: context, builder: (_) => AlertDialog(
      title: Text('Thêm thông báo ${_slotNames[slot]}',
          style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: titleCtrl,
            decoration: const InputDecoration(labelText: 'Tiêu đề (emoji + text)',
                hintText: '💡 Bạn đã ghi chi tiêu hôm nay chưa?')),
        const SizedBox(height: 10),
        TextField(controller: bodyCtrl, maxLines: 2,
            decoration: const InputDecoration(labelText: 'Nội dung',
                hintText: 'Chỉ mất 1 phút — đỡ đau đầu cuối tháng!')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child:  Text(l.cancel)),
        ElevatedButton(
          onPressed: () {
            if (titleCtrl.text.trim().isEmpty) return;
            setState(() {
              _listForSlot(slot).add({
                'title': titleCtrl.text.trim(),
                'body':  bodyCtrl.text.trim(),
              });
            });
            Navigator.pop(context);
          },
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
          child:  Text(l.add, style: TextStyle(color: Colors.white)),
        ),
      ],
    ));
  }

  void _editMessage(int slot, int idx) {
    final l = AppLocalizations.of(context);
    final list = _listForSlot(slot);
    final titleCtrl = TextEditingController(text: list[idx]['title']);
    final bodyCtrl  = TextEditingController(text: list[idx]['body']);
    showDialog(context: context, builder: (_) => AlertDialog(
      title: Text('Sửa thông báo', style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: titleCtrl,
            decoration: const InputDecoration(labelText: 'Tiêu đề')),
        const SizedBox(height: 10),
        TextField(controller: bodyCtrl, maxLines: 2,
            decoration: const InputDecoration(labelText: 'Nội dung')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child:  Text(l.cancel)),
        ElevatedButton(
          onPressed: () {
            setState(() {
              list[idx] = {'title': titleCtrl.text.trim(), 'body': bodyCtrl.text.trim()};
            });
            Navigator.pop(context);
          },
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
          child:  Text(l.save, style: TextStyle(color: Colors.white)),
        ),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final card = dark ? AppTheme.darkCard : Colors.white;
    final bdr  = dark ? AppTheme.darkBorder : AppTheme.lightBorder;
    final txt  = dark ? Colors.white : const Color(0xFF1F2937);

    if (_loading) return const Center(child: CircularProgressIndicator());

    return Column(children: [
      // Slot tabs
      Container(
        color: dark ? AppTheme.darkSurface : Colors.grey.shade100,
        child: TabBar(
          controller: _slots,
          labelStyle: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 13),
          unselectedLabelStyle: const TextStyle(fontFamily: 'Montserrat', fontSize: 13),
          labelColor: AppTheme.primary,
          unselectedLabelColor: Colors.grey,
          indicatorColor: AppTheme.primary,
          tabs: _slotNames.map((n) => Tab(text: n)).toList(),
        ),
      ),
      // Save button
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(children: [
          Expanded(child: Text(
            'Mỗi buổi random 1 câu — admin chỉnh tùy ý',
            style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: Colors.grey.shade500),
          )),
          ElevatedButton.icon(
            onPressed: _saving ? null : _save,
            style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
            icon: _saving
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.save_rounded, color: Colors.white, size: 18),
            label: Text(_saving ? 'Đang lưu...' : 'Lưu tất cả',
                style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
          ),
        ]),
      ),
      // Message lists
      Expanded(child: TabBarView(
        controller: _slots,
        children: List.generate(3, (slot) {
          final list = _listForSlot(slot);
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
            itemCount: list.length + 1,
            itemBuilder: (_, i) {
              // Add button
              if (i == list.length) {
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(
                    onPressed: () => _addMessage(slot),
                    style: OutlinedButton.styleFrom(
                        side: BorderSide(color: AppTheme.primary.withValues(alpha: 0.4)),
                        padding: const EdgeInsets.symmetric(vertical: 12)),
                    icon: const Icon(Icons.add_rounded, color: AppTheme.primary),
                    label: const Text('Thêm thông báo mới',
                        style: TextStyle(fontFamily: 'Montserrat', color: AppTheme.primary, fontWeight: FontWeight.w600)),
                  ),
                );
              }
              final msg = list[i];
              return Dismissible(
                key: ValueKey('${slot}_$i'),
                direction: DismissDirection.endToStart,
                onDismissed: (_) => setState(() => list.removeAt(i)),
                background: Container(
                  alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                      color: AppTheme.expense.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
                  child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                ),
                child: GestureDetector(
                  onTap: () => _editMessage(slot, i),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                        border: Border.all(color: bdr)),
                    child: Row(children: [
                      Container(
                        width: 28, height: 28,
                        decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.08),
                            shape: BoxShape.circle),
                        child: Center(child: Text('${i + 1}',
                            style: const TextStyle(fontFamily: 'Montserrat',
                                fontWeight: FontWeight.w800, fontSize: 11, color: AppTheme.primary))),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(msg['title'] ?? '',
                            style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700,
                                fontSize: 13, color: txt), maxLines: 1, overflow: TextOverflow.ellipsis),
                        if ((msg['body'] ?? '').isNotEmpty)
                          Text(msg['body'] ?? '',
                              style: TextStyle(fontFamily: 'Montserrat', fontSize: 11,
                                  color: Colors.grey.shade500), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ])),
                      Icon(Icons.edit_rounded, size: 16, color: Colors.grey.shade400),
                    ]),
                  ),
                ),
              );
            },
          );
        }),
      )),
    ]);
  }
}

// ══════════════════════════════════════════════════════════
// TAB 4: APP CONFIG
// ══════════════════════════════════════════════════════════
class _ConfigTab extends StatefulWidget {
  @override State<_ConfigTab> createState() => _ConfigTabState();
}

class _ConfigTabState extends State<_ConfigTab> {
  final _controllers = <String, TextEditingController>{};
  bool _saving  = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    final config = await AdminService.getAppConfig();
    if (!mounted) return;
    for (final f in _configFields) {
      final val = config[f.$1]?.toString() ?? f.$3;
      if (_controllers.containsKey(f.$1)) {
        _controllers[f.$1]!.text = val;
      } else {
        _controllers[f.$1] = TextEditingController(text: val);
      }
    }
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    for (final c in _controllers.values) c.dispose();
    super.dispose();
  }

  static const _configFields = [
    ('free_wallet_limit',  'Giới hạn ví Free',                    '2'),
    ('gold_monthly_price', 'Giá Gold tháng (₫)',                   '49000'),
    ('gold_yearly_price',  'Giá Gold năm (₫)',                     '299000'),
    ('trial_days',         'Số ngày dùng thử',                     '7'),
    ('admob_test_mode',    'AdMob test mode (true/false)',          'true'),
    ('maintenance_mode',   'Bảo trì (true = khoá app)',            'false'),
    ('maintenance_msg',    'Thông báo bảo trì',                    'Ứng dụng đang bảo trì. Vui lòng thử lại sau.'),
    ('app_version_min',    'Version tối thiểu',                    '1.0.0'),
  ];

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final card = dark ? AppTheme.darkCard : Colors.white;
    final bdr  = dark ? AppTheme.darkBorder : AppTheme.lightBorder;
    final txt  = dark ? Colors.white : const Color(0xFF1F2937);

    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppTheme.primary));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: bdr)),
          child: Column(children: [
            ..._configFields.map((f) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: _controllers[f.$1],
                style: TextStyle(fontFamily: 'Montserrat', color: txt),
                decoration: InputDecoration(
                  labelText: f.$2,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
            )),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _saveConfig,
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd))),
                child: Text(_saving ? 'Đang lưu...' : '💾 Lưu cấu hình', style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Future<void> _saveConfig() async {
    setState(() => _saving = true);
    final data = <String, dynamic>{};
    for (final f in _configFields) {
      final v = _controllers[f.$1]?.text.trim() ?? '';
      if (v == 'true') data[f.$1] = true;
      else if (v == 'false') data[f.$1] = false;
      else if (int.tryParse(v) != null) data[f.$1] = int.parse(v);
      else data[f.$1] = v;
    }
    await AdminService.updateAppConfig(data);
    if (mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('✅ Đã lưu cấu hình!', style: TextStyle(fontFamily: 'Montserrat')),
        backgroundColor: AppTheme.income, behavior: SnackBarBehavior.floating,
      ));
    }
  }
}