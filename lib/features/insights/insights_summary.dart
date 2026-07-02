import '../../core/money.dart';
import '../../data/db/database.dart';

/// Builds the anonymized summary sent to the insights endpoint. Deliberately
/// contains NO member names and NO per-transaction detail — only aggregates
/// (category totals, count, timeframe) — so nothing identifying leaves the
/// device. Amounts are decimal strings in the group's currency.
Map<String, dynamic> buildInsightsSummary(
  List<Expense> expenses,
  String currency,
) {
  final byCategory = <String, int>{};
  var totalMinor = 0;
  DateTime? earliest;
  DateTime? latest;

  for (final e in expenses) {
    totalMinor += e.amountMinor;
    final category = e.category ?? 'Uncategorized';
    byCategory[category] = (byCategory[category] ?? 0) + e.amountMinor;
    if (earliest == null || e.date.isBefore(earliest)) earliest = e.date;
    if (latest == null || e.date.isAfter(latest)) latest = e.date;
  }

  return {
    'currency': currency,
    'expense_count': expenses.length,
    'total_spent': Money.editString(totalMinor, currency),
    'category_totals': {
      for (final entry in byCategory.entries)
        entry.key: Money.editString(entry.value, currency),
    },
    if (earliest != null) 'from': _isoDate(earliest),
    if (latest != null) 'to': _isoDate(latest),
  };
}

String _isoDate(DateTime d) => d.toIso8601String().split('T').first;
