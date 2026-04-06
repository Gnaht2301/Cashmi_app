import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:vibration/vibration.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/app_theme.dart';
import '../l10n/app_localizations.dart';
import '../models/theme_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  final _emailCtrl    = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl     = TextEditingController();
  final _authService  = AuthService();
  final _formKey      = GlobalKey<FormState>();

  bool    _isLoading  = false;
  bool    _obscurePass = true;
  bool    _isRegister  = false;
  String? _errorMsg;

  late AnimationController _fadeCtrl;
  late AnimationController _shakeCtrl;
  late Animation<double>   _fadeAnim;
  late Animation<double>   _slideAnim;
  late Animation<double>   _shakeAnim;

  @override
  void initState() {
    super.initState();
    _fadeCtrl  = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _fadeAnim  = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<double>(begin: 40, end: 0).animate(CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOutCubic));
    _fadeCtrl.forward();
    _shakeCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _shakeAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -8.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -8.0, end: 8.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 8.0, end: -6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -6.0, end: 0.0), weight: 1),
    ]).animate(_shakeCtrl);
  }

  @override
  void dispose() {
    _fadeCtrl.dispose(); _shakeCtrl.dispose();
    _emailCtrl.dispose(); _passwordCtrl.dispose(); _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _triggerError(String msg) async {
    setState(() => _errorMsg = msg);
    _shakeCtrl.forward(from: 0);
    if (await Vibration.hasVibrator() ?? false) Vibration.vibrate(duration: 80);
  }

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    try {
      final email = _emailCtrl.text.trim();
      final password = _passwordCtrl.text.trim();

      if (_isRegister) {
        /// ================= REGISTER =================
        await _authService.register(email, password);
      } else {
        /// ================= LOGIN =================
        await _authService.signIn(email, password);
      }

      await _createDefaultData();

      // ... trong hàm _submit() phần catch (FirebaseAuthException e)
    } on FirebaseAuthException catch (e) {
      String msg;

      switch (e.code) {
        case 'user-not-found':
          msg = l.isVi ? 'Email chưa được đăng ký' : 'Email not registered';
          break;

        case 'wrong-password':
          msg = l.isVi ? 'Sai mật khẩu' : 'Wrong password';
          break;

      // Thêm trường hợp này vì Firebase hiện gộp chung lỗi để bảo mật
        case 'invalid-credential':
          msg = l.isVi
              ? 'Thông tin đăng nhập không chính xác'
              : 'Invalid login credentials';
          break;

        case 'email-already-in-use':
          msg = l.isVi ? 'Email đã được sử dụng' : 'Email already in use';
          break;

      // ... giữ nguyên các case khác

      /// 🌐 NETWORK
        case 'network-request-failed':
          msg = l.isVi
              ? 'Lỗi kết nối mạng'
              : 'Network error';
          break;

      /// 🔑 INVALID
        case 'invalid-email':
          msg = l.isVi
              ? 'Email không hợp lệ'
              : 'Invalid email';
          break;

        default:
          msg = l.isVi
              ? 'Đã xảy ra lỗi, thử lại'
              : 'Something went wrong';
      }

      await _triggerError(msg);

    } catch (e) {

      String msg = e.toString();

      if (msg.contains("USE_GOOGLE")) {
        msg = l.isVi
            ? 'Email này dùng Google. Hãy đăng nhập bằng Google!'
            : 'Use Google to sign in';
      } else if (msg.contains("EMAIL_NOT_FOUND")) {
        msg = l.isVi
            ? 'Email chưa đăng ký'
            : 'Email not found';
      } else if (msg.contains("EMAIL_ALREADY_EXISTS")) {
        msg = l.isVi
            ? 'Email đã tồn tại'
            : 'Email already exists';
      } else if (msg.contains("USER_CANCELLED")) {
        msg = l.isVi
            ? 'Bạn đã huỷ đăng nhập'
            : 'Sign-in cancelled';
      }

      await _triggerError(msg);

    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _googleSignIn() async {
    final l = AppLocalizations.of(context);
    setState(() { _isLoading = true; _errorMsg = null; });
    try {
      await _authService.signInWithGoogle();
      ///await Provider.of<ThemeProvider>(context, listen: false).refreshForUser();
      await _createDefaultData();
    } catch (e) {
      await _triggerError(l.googleFailed);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _createDefaultData() async {
    final svc = FirestoreService();
    await svc.createDefaultWalletIfNeeded();
    await svc.createDefaultCategoriesIfNeeded();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF0A0F1E), // ⚠️ FIX: prevent white background showing
      resizeToAvoidBottomInset: true,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0A0F1E), Color(0xFF111827), Color(0xFF1a1040)],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: FadeTransition(
              opacity: _fadeAnim,
              child: AnimatedBuilder(
                animation: _slideAnim,
                builder: (_, child) => Transform.translate(offset: Offset(0, _slideAnim.value), child: child),
                child: Form(
                  key: _formKey,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    const SizedBox(height: 48),

                    // Logo
                    Container(
                      width: 80, height: 80,
                      decoration: BoxDecoration(gradient: AppTheme.primaryGradient, borderRadius: BorderRadius.circular(24)),
                      child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 40),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      _isRegister ? l.createAccount : l.welcome,
                      style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isRegister ? l.manageSmarter : l.signInToContinue,
                      style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 36),

                    // Form card
                    AnimatedBuilder(
                      animation: _shakeCtrl,
                      builder: (_, child) => Transform.translate(offset: Offset(_shakeAnim.value, 0), child: child),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: const Color(0xFF141928),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                        ),
                        child: Column(children: [
                          if (_isRegister) ...[
                            _buildField(ctrl: _nameCtrl, label: l.fullName, icon: Icons.person_outline_rounded,
                                validator: (v) => (v == null || v.trim().isEmpty) ? (l.isVi ? 'Vui lòng nhập tên' : 'Please enter your name') : null),
                            const SizedBox(height: 14),
                          ],
                          _buildField(ctrl: _emailCtrl, label: l.email, icon: Icons.mail_outline_rounded,
                              keyboardType: TextInputType.emailAddress,
                              validator: (v) => (v == null || !v.contains('@')) ? (l.isVi ? 'Email không hợp lệ' : 'Invalid email') : null),
                          const SizedBox(height: 14),
                          _buildField(
                            ctrl: _passwordCtrl, label: l.password, icon: Icons.lock_outline_rounded,
                            obscure: _obscurePass,
                            suffixIcon: IconButton(
                              icon: Icon(_obscurePass ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: Colors.white38, size: 20),
                              onPressed: () => setState(() => _obscurePass = !_obscurePass),
                            ),
                            validator: (v) => (v == null || v.length < 6) ? (l.isVi ? 'Mật khẩu ≥ 6 ký tự' : 'Password must be ≥ 6 chars') : null,
                          ),

                          if (_errorMsg != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: AppTheme.expense.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppTheme.radiusMd), border: Border.all(color: AppTheme.expense.withValues(alpha: 0.3))),
                              child: Row(children: [
                                const Icon(Icons.error_outline_rounded, color: AppTheme.expense, size: 18),
                                const SizedBox(width: 8),
                                Expanded(child: Text(_errorMsg!, style: const TextStyle(fontFamily: 'Montserrat', color: AppTheme.expense, fontSize: 13))),
                              ]),
                            ),
                          ],

                          const SizedBox(height: 22),

                          // Submit
                          GestureDetector(
                            onTap: _isLoading ? null : _submit,
                            child: Container(
                              height: 52,
                              decoration: BoxDecoration(
                                gradient: AppTheme.primaryGradient,
                                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                                boxShadow: [BoxShadow(color: AppTheme.primary.withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, 8))],
                              ),
                              child: Center(
                                child: _isLoading
                                    ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                                    : Text(_isRegister ? l.register : l.login,
                                    style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                              ),
                            ),
                          ),
                        ]),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Google
                    GestureDetector(
                      onTap: _isLoading ? null : _googleSignIn,
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: const Color(0xFF141928),
                          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                        ),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Image.asset('assets/images/google_logo.png', width: 20, height: 20,
                              errorBuilder: (_, __, ___) => const Icon(Icons.g_mobiledata, color: Colors.white, size: 24)),
                          const SizedBox(width: 10),
                          Text(l.continueGoogle, style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.8), fontWeight: FontWeight.w600, fontSize: 14)),
                        ]),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Toggle
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(
                        _isRegister ? l.alreadyHaveAcc : l.noAccount,
                        style: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.4), fontSize: 13),
                      ),
                      GestureDetector(
                        onTap: () => setState(() { _isRegister = !_isRegister; _errorMsg = null; }),
                        child: Text(
                          _isRegister ? l.signInNow : l.signUpNow,
                          style: const TextStyle(fontFamily: 'Montserrat', color: AppTheme.primaryLight, fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 40),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController ctrl,
    required String label,
    required IconData icon,
    bool obscure = false,
    TextInputType? keyboardType,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: ctrl,
      obscureText: obscure,
      keyboardType: keyboardType,
      style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 14),
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontFamily: 'Montserrat', color: Colors.white.withValues(alpha: 0.4), fontSize: 13),
        prefixIcon: Icon(icon, color: Colors.white38, size: 20),
        suffixIcon: suffixIcon,
        filled: true, fillColor: Colors.white.withValues(alpha: 0.05),
        border:        OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.primary, width: 2)),
        errorBorder:   OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.expense)),
        errorStyle:    const TextStyle(fontFamily: 'Montserrat', color: AppTheme.expense, fontSize: 11),
      ),
    );
  }
}