class CreditSummary {
  final int balance;
  final int lifetimeEarned;
  final int lifetimeSpent;

  const CreditSummary({required this.balance, required this.lifetimeEarned, required this.lifetimeSpent});

  factory CreditSummary.fromJson(Map<String, dynamic> json) => CreditSummary(
    balance: _asInt(json['balance']),
    lifetimeEarned: _asInt(json['lifetime_earned']),
    lifetimeSpent: _asInt(json['lifetime_spent']),
  );
}

class CreditTransactionItem {
  final int id;
  final int amount;
  final String type;
  final String reason;
  final String? propertyTitle;
  final DateTime? createdAt;

  const CreditTransactionItem({required this.id, required this.amount, required this.type, required this.reason, this.propertyTitle, this.createdAt});

  factory CreditTransactionItem.fromJson(Map<String, dynamic> json) => CreditTransactionItem(
    id: _asInt(json['id']), amount: _asInt(json['amount']), type: json['type']?.toString() ?? '',
    reason: json['reason']?.toString() ?? '', propertyTitle: (json['property'] as Map?)?['title']?.toString(),
    createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
  );

  String get formattedAmount => amount >= 0 ? '+$amount' : '$amount';
}

int _asInt(dynamic value) => value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;
