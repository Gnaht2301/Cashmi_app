import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/app_theme.dart';
import '../services/notification_service.dart';
import '../services/app_notification_service.dart';

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark  = Theme.of(context).brightness == Brightness.dark;
    final bg    = dark ? AppTheme.darkBg    : AppTheme.lightBg;
    final card  = dark ? AppTheme.darkCard  : Colors.white;
    final bdr   = dark ? AppTheme.darkBorder: AppTheme.lightBorder;
    final txt   = dark ? Colors.white       : const Color(0xFF1F2937);
    final muted = dark ? Colors.white54     : AppTheme.lightMuted;

    return Scaffold(
      backgroundColor: bg,
      body: StreamBuilder<QuerySnapshot>(
        stream: NotificationService.stream,
        builder: (ctx, snap) {
          final docs = snap.data?.docs ?? [];
          final notifs = docs.map((d) {
            final data = d.data() as Map<String, dynamic>? ?? {};
            return AppNotif(
              id:        d.id,
              title:     data['title'] as String? ?? '',
              body:      data['body']  as String? ?? '',
              read:      data['read']  as bool?   ?? false,
              type:      AppNotif.parseType(data['type'] as String?),
              extra:     Map<String, dynamic>.from(data['extra'] as Map? ?? {}),
              createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
            );
          }).toList();
          final unread = notifs.where((n) => !n.read).length;

          return CustomScrollView(slivers: [
            // ── Header ──────────────────────────────────
            SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 56, 20, 20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(28),
                    bottomRight: Radius.circular(28),
                  ),
                ),
                child: Column(children: [
                  Row(children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Text('Thông báo',
                            style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                        if (unread > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                            ),
                            child: Text('$unread mới',
                                style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ]),
                      Text('${notifs.length} thông báo', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.6), fontSize: 12)),
                    ])),
                    // Action buttons
                    if (notifs.isNotEmpty) Row(children: [
                      if (unread > 0)
                        GestureDetector(
                          onTap: () => NotificationService.markAllRead(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                            ),
                            child: const Text('Đọc tất cả',
                                style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                          ),
                        ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => _confirmDeleteAll(context),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 18),
                        ),
                      ),
                    ]),
                  ]),
                ]),
              ),
            ),

            // ── Loading ──────────────────────────────────
            if (snap.connectionState == ConnectionState.waiting)
              const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: AppTheme.primary))),

            // ── Empty state ───────────────────────────────
            if (notifs.isEmpty && snap.connectionState != ConnectionState.waiting)
              SliverFillRemaining(
                child: Center(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(
                      width: 80, height: 80,
                      decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.08), shape: BoxShape.circle),
                      child: const Icon(Icons.notifications_none_rounded, size: 40, color: AppTheme.primary),
                    ),
                    const SizedBox(height: 16),
                    Text('Chưa có thông báo nào', style: TextStyle(fontFamily: 'Montserrat', fontSize: 15, fontWeight: FontWeight.w600, color: muted)),
                    const SizedBox(height: 6),
                    Text('Các thông báo về chi tiêu, ngân sách\nvà mục tiêu sẽ hiện ở đây',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: muted.withValues(alpha: 0.6))),
                  ]),
                ),
              ),

            // ── Notification list ─────────────────────────
            if (notifs.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                        (_, i) => _NotifCard(notif: notifs[i], dark: dark, card: card, bdr: bdr, txt: txt, muted: muted),
                    childCount: notifs.length,
                  ),
                ),
              ),
          ]);
        },
      ),
    );
  }

  void _confirmDeleteAll(BuildContext ctx) {
    showModalBottomSheet(
      context: ctx,
      backgroundColor: Colors.transparent,
      builder: (_) {
        final dark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
          decoration: BoxDecoration(
            color: dark ? AppTheme.darkCard : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 20),
            const Icon(Icons.delete_outline_rounded, size: 40, color: AppTheme.expense),
            const SizedBox(height: 12),
            const Text('Xoá tất cả thông báo?',
                style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 8),
            Text('Không thể khôi phục sau khi xoá.',
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, color: Colors.grey.shade500)),
            const SizedBox(height: 24),
            Row(children: [
              Expanded(child: GestureDetector(
                onTap: () => Navigator.pop(ctx),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: dark ? Colors.white12 : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  ),
                  child: const Center(child: Text('Huỷ', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600))),
                ),
              )),
              const SizedBox(width: 12),
              Expanded(child: GestureDetector(
                onTap: () { Navigator.pop(ctx); NotificationService.deleteAll(); },
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(color: AppTheme.expense, borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                  child: const Center(child: Text('Xoá tất cả', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, color: Colors.white))),
                ),
              )),
            ]),
          ]),
        );
      },
    );
  }
}

// ── Single notification card ──────────────────────────────
class _NotifCard extends StatelessWidget {
  final AppNotif notif;
  final bool dark;
  final Color card, bdr, txt, muted;
  const _NotifCard({required this.notif, required this.dark, required this.card, required this.bdr, required this.txt, required this.muted});

  // Type → icon & color
  static const _typeConfig = {
    AppNotifType.system:      (Icons.info_outline_rounded,          0xFF6366F1),
    AppNotifType.transaction: (Icons.swap_horiz_rounded,            0xFF10B981),
    AppNotifType.budget:      (Icons.account_balance_wallet_rounded,0xFFEF4444),
    AppNotifType.savings:     (Icons.savings_rounded,               0xFFF59E0B),
    AppNotifType.gold:        (Icons.workspace_premium_rounded,     0xFFFFD700),
  };

  String _timeAgo(DateTime? dt) {
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1)  return 'Vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours   < 24) return '${diff.inHours} giờ trước';
    if (diff.inDays    < 7)  return '${diff.inDays} ngày trước';
    return DateFormat('dd/MM/yyyy').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final cfg   = _typeConfig[notif.type] ?? (Icons.info_outline_rounded, 0xFF6366F1);
    final color = Color(cfg.$2);
    final isUnread = !notif.read;

    return Dismissible(
      key: Key(notif.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => NotificationService.deleteNotif(notif.id),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppTheme.expense.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        ),
        child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.delete_outline_rounded, color: Colors.white, size: 24),
          SizedBox(height: 4),
          Text('Xoá', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
        ]),
      ),
      child: GestureDetector(
        onTap: () => NotificationService.markRead(notif.id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isUnread
                ? (dark ? color.withValues(alpha: 0.08) : color.withValues(alpha: 0.04))
                : card,
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            border: Border.all(
              color: isUnread ? color.withValues(alpha: 0.25) : bdr,
              width: isUnread ? 1.5 : 1,
            ),
            boxShadow: isUnread ? [BoxShadow(color: color.withValues(alpha: 0.1), blurRadius: 8)] : null,
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Icon
            Container(
              width: 42, height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: isUnread ? 0.15 : 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(cfg.$1, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            // Content
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(notif.title,
                    style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 13,
                        color: isUnread ? color : txt),
                    maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text(_timeAgo(notif.createdAt),
                    style: TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: muted)),
              ]),
              const SizedBox(height: 4),
              Text(notif.body,
                  style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: muted, height: 1.4),
                  maxLines: 2, overflow: TextOverflow.ellipsis),
            ])),
            // Unread dot
            if (isUnread) ...[
              const SizedBox(width: 8),
              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            ],
          ]),
        ),
      ),
    );
  }
}