import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_theme.dart';
import '../models/theme_provider.dart';

// ── Theme definitions ──────────────────────────────────────
class _ThemeDef {
  final String key, name, subtitle;
  final List<Color> previewColors;
  final bool isGold;
  const _ThemeDef({required this.key, required this.name, required this.subtitle, required this.previewColors, this.isGold = false});
}

class ThemeScreen extends StatefulWidget {
  const ThemeScreen({super.key});
  @override State<ThemeScreen> createState() => _ThemeScreenState();
}

class _ThemeScreenState extends State<ThemeScreen> {
  final _db = FirebaseFirestore.instance;
  String? get _userEmail => FirebaseAuth.instance.currentUser?.email;

  String _selectedTheme = 'default';
  bool   _isGold        = false;

  static const _themes = [
    _ThemeDef(key: 'default',  name: 'Default Light',    subtitle: 'Sáng, tinh tế – mặc định',
        previewColors: [Color(0xFF6366F1), Color(0xFFF8FAFF), Color(0xFF10B981)]),
    _ThemeDef(key: 'dark_pro', name: 'Dark Pro',          subtitle: 'Tối cao cấp, dễ nhìn ban đêm',
        previewColors: [Color(0xFF0A0F1E), Color(0xFF1F2937), Color(0xFF6366F1)]),
    _ThemeDef(key: 'fintech',  name: 'Fintech Gradient',  subtitle: 'Gradient tím – xanh hiện đại', isGold: true,
        previewColors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFF06B6D4)]),
    _ThemeDef(key: 'glass',    name: 'Glass UI',          subtitle: 'Frosted glass sang trọng', isGold: true,
        previewColors: [Color(0xFF0D1117), Color(0xFF1F2A3A), Color(0xFF38BDF8)]),
    _ThemeDef(key: 'gold',     name: 'Gold Theme',        subtitle: 'Vàng rực – dành cho Gold Member', isGold: true,
        previewColors: [Color(0xFF1A1005), Color(0xFF2D1B00), Color(0xFFFFD700)]),
    _ThemeDef(key: 'mint',     name: 'Mint Fresh',        subtitle: 'Xanh bạc hà tươi mát',
        previewColors: [Color(0xFF064E3B), Color(0xFFECFDF5), Color(0xFF10B981)]),
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (_userEmail == null) return;
    final doc = await _db.collection('users').doc(_userEmail!).get();
    setState(() {
      _selectedTheme = doc.data()?['theme'] ?? 'default';
      _isGold        = doc.data()?['isGold'] ?? false;
    });
  }

  Future<void> _applyTheme(String key, bool isGoldTheme) async {
    if (isGoldTheme && !_isGold) {
      _showGoldGate(); return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _selectedTheme = key);
    // ⭐ ThemeProvider.applyTheme handles both local save + Firebase sync
    await context.read<ThemeProvider>().applyTheme(key);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Đã áp dụng theme "${_themes.firstWhere((t) => t.key == key).name}"',
            style: const TextStyle(fontFamily: 'Montserrat')),
        backgroundColor: AppTheme.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
        duration: const Duration(seconds: 2),
      ));
    }
  }

  void _showGoldGate() {
    showModalBottomSheet(
      context: context, backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.all(28),
        decoration: const BoxDecoration(color: Color(0xFF0D0D1A), borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 24),
          Container(width: 64, height: 64,
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFF8C00)]), borderRadius: BorderRadius.circular(20)),
              child: const Icon(Icons.workspace_premium, color: Colors.white, size: 34)),
          const SizedBox(height: 16),
          const Text('Theme Gold', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('Theme này dành riêng cho Gold Member.\nNâng cấp để mở khoá tất cả theme cao cấp!',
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
          const SizedBox(height: 8),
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
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 56, 20, 28),
              decoration: const BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: BorderRadius.only(bottomLeft: Radius.circular(32), bottomRight: Radius.circular(32)),
              ),
              child: Row(children: [
                GestureDetector(onTap: () => Navigator.pop(context),
                    child: Container(padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), shape: BoxShape.circle),
                        child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20))),
                const SizedBox(width: 12),
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Premium Themes', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                  Text('Tuỳ chỉnh giao diện Cashmi', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white60, fontSize: 11)),
                ])),
                if (_isGold)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFF8C00)]),
                      borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                    ),
                    child: const Row(children: [
                      Icon(Icons.workspace_premium, color: Colors.white, size: 13),
                      SizedBox(width: 4),
                      Text('Gold', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                    ]),
                  ),
              ]),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.all(20),
            sliver: SliverList(delegate: SliverChildListDelegate([
              Text('Chọn giao diện', style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w700, color: muted, letterSpacing: 0.8)),
              const SizedBox(height: 14),

              // Theme grid
              GridView.count(
                shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2, mainAxisSpacing: 14, crossAxisSpacing: 14,
                childAspectRatio: 0.85,
                children: _themes.map((t) => _ThemeCard(
                  theme: t,
                  isSelected: _selectedTheme == t.key,
                  isGoldLocked: t.isGold && !_isGold,
                  onTap: () => _applyTheme(t.key, t.isGold),
                  isDark: isDark, card: card, border: border, txt: txt, muted: muted,
                )).toList(),
              ),

              const SizedBox(height: 24),

              // Quick dark mode toggle
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppTheme.radiusLg), border: Border.all(color: border), boxShadow: isDark ? null : AppTheme.cardShadow),
                child: Consumer<ThemeProvider>(
                  builder: (_, provider, __) => Row(children: [
                    Container(width: 40, height: 40,
                        decoration: BoxDecoration(color: provider.isDark ? Colors.white10 : const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(12)),
                        child: Icon(provider.isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                            color: provider.isDark ? Colors.white : const Color(0xFF6366F1), size: 20)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Chế độ tối', style: TextStyle(fontFamily: 'Montserrat', fontSize: 14, fontWeight: FontWeight.w600, color: txt)),
                      Text('Bật để dễ nhìn ban đêm', style: TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: muted)),
                    ])),
                    Switch.adaptive(
                      value: provider.isDark,
                      onChanged: provider.toggle,
                      activeColor: AppTheme.primary,
                    ),
                  ]),
                ),
              ),

              const SizedBox(height: 16),

              // Preview note
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                ),
                child: Row(children: [
                  const Icon(Icons.info_outline_rounded, color: AppTheme.primary, size: 16),
                  const SizedBox(width: 10),
                  Expanded(child: Text('Theme áp dụng ngay lập tức và lưu trên tất cả thiết bị.',
                      style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: isDark ? Colors.white70 : const Color(0xFF374151)))),
                ]),
              ),
              const SizedBox(height: 80),
            ])),
          ),
        ],
      ),
    );
  }
}

// ── Theme Card ─────────────────────────────────────────────
class _ThemeCard extends StatelessWidget {
  final _ThemeDef theme;
  final bool isSelected, isGoldLocked;
  final VoidCallback onTap;
  final bool isDark; final Color card, border, txt, muted;

  const _ThemeCard({required this.theme, required this.isSelected, required this.isGoldLocked, required this.onTap, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          border: Border.all(color: isSelected ? AppTheme.primary : border, width: isSelected ? 2.5 : 1),
          boxShadow: isSelected ? [BoxShadow(color: AppTheme.primary.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 4))] : (isDark ? null : AppTheme.cardShadow),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Preview area
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppTheme.radiusLg - 1)),
                child: Stack(
                  children: [
                    // Background fill
                    Container(color: theme.previewColors[0]),
                    // Mock UI elements
                    Positioned(left: 12, top: 12, right: 12,
                        child: Container(height: 28, decoration: BoxDecoration(color: theme.previewColors[2].withValues(alpha: 0.35), borderRadius: BorderRadius.circular(8)))),
                    Positioned(left: 12, top: 50, right: 32,
                        child: Container(height: 10, decoration: BoxDecoration(color: theme.previewColors[1].withValues(alpha: 0.5), borderRadius: BorderRadius.circular(5)))),
                    Positioned(left: 12, top: 68, right: 48,
                        child: Container(height: 8, decoration: BoxDecoration(color: theme.previewColors[1].withValues(alpha: 0.3), borderRadius: BorderRadius.circular(4)))),
                    Positioned(left: 12, bottom: 10,
                        child: Row(children: theme.previewColors.map((c) =>
                            Container(margin: const EdgeInsets.only(right: 5), width: 16, height: 16,
                                decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4)))
                        ).toList())),
                    // Gold lock overlay
                    if (isGoldLocked)
                      Container(
                        color: Colors.black.withValues(alpha: 0.45),
                        child: const Center(child: Icon(Icons.lock_rounded, color: Color(0xFFFFD700), size: 28)),
                      ),
                    // Selected check
                    if (isSelected)
                      Positioned(top: 8, right: 8,
                          child: Container(width: 22, height: 22, decoration: const BoxDecoration(color: AppTheme.primary, shape: BoxShape.circle),
                              child: const Icon(Icons.check_rounded, color: Colors.white, size: 14))),
                    // Gold badge
                    if (theme.isGold && !isGoldLocked)
                      Positioned(top: 8, right: 8,
                          child: Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFF8C00)]), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                              child: const Text('Gold', style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 8, fontWeight: FontWeight.w800)))),
                  ],
                ),
              ),
            ),
            // Info
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(theme.name, style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, fontWeight: FontWeight.w700, color: txt), overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(theme.subtitle, style: TextStyle(fontFamily: 'Montserrat', fontSize: 9, color: muted), overflow: TextOverflow.ellipsis, maxLines: 2),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}