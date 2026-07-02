import 'package:drift/native.dart';
import 'package:expense_splitter/data/db/database.dart';
import 'package:expense_splitter/data/repositories/expense_repository.dart';
import 'package:expense_splitter/data/repositories/group_repository.dart';
import 'package:expense_splitter/data/repositories/settlement_repository.dart';
import 'package:expense_splitter/domain/balances.dart';
import 'package:expense_splitter/domain/debt_simplifier.dart';
import 'package:flutter_test/flutter_test.dart';

/// Exercises the real Drift stack (in-memory SQLite) through the repositories,
/// then folds the persisted rows through the pure domain functions — the same
/// path the app's providers take, minus the widget layer.
void main() {
  late AppDatabase db;
  late GroupRepository groups;
  late ExpenseRepository expenses;
  late SettlementRepository settlements;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    groups = GroupRepository(db);
    expenses = ExpenseRepository(db);
    settlements = SettlementRepository(db);
  });

  tearDown(() => db.close());

  /// Reads the current net balance keyed by member id, straight from the DB.
  Future<Map<String, int>> readNetBalances(String groupId) async {
    final expenseRows = await expenses.watchExpenses(groupId).first;
    final splitRows = await expenses.watchSplitsForGroup(groupId).first;
    final settlementRows = await settlements.watchSettlements(groupId).first;
    return computeNetBalances(
      expenses: expenseRows
          .map((e) => (payerId: e.paidByMemberId, amountMinor: e.amountMinor)),
      splits:
          splitRows.map((s) => (memberId: s.memberId, shareMinor: s.shareMinor)),
      settlements: settlementRows.map(
        (s) => (fromId: s.fromMemberId, toId: s.toMemberId, amountMinor: s.amountMinor),
      ),
    );
  }

  test('creates a group with its members', () async {
    final groupId = await groups.createGroup(
      name: 'Trip',
      currencyCode: 'USD',
      memberNames: ['Alice', 'Bob', 'Carol'],
    );

    final persisted = await groups.watchGroups().first;
    expect(persisted, hasLength(1));
    expect(persisted.single.name, 'Trip');
    expect(persisted.single.currencyCode, 'USD');

    final members = await groups.getMembers(groupId);
    expect(members.map((m) => m.name), containsAll(['Alice', 'Bob', 'Carol']));
  });

  test('an equal-split expense produces the expected balances and settle-up',
      () async {
    final groupId = await groups.createGroup(
      name: 'Trip',
      currencyCode: 'USD',
      memberNames: ['Alice', 'Bob', 'Carol'],
    );
    final byName = {
      for (final m in await groups.getMembers(groupId)) m.name: m.id,
    };

    // Alice pays $30.00, split equally three ways ($10.00 each).
    await expenses.addExpense(
      groupId: groupId,
      description: 'Dinner',
      amountMinor: 3000,
      currencyCode: 'USD',
      paidByMemberId: byName['Alice']!,
      date: DateTime(2026, 7, 1),
      shares: {
        byName['Alice']!: 1000,
        byName['Bob']!: 1000,
        byName['Carol']!: 1000,
      },
    );

    expect(await expenses.watchExpenses(groupId).first, hasLength(1));
    expect(await expenses.watchSplitsForGroup(groupId).first, hasLength(3));

    final net = await readNetBalances(groupId);
    expect(net[byName['Alice']!], 2000); // paid 3000, owes 1000
    expect(net[byName['Bob']!], -1000);
    expect(net[byName['Carol']!], -1000);

    final suggestions = simplifyDebts(net);
    // Both debtors owe Alice $10.00 each.
    expect(suggestions, hasLength(2));
    expect(
      suggestions.every((s) => s.toId == byName['Alice']! && s.amountMinor == 1000),
      isTrue,
    );
  });

  test('recording a settlement moves the balances toward zero', () async {
    final groupId = await groups.createGroup(
      name: 'Trip',
      currencyCode: 'USD',
      memberNames: ['Alice', 'Bob', 'Carol'],
    );
    final byName = {
      for (final m in await groups.getMembers(groupId)) m.name: m.id,
    };
    await expenses.addExpense(
      groupId: groupId,
      description: 'Dinner',
      amountMinor: 3000,
      currencyCode: 'USD',
      paidByMemberId: byName['Alice']!,
      date: DateTime(2026, 7, 1),
      shares: {
        byName['Alice']!: 1000,
        byName['Bob']!: 1000,
        byName['Carol']!: 1000,
      },
    );

    // Bob pays Alice back his $10.00.
    await settlements.addSettlement(
      groupId: groupId,
      fromMemberId: byName['Bob']!,
      toMemberId: byName['Alice']!,
      amountMinor: 1000,
      date: DateTime(2026, 7, 2),
    );

    final net = await readNetBalances(groupId);
    expect(net[byName['Alice']!], 1000); // only Carol still owes her
    expect(net[byName['Bob']!], 0); // squared up
    expect(net[byName['Carol']!], -1000);
  });

  test('rejects an expense whose splits do not sum to the total', () async {
    final groupId = await groups.createGroup(
      name: 'Trip',
      currencyCode: 'USD',
      memberNames: ['Alice', 'Bob'],
    );
    final byName = {
      for (final m in await groups.getMembers(groupId)) m.name: m.id,
    };

    expect(
      () => expenses.addExpense(
        groupId: groupId,
        description: 'Oops',
        amountMinor: 1000,
        currencyCode: 'USD',
        paidByMemberId: byName['Alice']!,
        date: DateTime(2026, 7, 1),
        shares: {byName['Alice']!: 400, byName['Bob']!: 400}, // sums to 800
      ),
      throwsArgumentError,
    );

    // Nothing should have been persisted.
    expect(await expenses.watchExpenses(groupId).first, isEmpty);
  });
}
