import 'package:cloud_firestore/cloud_firestore.dart';

class Wallet {
  final String id;
  final String name;
  final double balance;
  final String type;
  final int color;
  final String icon;

  Wallet({
    required this.id,
    required this.name,
    required this.balance,
    required this.type,
    required this.color,
    required this.icon,
  });

  factory Wallet.fromMap(Map<String, dynamic> map, String docId) {
    return Wallet(
      id: docId,
      name: map['name'] ?? '',
      balance: (map['balance'] as num?)?.toDouble() ?? 0,
      type: map['type'] ?? 'cash',
      color: map['color'] ?? 0xFF4A6CF7,
      icon: map['icon'] ?? 'account_balance_wallet',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'balance': balance,
      'type': type,
      'color': color,
      'icon': icon,
      'createdAt': Timestamp.now(),
    };
  }
}