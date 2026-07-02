import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/balances.dart';
import '../../domain/debt_simplifier.dart';
import '../db/database.dart';
import '../db/database_provider.dart';
import 'expense_repository.dart';
import 'group_repository.dart';
import 'settlement_repository.dart';

// --- Repositories ---------------------------------------------------------

final groupRepositoryProvider = Provider<GroupRepository>(
  (ref) => GroupRepository(ref.watch(databaseProvider)),
);

final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) => ExpenseRepository(ref.watch(databaseProvider)),
);

final settlementRepositoryProvider = Provider<SettlementRepository>(
  (ref) => SettlementRepository(ref.watch(databaseProvider)),
);

// --- Reactive reads -------------------------------------------------------

final groupsProvider = StreamProvider<List<Group>>(
  (ref) => ref.watch(groupRepositoryProvider).watchGroups(),
);

final groupProvider = StreamProvider.family<Group?, String>(
  (ref, groupId) => ref.watch(groupRepositoryProvider).watchGroup(groupId),
);

final groupMembersProvider = StreamProvider.family<List<Member>, String>(
  (ref, groupId) => ref.watch(groupRepositoryProvider).watchMembers(groupId),
);

/// Convenience: memberId -> member name, for labeling expenses and balances.
final memberNamesProvider = Provider.family<Map<String, String>, String>(
  (ref, groupId) {
    final members =
        ref.watch(groupMembersProvider(groupId)).asData?.value ?? [];
    return {for (final m in members) m.id: m.name};
  },
);

final groupExpensesProvider = StreamProvider.family<List<Expense>, String>(
  (ref, groupId) => ref.watch(expenseRepositoryProvider).watchExpenses(groupId),
);

final groupSplitsProvider = StreamProvider.family<List<ExpenseSplit>, String>(
  (ref, groupId) =>
      ref.watch(expenseRepositoryProvider).watchSplitsForGroup(groupId),
);

final groupSettlementsProvider =
    StreamProvider.family<List<Settlement>, String>(
  (ref, groupId) =>
      ref.watch(settlementRepositoryProvider).watchSettlements(groupId),
);

// --- Derived domain state -------------------------------------------------

/// Net balance per member, recomputed whenever expenses, splits or settlements
/// change. Positive = owed money, negative = owes money.
final netBalancesProvider =
    Provider.family<AsyncValue<Map<String, int>>, String>((ref, groupId) {
  final expenses = ref.watch(groupExpensesProvider(groupId));
  final splits = ref.watch(groupSplitsProvider(groupId));
  final settlements = ref.watch(groupSettlementsProvider(groupId));

  final error = expenses.error ?? splits.error ?? settlements.error;
  if (error != null) return AsyncError(error, StackTrace.current);
  if (!expenses.hasValue || !splits.hasValue || !settlements.hasValue) {
    return const AsyncLoading();
  }

  final net = computeNetBalances(
    expenses: expenses.value!
        .map((e) => (payerId: e.paidByMemberId, amountMinor: e.amountMinor)),
    splits: splits.value!
        .map((s) => (memberId: s.memberId, shareMinor: s.shareMinor)),
    settlements: settlements.value!.map(
      (s) => (fromId: s.fromMemberId, toId: s.toMemberId, amountMinor: s.amountMinor),
    ),
  );
  return AsyncData(net);
});

/// The minimal set of payments that settles the group up.
final settleUpProvider =
    Provider.family<AsyncValue<List<SettlementSuggestion>>, String>(
  (ref, groupId) =>
      ref.watch(netBalancesProvider(groupId)).whenData(simplifyDebts),
);
