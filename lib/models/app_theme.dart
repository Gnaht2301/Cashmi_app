import 'package:flutter/material.dart';

class AppTheme {
  // ── Primary Palette ───────────────────────────────────────
  static const Color primary      = Color(0xFF6366F1);
  static const Color primaryDark  = Color(0xFF4F46E5);
  static const Color primaryLight = Color(0xFF818CF8);
  static const Color accent       = Color(0xFF06B6D4);

  // ── Semantic ──────────────────────────────────────────────
  static const Color income   = Color(0xFF10B981);
  static const Color expense  = Color(0xFFF43F5E);
  static const Color warning  = Color(0xFFF59E0B);

  // ── Dark Palette ──────────────────────────────────────────
  static const Color darkBg      = Color(0xFF0A0F1E);
  static const Color darkSurface = Color(0xFF111827);
  static const Color darkCard    = Color(0xFF1F2937);
  static const Color darkBorder  = Color(0xFF374151);

  // ── Light Palette ─────────────────────────────────────────
  static const Color lightBg      = Color(0xFFF8FAFF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard    = Color(0xFFFFFFFF);
  static const Color lightBorder  = Color(0xFFE5E7EB);
  static const Color lightMuted   = Color(0xFF6B7280);

  // ── Gradients ─────────────────────────────────────────────
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF6366F1), Color(0xFF4F46E5)],
    begin: Alignment.topLeft, end: Alignment.bottomRight,
  );
  static const LinearGradient headerGradient = LinearGradient(
    colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
    begin: Alignment.topLeft, end: Alignment.bottomRight,
  );
  static const LinearGradient incomeGradient = LinearGradient(
    colors: [Color(0xFF10B981), Color(0xFF059669)],
    begin: Alignment.topLeft, end: Alignment.bottomRight,
  );
  static const LinearGradient expenseGradient = LinearGradient(
    colors: [Color(0xFFF43F5E), Color(0xFFE11D48)],
    begin: Alignment.topLeft, end: Alignment.bottomRight,
  );

  // ── Shadows ───────────────────────────────────────────────
  static List<BoxShadow> cardShadow = [
    BoxShadow(color: const Color(0xFF6366F1).withValues(alpha: 0.08), blurRadius: 20, offset: const Offset(0, 8)),
    BoxShadow(color: Colors.black.withValues(alpha: 0.04),            blurRadius: 6,  offset: const Offset(0, 2)),
  ];
  static List<BoxShadow> elevatedShadow = [
    BoxShadow(color: const Color(0xFF6366F1).withValues(alpha: 0.25), blurRadius: 30, offset: const Offset(0, 10)),
  ];

  // ── Border Radius ─────────────────────────────────────────
  static const double radiusSm   = 10;
  static const double radiusMd   = 16;
  static const double radiusLg   = 20;
  static const double radiusXl   = 28;
  static const double radiusFull = 100;

  // ── Light Theme ───────────────────────────────────────────
  static ThemeData lightTheme = ThemeData(
    brightness: Brightness.light,
    scaffoldBackgroundColor: lightBg,
    fontFamily: 'Montserrat',
    colorScheme: const ColorScheme.light(primary: primary, secondary: accent, surface: lightSurface, error: expense),
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0, centerTitle: true, foregroundColor: Color(0xFF111827),
        titleTextStyle: TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
    cardTheme: CardThemeData(color: lightCard, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusLg))),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: const Color(0xFFF3F4F6),
      border:         OutlineInputBorder(borderRadius: BorderRadius.circular(radiusMd), borderSide: BorderSide.none),
      enabledBorder:  OutlineInputBorder(borderRadius: BorderRadius.circular(radiusMd), borderSide: const BorderSide(color: lightBorder, width: 1)),
      focusedBorder:  OutlineInputBorder(borderRadius: BorderRadius.circular(radiusMd), borderSide: const BorderSide(color: primary, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      labelStyle: const TextStyle(color: lightMuted, fontFamily: 'Montserrat'),
      hintStyle:  const TextStyle(color: lightMuted, fontFamily: 'Montserrat'),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(
        backgroundColor: primary, foregroundColor: Colors.white, elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd)),
        textStyle: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 15))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: primary,
        textStyle: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600))),
    textTheme: const TextTheme(
      headlineLarge:  TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Color(0xFF111827)),
      headlineMedium: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Color(0xFF111827)),
      titleLarge:     TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827)),
      titleMedium:    TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF374151)),
      bodyLarge:      TextStyle(fontSize: 15, color: Color(0xFF374151)),
      bodyMedium:     TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
      labelSmall:     TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.8, color: Color(0xFF9CA3AF)),
    ),
    dividerTheme: const DividerThemeData(color: lightBorder, thickness: 1),
    switchTheme: SwitchThemeData(
      thumbColor:  WidgetStateProperty.resolveWith((_) => Colors.white),
      trackColor:  WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? primary : const Color(0xFFD1D5DB)),
    ),
  );

  // ── Dark Theme ────────────────────────────────────────────
  static ThemeData darkTheme = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: darkBg,
    fontFamily: 'Montserrat',
    colorScheme: const ColorScheme.dark(primary: primary, secondary: accent, surface: darkSurface, error: expense),
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0, centerTitle: true, foregroundColor: Colors.white,
        titleTextStyle: TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
    cardTheme: CardThemeData(color: darkCard, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusLg))),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: darkCard,
      border:        OutlineInputBorder(borderRadius: BorderRadius.circular(radiusMd), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(radiusMd), borderSide: const BorderSide(color: darkBorder, width: 1)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(radiusMd), borderSide: const BorderSide(color: primary, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontFamily: 'Montserrat'),
      hintStyle:  TextStyle(color: Colors.white.withValues(alpha: 0.3), fontFamily: 'Montserrat'),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(
        backgroundColor: primary, foregroundColor: Colors.white, elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd)),
        textStyle: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 15))),
    textTheme: TextTheme(
      headlineLarge:  const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white),
      headlineMedium: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white),
      titleLarge:     const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
      titleMedium:    TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.87)),
      bodyLarge:      TextStyle(fontSize: 15, color: Colors.white.withValues(alpha: 0.87)),
      bodyMedium:     TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.6)),
      labelSmall:     TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.8, color: Colors.white.withValues(alpha: 0.4)),
    ),
    iconTheme: IconThemeData(color: Colors.white.withValues(alpha: 0.7)),
    dividerColor: darkBorder,
  );

  // ── Helper Widgets ────────────────────────────────────────

  /// Gradient button — onTap nullable để support disabled state
  static Widget gradientButton({
    required String label,
    VoidCallback? onTap,           // ⚠️ FIX: nullable để tránh lỗi khi disabled
    IconData? icon,
    double? width,
    double height = 52,
  }) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.5,
        child: Container(
          width: width ?? double.infinity,
          height: height,
          decoration: BoxDecoration(
            gradient: primaryGradient,
            borderRadius: BorderRadius.circular(radiusMd),
            boxShadow: enabled ? elevatedShadow : [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, color: Colors.white, size: 20), const SizedBox(width: 8)],
              Text(label, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
            ],
          ),
        ),
      ),
    );
  }

  static Widget sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(left: 2, bottom: 10),
    child: Text(text.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: lightMuted, fontFamily: 'Montserrat')),
  );
}