/// user_ref.dart
/// Helper tập trung: lấy DocumentReference users/{email}
/// Import file này trong mọi screen thay vì dùng uid trực tiếp.
library user_ref;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Email user hiện tại (null nếu chưa đăng nhập)
String? get currentUserEmail => FirebaseAuth.instance.currentUser?.email;

/// DocumentReference → users/{email}
DocumentReference userDoc() {
  final email = currentUserEmail;
  if (email == null || email.isEmpty) throw Exception('Chưa đăng nhập');
  return FirebaseFirestore.instance.collection('users').doc(email);
}

/// Sub-collection reference → users/{email}/{col}
CollectionReference userSub(String col) => userDoc().collection(col);