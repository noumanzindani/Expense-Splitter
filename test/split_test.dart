import 'package:expense_splitter/domain/split.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('equalShares', () {
    test('splits evenly when divisible', () {
      final shares = equalShares(900, ['a', 'b', 'c']);
      expect(shares, {'a': 300, 'b': 300, 'c': 300});
    });

    test('distributes remainder cents to the first members, summing exactly',
        () {
      final shares = equalShares(1001, ['a', 'b', 'c']);
      expect(shares, {'a': 334, 'b': 334, 'c': 333});
      expect(shares.values.reduce((x, y) => x + y), 1001);
    });

    test('single member gets the whole amount', () {
      expect(equalShares(1234, ['a']), {'a': 1234});
    });
  });

  group('weightedShares', () {
    test('divides in proportion to integer weights', () {
      expect(weightedShares(100, {'a': 1, 'b': 2, 'c': 1}),
          {'a': 25, 'b': 50, 'c': 25});
    });

    test('largest-remainder distribution sums exactly to total', () {
      final shares = weightedShares(100, {'a': 1, 'b': 1, 'c': 1});
      expect(shares.values.reduce((x, y) => x + y), 100);
      // 33,33,34 in some order — the extra cent goes to the largest remainder.
      expect(shares.values.toList()..sort(), [33, 33, 34]);
    });
  });

  group('percentageShares', () {
    test('splits by percentages, summing exactly to total', () {
      final shares = percentageShares(1001, {'a': 50, 'b': 50});
      expect(shares.values.reduce((x, y) => x + y), 1001);
      expect(shares['a'], 501); // extra cent to the first-listed on a tie
      expect(shares['b'], 500);
    });
  });

  group('sharesSumToTotal', () {
    test('true when shares add up to the total', () {
      expect(sharesSumToTotal(1000, [500, 300, 200]), isTrue);
    });
    test('false otherwise', () {
      expect(sharesSumToTotal(1000, [500, 300, 100]), isFalse);
    });
  });
}
