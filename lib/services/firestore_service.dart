import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/savings_goal.dart';
import '../models/transaction_model.dart';
import '../models/wallet_model.dart';

class FirestoreService {
  final _db   = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  // ── Document ID = email (không dùng uid) ─────────────────
  String? get _email => _auth.currentUser?.email;

  DocumentReference get _userDoc {
    final email = _email;
    if (email == null || email.isEmpty) throw Exception('Chưa đăng nhập');
    return _db.collection('users').doc(email);
  }

  CollectionReference _sub(String col) => _userDoc.collection(col);

  // ── Create default categories (fixed doc ID, no duplicate) ─
  // ⚠️ FIX: dùng ID cố định (an_uong, di_chuyen...) thay vì doc() auto-id
  Future<void> createDefaultCategoriesIfNeeded() async {
    final email = _email;
    if (email == null) return;

    // Kiểm tra xem đã có category 'an_uong' chưa (indicator đã tạo)
    final check = await _sub('categories').doc('an_uong').get();
    if (check.exists) return; // đã có → bỏ qua

    final cats = [
      {'id':'an_uong',   'name':'Ăn uống',   'icon':'restaurant',     'type':'expense','budget':0.0,'order':1,'isDefault':true},
      {'id':'di_chuyen', 'name':'Di chuyển',  'icon':'directions_car', 'type':'expense','budget':0.0,'order':2,'isDefault':true},
      {'id':'mua_sam',   'name':'Mua sắm',    'icon':'shopping_bag',   'type':'expense','budget':0.0,'order':3,'isDefault':true},
      {'id':'hoa_don',   'name':'Hóa đơn',    'icon':'receipt_long',   'type':'expense','budget':0.0,'order':4,'isDefault':true},
      {'id':'giai_tri',  'name':'Giải trí',   'icon':'sports_esports', 'type':'expense','budget':0.0,'order':5,'isDefault':true},
      {'id':'suc_khoe',  'name':'Sức khỏe',   'icon':'favorite',       'type':'expense','budget':0.0,'order':6,'isDefault':true},
      {'id':'giao_duc',  'name':'Giáo dục',   'icon':'school',         'type':'expense','budget':0.0,'order':7,'isDefault':true},
      {'id':'tiet_kiem', 'name':'Tiết kiệm',  'icon':'savings',        'type':'expense','budget':0.0,'order':8,'isDefault':true},
      {'id':'dau_tu',    'name':'Đầu tư',     'icon':'trending_up',    'type':'expense','budget':0.0,'order':9,'isDefault':true},
      {'id':'du_phong',  'name':'Dự phòng',   'icon':'health_and_safety','type':'expense','budget':0.0,'order':10,'isDefault':true},
      {'id':'thu_nhap',  'name':'Thu nhập',   'icon':'payments',       'type':'income', 'budget':0.0,'order':1,'isDefault':true},
    ];

    final batch = _db.batch();
    for (final cat in cats) {
      final id = cat['id'] as String;
      batch.set(_sub('categories').doc(id), {
        ...{...cat}..remove('id'),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: false));
    }
    await batch.commit();
  }

  // ── Transactions ──────────────────────────────────────────
  Stream<QuerySnapshot> transactionStream() =>
      _sub('transactions').orderBy('date', descending: true).snapshots();

  Future<void> addTransaction({
    required double amount,
    required String type,
    required String category,
    required String note,
    required String walletId,
    required String walletType,
  }) async {
    final walletRef = _sub('wallets').doc(walletId);
    await _db.runTransaction((txn) async {
      final wSnap  = await txn.get(walletRef);
      final wName  = wSnap['name'] as String;
      final curBal = (wSnap['balance'] as num).toDouble();
      final newBal = type == 'income' ? curBal + amount : curBal - amount;
      txn.update(walletRef, {'balance': newBal});
      txn.set(_sub('transactions').doc(), {
        'amount': amount, 'type': type, 'category': category,
        'note': note, 'walletId': walletId, 'walletType': walletType,
        'walletName': wName, 'date': Timestamp.now(),
      });
    });
  }

  Future<void> updateTransaction({required String docId, required double amount, required String type, required String category, required String note}) async {
    await _sub('transactions').doc(docId).update({'amount': amount, 'type': type, 'category': category, 'note': note});
  }

  Future<void> deleteTransaction(String docId) async => _sub('transactions').doc(docId).delete();

  // ── Categories ────────────────────────────────────────────
  Stream<QuerySnapshot> categoryStream({String type = 'expense'}) =>
      _sub('categories').where('type', isEqualTo: type).orderBy('order').snapshots();

  Future<void> addCategory(String name, double budget, {String type = 'expense'}) async {
    await _sub('categories').add({
      'name': name, 'budget': budget, 'type': type,
      'icon': 'category', 'isDefault': false, 'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateCategory({required String docId, required String name, required double budget}) async {
    await _sub('categories').doc(docId).update({'name': name, 'budget': budget});
  }

  Future<void> deleteCategory(String docId) async {
    final doc = await _sub('categories').doc(docId).get();
    if (doc.data() != null && (doc.data() as Map)['isDefault'] == true) {
      throw Exception('Không thể xóa danh mục mặc định');
    }
    await doc.reference.delete();
  }

  // ── Filtered transactions ─────────────────────────────────
  Stream<List<TransactionModel>> getFilteredTransactions({
    DateTime? startDate, DateTime? endDate,
    String? category, String? type, String? searchQuery,
  }) {
    Query query = _sub('transactions');
    if (startDate != null) query = query.where('date', isGreaterThanOrEqualTo: startDate);
    if (endDate   != null) query = query.where('date', isLessThanOrEqualTo: endDate);
    if (category  != null && category.isNotEmpty) query = query.where('category', isEqualTo: category);
    if (type      != null && type.isNotEmpty)     query = query.where('type', isEqualTo: type);
    return query.snapshots().map((snap) {
      var list = snap.docs.map((d) => TransactionModel.fromMap(d.data() as Map<String, dynamic>, d.id)).toList();
      if (searchQuery != null && searchQuery.isNotEmpty) {
        list = list.where((t) => t.note.toLowerCase().contains(searchQuery.toLowerCase())).toList();
      }
      return list;
    });
  }

  // ── Savings goals ─────────────────────────────────────────
  Stream<List<SavingsGoal>> getGoals() =>
      _sub('goals').orderBy('createdAt', descending: true).snapshots()
          .map((s) => s.docs.map((d) => SavingsGoal.fromFirestore(d)).toList());

  Future<void> addGoal({required String name, required double target, required DateTime deadline}) async {
    await _sub('goals').add({'title': name, 'targetAmount': target, 'currentAmount': 0.0,
      'deadline': Timestamp.fromDate(deadline), 'createdAt': Timestamp.now()});
  }

  Future<void> updateGoalProgress(String goalId, double amount) async {
    final ref  = _sub('goals').doc(goalId);
    final snap = await ref.get();
    final cur  = ((snap.data() as Map)['currentAmount'] as num).toDouble();
    await ref.update({'currentAmount': cur + amount});
  }

  Future<void> deleteGoal(String goalId) async => _sub('goals').doc(goalId).delete();

  // ── Wallets ───────────────────────────────────────────────
  Stream<List<Wallet>> walletStream() =>
      _sub('wallets').snapshots()
          .map((s) => s.docs.map((d) => Wallet.fromMap(d.data() as Map<String, dynamic>, d.id)).toList());

  Future<void> addWallet({required String name, required double balance, String type = 'cash'}) async {
    await _sub('wallets').add({'name': name, 'balance': balance, 'type': type,
      'color': 0xFF4A6CF7, 'icon': 'account_balance_wallet', 'createdAt': Timestamp.now()});
  }

  Future<void> createDefaultWalletIfNeeded() async {
    final snap = await _sub('wallets').limit(1).get();
    if (snap.docs.isEmpty) {
      await _sub('wallets').add({'name': 'Ví tiền mặt', 'balance': 0.0, 'type': 'cash',
        'color': 0xFF4A6CF7, 'icon': 'account_balance_wallet',
        'createdAt': FieldValue.serverTimestamp()});
    }
  }

  // ── Counts ────────────────────────────────────────────────
  Stream<int> transactionCount() => _sub('transactions').snapshots().map((s) => s.docs.length);
  Stream<int> walletCount()      => _sub('wallets').snapshots().map((s) => s.docs.length);
  Stream<int> goalCount()        => _sub('goals').snapshots().map((s) => s.docs.length);
}