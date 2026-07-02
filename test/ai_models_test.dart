import 'package:expense_splitter/data/remote/ai_models.dart';
import 'package:expense_splitter/domain/split.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ParsedExpense.fromJson', () {
    test('maps a full payload including split type', () {
      final p = ParsedExpense.fromJson({
        'description': 'Dinner',
        'total': '42.50',
        'currency': 'USD',
        'paid_by': 'Alice',
        'participants': ['Alice', 'Bob'],
        'split_type': 'percentage',
        'category': 'Food & Drink',
        'date': '2026-07-01',
      });

      expect(p.description, 'Dinner');
      expect(p.total, '42.50');
      expect(p.paidBy, 'Alice');
      expect(p.participants, ['Alice', 'Bob']);
      expect(p.splitType, SplitType.percentage);
      expect(p.date, DateTime(2026, 7, 1));
    });

    test('tolerates nulls and unknown split type (defaults to equal)', () {
      final p = ParsedExpense.fromJson({
        'description': 'Coffee',
        'total': null,
        'currency': 'USD',
        'paid_by': null,
        'participants': <dynamic>[],
        'split_type': 'nonsense',
        'category': 'Food & Drink',
        'date': null,
      });

      expect(p.total, isNull);
      expect(p.paidBy, isNull);
      expect(p.participants, isEmpty);
      expect(p.splitType, SplitType.equal);
      expect(p.date, isNull);
    });
  });

  group('ReceiptScan.fromJson', () {
    test('parses merchant, total, and line items', () {
      final r = ReceiptScan.fromJson({
        'merchant': 'Cafe Roma',
        'purchased_at': '2026-06-30',
        'currency': 'EUR',
        'total': '18.00',
        'category': 'Food & Drink',
        'line_items': [
          {'description': 'Latte', 'amount': '4.00'},
          {'description': 'Panino', 'amount': '14.00'},
        ],
      });

      expect(r.merchant, 'Cafe Roma');
      expect(r.purchasedAt, DateTime(2026, 6, 30));
      expect(r.currency, 'EUR');
      expect(r.total, '18.00');
      expect(r.lineItems, hasLength(2));
      expect(r.lineItems.first.description, 'Latte');
    });

    test('falls back to Other and empty items when fields are missing', () {
      final r = ReceiptScan.fromJson({'merchant': null});
      expect(r.category, 'Other');
      expect(r.lineItems, isEmpty);
      expect(r.total, isNull);
    });
  });

  group('SpendingInsights.fromJson', () {
    test('parses summary and tips', () {
      final i = SpendingInsights.fromJson({
        'summary': 'You spent the most on travel.',
        'tips': ['Settle up weekly', 'Set a budget'],
      });
      expect(i.summary, contains('travel'));
      expect(i.tips, hasLength(2));
    });
  });
}
