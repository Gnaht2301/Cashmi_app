import 'package:cloud_firestore/cloud_firestore.dart';

class TransactionModel {
  final String id;
  final double amount;
  final String type;
  final String category;
  final String note;
  final DateTime date;
  final String walletId;

  TransactionModel({
    required this.id,
    required this.amount,
    required this.type,
    required this.category,
    required this.note,
    required this.date,
    required this.walletId,
  });

  factory TransactionModel.fromMap(
      Map<String, dynamic> map,
      String documentId,
      ) {
    return TransactionModel(
      id: documentId,
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      type: map['type'] ?? 'expense',
      category: map['category'] ?? 'Khác',
      note: map['note'] ?? '',
      date: (map['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      walletId: map['walletId'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'amount': amount,
      'type': type,
      'category': category,
      'note': note,
      'date': Timestamp.fromDate(date),
      'walletId': walletId,
    };
  }
}