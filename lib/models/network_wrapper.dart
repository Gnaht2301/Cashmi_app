import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class NetworkWrapper extends StatefulWidget {
  final Widget child;
  const NetworkWrapper({super.key, required this.child});
  @override State<NetworkWrapper> createState() => _NetworkWrapperState();
}

class _NetworkWrapperState extends State<NetworkWrapper> {
  bool _isOffline = false;
  bool _isSyncing = false;
  late StreamSubscription _sub;

  @override
  void initState() {
    super.initState();
    _checkInternet();
    _sub = Connectivity().onConnectivityChanged.listen((_) => _checkInternet());
  }

  @override
  void dispose() { _sub.cancel(); super.dispose(); }

  Future<void> _checkInternet() async {
    try {
      final r = await InternetAddress.lookup('google.com').timeout(const Duration(seconds: 3));
      if (r.isNotEmpty && r[0].rawAddress.isNotEmpty) {
        if (_isOffline) { _showReconnected(); _sync(); }
        if (mounted) setState(() => _isOffline = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isOffline = true);
    }
  }

  void _sync() async {
    if (mounted) setState(() => _isSyncing = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _isSyncing = false);
  }

  void _showReconnected() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Đã kết nối lại Internet', style: TextStyle(fontFamily: 'Montserrat')),
      backgroundColor: Colors.green,
      behavior: SnackBarBehavior.floating,
      duration: Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    // ⚠️ FIX: StackFit.expand ảm bảo child fill hết màn hình, không bị trắng
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_isOffline || _isSyncing)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeInOut,
            top: 60, left: 0, right: 0,
            child: _Banner(isOffline: _isOffline, isSyncing: _isSyncing),
          ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  final bool isOffline, isSyncing;
  const _Banner({required this.isOffline, required this.isSyncing});

  @override
  Widget build(BuildContext context) {
    final text  = isOffline ? 'Không có kết nối Internet' : 'Đang đồng bộ dữ liệu...';
    final icon  = isOffline ? Icons.wifi_off_rounded : Icons.sync_rounded;
    // ⚠️ FIX: dùng Colors.red/Colors.blue trực tiếp thay vì color.shade700
    final color = isOffline ? Colors.red.shade400 : Colors.blue.shade400;
    final bgColor = isOffline ? Colors.red : Colors.blue;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: bgColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: bgColor.withValues(alpha: 0.4)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (isSyncing)
                  const SizedBox(width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blue))
                else
                  Icon(icon, color: color, size: 20),
                const SizedBox(width: 10),
                Text(text, style: TextStyle(fontFamily: 'Montserrat', color: color, fontWeight: FontWeight.w600, fontSize: 13)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}