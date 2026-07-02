import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/split.dart';
import '../db/database.dart';

/// Reads and writes expenses and their per-member splits.
class ExpenseRepository {
  ExpenseRepository(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  Stream<List<Expense>> watchExpenses(String groupId) {
    return (_db.select(_db.expenses)
          ..where((t) => t.groupId.equals(groupId))
          ..orderBy([(t) => OrderingTerm.desc(t.date)]))
        .watch();
  }

  /// All splits belonging to any expense in [groupId] (via a join on the parent
  /// expense). Used to compute balances.
  Stream<List<ExpenseSplit>> watchSplitsForGroup(String groupId) {
    final query = _db.select(_db.expenseSplits).join([
      innerJoin(
        _db.expenses,
        _db.expenses.id.equalsExp(_db.expenseSplits.expenseId),
      ),
    ])
      ..where(_db.expenses.groupId.equals(groupId));
    return query
        .watch()
        .map((rows) => rows.map((r) => r.readTable(_db.expenseSplits)).toList());
  }

  /// Inserts an expense and its splits atomically. [shares] maps memberId to
  /// that member's share in minor units and must sum to [amountMinor].
  Future<void> addExpense({
    required String groupId,
    required String description,
    required int amountMinor,
    required String currencyCode,
    required String paidByMemberId,
    String? category,
    required DateTime date,
    required Map<String, int> shares,
  }) async {
    if (!sharesSumToTotal(amountMinor, shares.values)) {
      throw ArgumentError(
          'Splits (${shares.values.fold<int>(0, (a, b) => a + b)}) must sum to '
          'the expense total ($amountMinor).');
    }
    final expenseId = _uuid.v4();
    await _db.transaction(() async {
      await _db.into(_db.expenses).insert(ExpensesCompanion.insert(
            id: expenseId,
            groupId: groupId,
            description: description,
            amountMinor: amountMinor,
            currencyCode: currencyCode,
            paidByMemberId: paidByMemberId,
            category: Value(category),
            date: date,
            createdAt: DateTime.now(),
          ));
      for (final entry in shares.entries) {
        await _db.into(_db.expenseSplits).insert(ExpenseSplitsCompanion.insert(
              id: _uuid.v4(),
              expenseId: expenseId,
              memberId: entry.key,
              shareMinor: entry.value,
            ));
      }
    });
  }

  Future<void> deleteExpense(String expenseId) {
    // Cascades to the expense's splits via FK.
    return (_db.delete(_db.expenses)..where((t) => t.id.equals(expenseId)))
        .go();
  }
}
