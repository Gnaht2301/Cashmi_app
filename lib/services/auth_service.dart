import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'gold_subscription_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// ==============================
  /// BASIC
  /// ==============================

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  /// ==============================
  /// EMAIL CHECK
  /// ==============================

  Future<bool> isEmailExists(String email) async {
    final methods =
    await _auth.fetchSignInMethodsForEmail(email.trim());
    return methods.isNotEmpty;
  }

  Future<List<String>> getSignInMethods(String email) async {
    return await _auth.fetchSignInMethodsForEmail(email.trim());
  }

  /// ==============================
  /// LOGIN
  /// ==============================
  Future<UserCredential> signIn(String email, String password) async {
    try {
      final emailTrimmed = email.trim();

      // 1. Kiểm tra email tồn tại trong Firestore thay vì dùng fetchSignInMethods
      final userDoc = await _db.collection('users').doc(emailTrimmed).get();

      if (!userDoc.exists) {
        throw Exception("EMAIL_NOT_FOUND");
      }

      // 2. (Tùy chọn) Chặn nếu tài khoản này vốn đăng ký bằng Google
      // Điều này giả định bạn có lưu field authProvider hoặc kiểm tra logic tương ứng
      // if (userDoc.data()?['authProvider'] == 'google.com') {
      //   throw Exception("USE_GOOGLE");
      // }

      final c = await _auth.signInWithEmailAndPassword(
        email: emailTrimmed,
        password: password.trim(),
      );

      await _createUserIfNotExists(c.user!);
      return c;
    } on FirebaseAuthException catch (e) {
      rethrow;
    } catch (e) {
      rethrow;
    }
  }

  /// ==============================
  /// REGISTER
  /// ==============================
  Future<UserCredential> register(String email, String password) async {
    try {
      final emailTrimmed = email.trim();

      // Kiểm tra xem email đã tồn tại trong database chưa
      final userDoc = await _db.collection('users').doc(emailTrimmed).get();

      if (userDoc.exists) {
        throw Exception("EMAIL_ALREADY_EXISTS");
      }

      final c = await _auth.createUserWithEmailAndPassword(
        email: emailTrimmed,
        password: password.trim(),
      );

      await _createUserIfNotExists(c.user!);
      return c;
    } on FirebaseAuthException catch (e) {
      rethrow;
    } catch (e) {
      rethrow;
    }
  }

  /// ==============================
  /// GOOGLE SIGN-IN
  /// ==============================

  Future<UserCredential?> signInWithGoogle() async {
    try {
      final g = await _googleSignIn.signIn();

      if (g == null) {
        throw Exception("USER_CANCELLED");
      }

      final ga = await g.authentication;

      final c = await _auth.signInWithCredential(
        GoogleAuthProvider.credential(
          accessToken: ga.accessToken,
          idToken: ga.idToken,
        ),
      );

      await _createUserIfNotExists(c.user!);

      /// 🔥 update profile mỗi lần login
      await _updateUserProfile(c.user!);

      return c;
    } catch (e) {
      print("Google Sign-In Error: $e");
      rethrow;
    }
  }

  /// ==============================
  /// USER INIT
  /// ==============================

  Future<void> _createUserIfNotExists(User user) async {
    final email = user.email;
    if (email == null || email.isEmpty) return;

    final ref = _db.collection('users').doc(email);
    final snap = await ref.get();

    if (snap.exists) return;

    await ref.set({
      'name': user.displayName ?? '',
      'email': email,
      'photoUrl': user.photoURL ?? '',
      'createdAt': FieldValue.serverTimestamp(),
      'rank': 'standard',
      'isGold': false,
      'savingsStreak': 0,
      'lastSavedDate': null,
      'theme': 'default',
      'themeDark': false,
    });

    await _createDefaultCategories(email);
  }

  /// 🔥 Update name + avatar (Google login)
  Future<void> _updateUserProfile(User user) async {
    final email = user.email;
    if (email == null) return;

    await _db.collection('users').doc(email).update({
      'name': user.displayName ?? '',
      'photoUrl': user.photoURL ?? '',
    });
  }

  /// ==============================
  /// DEFAULT DATA
  /// ==============================

  Future<void> _createDefaultCategories(String email) async {
    final ref =
    _db.collection('users').doc(email).collection('categories');

    final batch = _db.batch();

    final cats = [
      {'id': 'an_uong', 'name': 'Ăn uống', 'icon': 'restaurant', 'type': 'expense', 'order': 1},
      {'id': 'di_chuyen', 'name': 'Di chuyển', 'icon': 'directions_car', 'type': 'expense', 'order': 2},
      {'id': 'mua_sam', 'name': 'Mua sắm', 'icon': 'shopping_bag', 'type': 'expense', 'order': 3},
      {'id': 'hoa_don', 'name': 'Hóa đơn', 'icon': 'receipt_long', 'type': 'expense', 'order': 4},
      {'id': 'giai_tri', 'name': 'Giải trí', 'icon': 'sports_esports', 'type': 'expense', 'order': 5},
      {'id': 'suc_khoe', 'name': 'Sức khỏe', 'icon': 'favorite', 'type': 'expense', 'order': 6},
      {'id': 'giao_duc', 'name': 'Giáo dục', 'icon': 'school', 'type': 'expense', 'order': 7},
      {'id': 'tiet_kiem', 'name': 'Tiết kiệm', 'icon': 'savings', 'type': 'expense', 'order': 8},
      {'id': 'dau_tu', 'name': 'Đầu tư', 'icon': 'trending_up', 'type': 'expense', 'order': 9},
      {'id': 'du_phong', 'name': 'Dự phòng', 'icon': 'health_and_safety', 'type': 'expense', 'order': 10},
      {'id': 'thu_nhap', 'name': 'Thu nhập', 'icon': 'payments', 'type': 'income', 'order': 1},
    ];

    for (final cat in cats) {
      final id = cat['id'] as String;

      batch.set(
        ref.doc(id),
        {
          ...{...cat}..remove('id'),
          'budget': 0.0,
          'isDefault': true,
          'createdAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: false),
      );
    }

    await batch.commit();
  }

  /// ==============================
  /// LOGOUT
  /// ==============================

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
  }

  /// ==============================
  /// GOLD SYNC
  /// ==============================

  Future<bool> syncGoldFromRank() async {
    final status =
    await GoldSubscriptionService.checkAndSyncGold();
    return status == GoldStatus.gold ||
        status == GoldStatus.expiringSoon;
  }
}