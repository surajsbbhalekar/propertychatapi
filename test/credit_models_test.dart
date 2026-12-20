import 'package:flutter_test/flutter_test.dart';
import 'package:spot365/model/credit_models.dart';

void main() {
  test('credit summary parses numeric values safely', () {
    final summary = CreditSummary.fromJson({'balance': '5', 'lifetime_earned': 8, 'lifetime_spent': '3'});
    expect(summary.balance, 5); expect(summary.lifetimeEarned, 8); expect(summary.lifetimeSpent, 3);
  });

  test('transaction parses and formats positive and negative amounts', () {
    final reward = CreditTransactionItem.fromJson({'id': 1, 'amount': 2, 'type': 'property_reward', 'reason': 'Property approved'});
    final spend = CreditTransactionItem.fromJson({'id': 2, 'amount': -1, 'type': 'spend', 'reason': 'Credits spent'});
    expect(reward.formattedAmount, '+2'); expect(spend.formattedAmount, '-1');
  });
}
