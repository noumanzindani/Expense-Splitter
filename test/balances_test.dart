import 'package:expense_splitter/domain/balances.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('computeNetBalances', () {
    test('payer is credited their outlay minus their own share', () {
      // A paid 900, split equally 300 each among A, B, C.
      final net = computeNetBalances(
        expenses: [(payerId: 'a', amountMinor: 900)],
        splits: [
          (memberId: 'a', shareMinor: 300),
          (memberId: 'b', shareMinor: 300),
          (memberId: 'c', shareMinor: 300),
        ],
        settlements: const [],
      );
      expect(net, {'a': 600, 'b': -300, 'c': -300});
    });

    test('a settlement moves the debtor toward zero and the creditor down', () {
      final net = computeNetBalances(
        expenses: [(payerId: 'a', amountMinor: 900)],
        splits: [
          (memberId: 'a', shareMinor: 300),
          (memberId: 'b', shareMinor: 300),
          (memberId: 'c', shareMinor: 300),
        ],
        settlements: [(fromId: 'b', toId: 'a', amountMinor: 300)],
      );
      expect(net['a'], 300);
      expect(net['b'], 0);
      expect(net['c'], -300);
    });

    test('all balances sum to zero', () {
      final net = computeNetBalances(
        expenses: [
          (payerId: 'a', amountMinor: 1000),
          (payerId: 'b', amountMinor: 500),
        ],
        splits: [
          (memberId: 'a', shareMinor: 500),
          (memberId: 'b', shareMinor: 500),
          (memberId: 'a', shareMinor: 250),
          (memberId: 'b', shareMinor: 250),
        ],
        settlements: const [],
      );
      expect(net.values.reduce((x, y) => x + y), 0);
    });
  });
}
