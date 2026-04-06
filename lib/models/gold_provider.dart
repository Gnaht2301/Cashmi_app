import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Global reactive Gold status.
/// Usage in widgets: context.watch<GoldProvider>().isGold
/// Usage after activate: context.read<GoldProvider>().setGold(true)
class GoldProvider extends ChangeNotifier {
  bool _isGold  = false;
  bool _loading = false;

  bool get isGold  => _isGold;
  bool get loading => _loading;

  GoldProvider() { _load(); }

  Future<void> _load() async {
    _loading = true;
    notifyListeners();
    try {
      final email = FirebaseAuth.instance.currentUser?.email;
      if (email != null) {
        final doc = await FirebaseFirestore.instance
            .collection('users').doc(email).get();
        _isGold = doc.data()?['isGold'] as bool? ?? false;
      }
    } catch (_) {}
    _loading = false;
    notifyListeners();
  }

  Future<void> refresh() async => _load();

  void setGold(bool value) {
    if (_isGold == value) return;
    _isGold = value;
    notifyListeners();
  }
}