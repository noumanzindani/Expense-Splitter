import 'package:expense_splitter/data/db/database.dart';
import 'package:expense_splitter/features/insights/insights_summary.dart';
import 'package:flutter_test/flutter_test.dart';

Expense _expense({
  required int amountMinor,
  String? category,
  required DateTime date,
}) {
  return Expense(
    id: 'e-$amountMinor-${date.millisecondsSinceEpoch}',
    groupId: 'g',
    description: 'x',
    amountMinor: amountMinor,
    currencyCode: 'USD',
    paidByMemberId: 'm',
    category: category,
    date: date,
    createdAt: date,
  );
}

void main() {
  test('aggregates category totals, count, total and timeframe', () {
    final summary = buildInsightsSummary(
      [
        _expense(amountMinor: 3000, category: 'Food & Drink', date: DateTime(2026, 6, 1)),
        _expense(amountMinor: 2000, category: 'Food & Drink', date: DateTime(2026, 6, 3)),
        _expense(amountMinor: 5000, category: 'Transport', date: DateTime(2026, 6, 10)),
      ],
      'USD',
    );

    expect(summary['currency'], 'USD');
    expect(summary['expense_count'], 3);
    expect(summary['total_spent'], '100.00');
    expect(summary['category_totals'], {
      'Food & Drink': '50.00',
      'Transport': '50.00',
    });
    expect(summary['from'], '2026-06-01');
    expect(summary['to'], '2026-06-10');
  });

  test('null category rolls up under Uncategorized', () {
    final summary = buildInsightsSummary(
      [_expense(amountMinor: 1000, category: null, date: DateTime(2026, 6, 1))],
      'USD',
    );

    expect((summary['category_totals'] as Map)['Uncategorized'], '10.00');
  });

  test('empty group yields zeroed aggregates and no timeframe', () {
    final summary = buildInsightsSummary(const [], 'USD');

    expect(summary['expense_count'], 0);
    expect(summary['total_spent'], '0.00');
    expect(summary['category_totals'], isEmpty);
    expect(summary.containsKey('from'), isFalse);
    expect(summary.containsKey('to'), isFalse);
  });
}
