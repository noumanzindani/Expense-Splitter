import 'package:expense_splitter/domain/debt_simplifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('simplifyDebts', () {
    test('returns nothing when everyone is settled', () {
      expect(simplifyDebts({'a': 0, 'b': 0}), isEmpty);
      expect(simplifyDebts(const {}), isEmpty);
    });

    test('single debtor pays single creditor the full amount', () {
      expect(
        simplifyDebts({'a': -500, 'b': 500}),
        [const SettlementSuggestion(fromId: 'a', toId: 'b', amountMinor: 500)],
      );
    });

    test('two debtors each pay the single creditor', () {
      final result = simplifyDebts({'a': 600, 'b': -300, 'c': -300});
      expect(result, [
        const SettlementSuggestion(fromId: 'b', toId: 'a', amountMinor: 300),
        const SettlementSuggestion(fromId: 'c', toId: 'a', amountMinor: 300),
      ]);
    });

    test('collapses a debt cycle into the minimum number of transfers', () {
      // Raw: a owes b, b owes c, c owes a — but nets reduce to one transfer.
      final result = simplifyDebts({'a': -10, 'b': 0, 'c': 10});
      expect(result,
          [const SettlementSuggestion(fromId: 'a', toId: 'c', amountMinor: 10)]);
    });

    test('every suggested transfer is positive and books balance out', () {
      final result = simplifyDebts({'a': -700, 'b': -300, 'c': 1000});
      expect(result.every((s) => s.amountMinor > 0), isTrue);
      expect(result.length, lessThanOrEqualTo(2));
      final received =
          result.fold<int>(0, (sum, s) => sum + s.amountMinor);
      expect(received, 1000);
    });
  });
}
