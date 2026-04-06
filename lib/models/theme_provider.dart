import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Manages both dark/light mode AND premium color themes.
/// Theme keys: 'default' | 'dark_pro' | 'fintech' | 'glass' | 'gold' | 'mint'
class ThemeProvider extends ChangeNotifier {
  bool   _isDark      = false;
  String _themeKey    = 'default';

  bool   get isDark     => _isDark;
  String get themeKey   => _themeKey;
  ThemeMode get themeMode => _isDark ? ThemeMode.dark : ThemeMode.light;

  ThemeProvider() { _load(); }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    _isDark   = p.getBool('dark_mode') ?? false;
    _themeKey = p.getString('theme_key') ?? 'default';
    notifyListeners();
    // Also sync from Firebase for cross-device consistency
    _syncFromFirebase();
  }

  /// Call after a new user logs in to load their theme from Firebase
  Future<void> refreshForUser() async => _syncFromFirebase();

  Future<void> _syncFromFirebase() async {
    try {
      final email = FirebaseAuth.instance.currentUser?.email;
      if (email == null) return;
      final doc = await FirebaseFirestore.instance.collection('users').doc(email).get();
      final fbTheme = doc.data()?['theme'] as String?;
      final fbDark  = doc.data()?['themeDark'] as bool?;
      if (fbTheme != null && fbTheme != _themeKey) {
        _themeKey = fbTheme;
        if (fbDark != null) _isDark = fbDark;
        final p = await SharedPreferences.getInstance();
        await p.setString('theme_key', fbTheme);
        if (fbDark != null) await p.setBool('dark_mode', fbDark);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> toggle(bool val) async {
    _isDark = val;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('dark_mode', val);
  }

  Future<void> setDark(bool val) => toggle(val);

  /// Called on logout to ensure next user starts with default theme
  Future<void> resetToDefault() async {
    _themeKey = 'default';
    _isDark   = false;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.remove('theme_key');
    await p.remove('dark_mode');
  }

  Future<void> applyTheme(String key, {bool? forceDark}) async {
    _themeKey = key;
    // Auto dark mode for dark themes
    if (['dark_pro', 'glass', 'gold_dark'].contains(key)) {
      _isDark = true;
    } else if (key == 'default' || key == 'mint' || key == 'fintech') {
      _isDark = false;
    }
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('theme_key', key);
    await p.setBool('dark_mode', _isDark);
    // ⭐ Sync to Firebase for cross-device theme
    try {
      final email = FirebaseAuth.instance.currentUser?.email;
      if (email != null) {
        await FirebaseFirestore.instance.collection('users').doc(email).update({
          'theme': key,
          'themeDark': isDark,
        });
      }
    } catch (_) {}
  }

  // ── Accent colors per theme ─────────────────────────────
  Color get primaryColor {
    switch (_themeKey) {
      case 'fintech': return const Color(0xFF7C3AED);
      case 'glass':   return const Color(0xFF38BDF8);
      case 'gold':    return const Color(0xFFB8860B);  // Dark goldenrod - richer than bright yellow
      case 'mint':    return const Color(0xFF10B981);
      default:        return const Color(0xFF6366F1);
    }
  }

  LinearGradient get headerGradient {
    switch (_themeKey) {
      case 'fintech': return const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFF06B6D4)], begin: Alignment.topLeft, end: Alignment.bottomRight);
      case 'glass':   return const LinearGradient(colors: [Color(0xFF0D1117), Color(0xFF1F2A3A), Color(0xFF0D1F35)], begin: Alignment.topLeft, end: Alignment.bottomRight);
      case 'gold':    return const LinearGradient(colors: [Color(0xFF0D0800), Color(0xFF2C1A00), Color(0xFF7B5200), Color(0xFFB8860B)], stops: [0.0, 0.35, 0.7, 1.0], begin: Alignment.topLeft, end: Alignment.bottomRight);
      case 'mint':    return const LinearGradient(colors: [Color(0xFF047857), Color(0xFF059669), Color(0xFF10B981)], begin: Alignment.topLeft, end: Alignment.bottomRight);
      case 'dark_pro':return const LinearGradient(colors: [Color(0xFF0A0F1E), Color(0xFF1F2937)], begin: Alignment.topLeft, end: Alignment.bottomRight);
      default:        return const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)], begin: Alignment.topLeft, end: Alignment.bottomRight);
    }
  }
}