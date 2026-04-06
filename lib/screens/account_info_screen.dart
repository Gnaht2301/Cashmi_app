import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_theme.dart';
import 'dart:io';

class AccountInfoScreen extends StatefulWidget {
  const AccountInfoScreen({super.key});
  @override State<AccountInfoScreen> createState() => _AccountInfoScreenState();
}

class _AccountInfoScreenState extends State<AccountInfoScreen> {
  String _name  = "";
  String _email = "";
  String _phone = "";
  String _bio   = "";
  File?  _avatarFile;
  bool   _loading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final user  = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final email = user.email;
    if (email == null) return;
    final doc = await FirebaseFirestore.instance.collection('users').doc(email).get();
    final localPath = doc.data()?['avatarLocalPath'] as String?;
    if (!mounted) return;
    setState(() {
      _name  = doc.data()?['displayName'] ?? user.displayName ?? "Người dùng";
      _email = user.email ?? "";
      _phone = doc.data()?['phone'] ?? "";
      _bio   = doc.data()?['bio']   ?? "";
      if (localPath != null && localPath.isNotEmpty) {
        _avatarFile = File(localPath);
      }
      _loading = false;
    });
  }

  Future<void> _saveField(String field, String value) async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return;
    await FirebaseFirestore.instance.collection('users').doc(email).set({field: value}, SetOptions(merge: true));
    if (field == 'displayName') {
      await FirebaseAuth.instance.currentUser?.updateDisplayName(value);
    }
    setState(() {
      if (field == 'displayName') _name  = value;
      if (field == 'phone')       _phone = value;
      if (field == 'bio')         _bio   = value;
    });
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text("Đã lưu", style: TextStyle(fontFamily: 'Montserrat')),
        backgroundColor: AppTheme.income,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: AppTheme.lightSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 20),
            const Text("Chọn ảnh đại diện", style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            ListTile(
              leading: Container(width: 42, height: 42, decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.camera_alt_rounded, color: AppTheme.primary)),
              title: const Text("Chụp ảnh", style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600)),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: Container(width: 42, height: 42, decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.photo_library_rounded, color: AppTheme.primary)),
              title: const Text("Thư viện ảnh", style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600)),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked = await picker.pickImage(source: source, imageQuality: 80, maxWidth: 400);
    if (picked == null) return;

    setState(() => _avatarFile = File(picked.path));

    // Lưu đường dẫn local vào Firestore (hoặc thay bằng Firebase Storage upload)
    // TODO: upload lên Firebase Storage → lưu URL
    // Hiện tại: lưu path local để hiển thị trong session
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email != null) {
      await FirebaseFirestore.instance.collection('users').doc(email!).set(
        {'avatarLocalPath': picked.path},
        SetOptions(merge: true),
      );
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text("Đã cập nhật ảnh đại diện", style: TextStyle(fontFamily: 'Montserrat')),
        backgroundColor: AppTheme.income, behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
      ),
    );
  }

  void _editField(String title, String fieldKey, String currentValue) {
    final ctrl = TextEditingController(text: currentValue);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark  = Theme.of(ctx).brightness == Brightness.dark;
        final bgColor = isDark ? AppTheme.darkCard    : Colors.white;
        final txtClr  = isDark ? Colors.white         : const Color(0xFF1F2937);
        final fillClr = isDark ? AppTheme.darkSurface : AppTheme.lightBg;
        final lblClr  = isDark ? Colors.white54       : AppTheme.lightMuted;
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle bar
                Center(child: Container(width: 40, height: 4,
                    decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2)))),
                const SizedBox(height: 20),
                Text('Chỉnh sửa',
                    style: TextStyle(fontFamily: 'Montserrat', fontSize: 18,
                        fontWeight: FontWeight.w700, color: txtClr)),
                const SizedBox(height: 16),
                TextField(
                  controller: ctrl, autofocus: true,
                  style: TextStyle(fontFamily: 'Montserrat', fontSize: 15, color: txtClr),
                  decoration: InputDecoration(
                    labelText: title,
                    labelStyle: TextStyle(fontFamily: 'Montserrat', color: lblClr),
                    filled: true, fillColor: fillClr,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        borderSide: BorderSide(color: isDark ? AppTheme.darkBorder : AppTheme.lightBorder)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        borderSide: BorderSide(color: isDark ? AppTheme.darkBorder : AppTheme.lightBorder)),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        borderSide: const BorderSide(color: AppTheme.primary, width: 2)),
                  ),
                ),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(color: isDark ? Colors.white24 : AppTheme.lightBorder),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd))),
                    child: Text('Huỷ',
                        style: TextStyle(fontFamily: 'Montserrat', color: txtClr)),
                  )),
                  const SizedBox(width: 12),
                  Expanded(child: AppTheme.gradientButton(label: 'Lưu', onTap: () {
                    Navigator.pop(ctx);
                    _saveField(fieldKey, ctrl.text.trim());
                  })),
                ]),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightBg,
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : CustomScrollView(
        slivers: [
          // Header
          SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 56, 24, 32),
              decoration: const BoxDecoration(
                gradient: AppTheme.headerGradient,
                borderRadius: BorderRadius.only(bottomLeft: Radius.circular(32), bottomRight: Radius.circular(32)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 40, height: 40,
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), shape: BoxShape.circle),
                          child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Text("Thông tin tài khoản", style: TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 28),
                  // Avatar
                  GestureDetector(
                    onTap: _pickAvatar,
                    child: Stack(
                      children: [
                        Container(
                          width: 96, height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 3),
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                          child: ClipOval(
                            child: _avatarFile != null
                                ? Image.file(_avatarFile!, fit: BoxFit.cover)
                                : Container(
                              color: Colors.white.withValues(alpha: 0.15),
                              child: const Icon(Icons.person, color: Colors.white54, size: 48),
                            ),
                          ),
                        ),
                        Positioned(bottom: 0, right: 0,
                          child: Container(
                            width: 32, height: 32,
                            decoration: BoxDecoration(gradient: AppTheme.primaryGradient, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                            child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 16),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(_name, style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(_email, style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.6), fontSize: 13)),
                ],
              ),
            ),
          ),

          // Info fields
          SliverPadding(
            padding: const EdgeInsets.all(20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                AppTheme.sectionLabel("Thông tin cá nhân"),
                const SizedBox(height: 10),
                _buildItem(Icons.person_outline_rounded, "Họ và tên", _name, () => _editField("Họ và tên", "displayName", _name)),
                _buildItem(Icons.mail_outline_rounded, "Email", _email, null),
                _buildItem(Icons.phone_outlined, "Số điện thoại", _phone.isEmpty ? "Chưa cập nhật" : _phone, () => _editField("Số điện thoại", "phone", _phone)),
                _buildItem(Icons.edit_note_rounded, "Giới thiệu", _bio.isEmpty ? "Chưa cập nhật" : _bio, () => _editField("Giới thiệu", "bio", _bio)),
                const SizedBox(height: 100),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItem(IconData icon, String label, String value, VoidCallback? onEdit) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTheme.lightSurface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        leading: Container(
          width: 40, height: 40,
          decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: AppTheme.primary, size: 20),
        ),
        title: Text(label, style: const TextStyle(fontFamily: 'Montserrat', fontSize: 11, color: AppTheme.lightMuted, fontWeight: FontWeight.w500)),
        subtitle: Text(value, style: const TextStyle(fontFamily: 'Montserrat', fontSize: 15, color: Color(0xFF1F2937), fontWeight: FontWeight.w600)),
        trailing: onEdit != null
            ? GestureDetector(
          onTap: onEdit,
          child: Container(
            width: 34, height: 34,
            decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
            child: const Icon(Icons.edit_outlined, color: AppTheme.primary, size: 16),
          ),
        )
            : null,
      ),
    );
  }
}