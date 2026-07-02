import 'package:drift/native.dart';
import 'package:expense_splitter/data/db/database.dart';
import 'package:expense_splitter/data/repositories/expense_repository.dart';
import 'package:expense_splitter/data/repositories/group_repository.dart';
import 'package:expense_splitter/data/repositories/settlement_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('wipeAllData erases every table', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final groups = GroupRepository(db);
    final expenses = ExpenseRepository(db);
    final settlements = SettlementRepository(db);

    final groupId = await groups.createGroup(
      name: 'Trip',
      currencyCode: 'USD',
      memberNames: ['Alice', 'Bob'],
    );
    final byName = {for (final m in await groups.getMembers(groupId)) m.name: m.id};
    await expenses.addExpense(
      groupId: groupId,
      description: 'Dinner',
      amountMinor: 2000,
      currencyCode: 'USD',
      paidByMemberId: byName['Alice']!,
      date: DateTime(2026, 7, 1),
      shares: {byName['Alice']!: 1000, byName['Bob']!: 1000},
    );
    await settlements.addSettlement(
      groupId: groupId,
      fromMemberId: byName['Bob']!,
      toMemberId: byName['Alice']!,
      amountMinor: 1000,
      date: DateTime(2026, 7, 2),
    );

    // Sanity: data exists.
    expect(await groups.watchGroups().first, isNotEmpty);

    await db.wipeAllData();

    expect(await groups.watchGroups().first, isEmpty);
    expect(await groups.getMembers(groupId), isEmpty);
    expect(await expenses.watchExpenses(groupId).first, isEmpty);
    expect(await expenses.watchSplitsForGroup(groupId).first, isEmpty);
    expect(await settlements.watchSettlements(groupId).first, isEmpty);
  });
}
