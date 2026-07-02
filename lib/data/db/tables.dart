import 'package:drift/drift.dart';

/// A shared expense group (a trip, a household, etc.). Currency is fixed per
/// group so all balances within it are directly comparable.
class Groups extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get currencyCode => text().withLength(min: 3, max: 3)();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A person within a group. These are local labels only — the app has no user
/// accounts, so a member is just a name attached to a group.
class Members extends Table {
  TextColumn get id => text()();
  TextColumn get groupId =>
      text().references(Groups, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text().withLength(min: 1, max: 100)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A single expense: who paid, how much (in minor units), and metadata. How it
/// divides across members lives in [ExpenseSplits].
class Expenses extends Table {
  TextColumn get id => text()();
  TextColumn get groupId =>
      text().references(Groups, #id, onDelete: KeyAction.cascade)();
  TextColumn get description => text().withLength(min: 1, max: 200)();
  IntColumn get amountMinor => integer()();
  TextColumn get currencyCode => text().withLength(min: 3, max: 3)();
  TextColumn get paidByMemberId => text().references(Members, #id)();
  TextColumn get category => text().nullable()();
  DateTimeColumn get date => dateTime()();
  TextColumn get receiptImagePath => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// One member's share of one expense (in minor units). The shares for an
/// expense must sum to the expense's [Expenses.amountMinor] — enforced in the
/// domain layer before persistence.
class ExpenseSplits extends Table {
  TextColumn get id => text()();
  TextColumn get expenseId =>
      text().references(Expenses, #id, onDelete: KeyAction.cascade)();
  TextColumn get memberId => text().references(Members, #id)();
  IntColumn get shareMinor => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A recorded real-world payment from one member to another to settle debt.
class Settlements extends Table {
  TextColumn get id => text()();
  TextColumn get groupId =>
      text().references(Groups, #id, onDelete: KeyAction.cascade)();
  @ReferenceName('settlementsPaid')
  TextColumn get fromMemberId => text().references(Members, #id)();
  @ReferenceName('settlementsReceived')
  TextColumn get toMemberId => text().references(Members, #id)();
  IntColumn get amountMinor => integer()();
  DateTimeColumn get date => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
