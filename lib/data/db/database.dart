import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

part 'database.g.dart';

@DriftDatabase(tables: [Groups, Members, Expenses, ExpenseSplits, Settlements])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// In-memory database for unit/widget tests.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          // SQLite disables foreign keys by default; our schema relies on
          // ON DELETE CASCADE, so enable them on every connection.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  /// Permanently erases every row in every table. Since the app has no accounts
  /// and stores nothing in the cloud, this is the user's "delete all my data"
  /// control — it leaves the database empty, as if freshly installed.
  Future<void> wipeAllData() async {
    await transaction(() async {
      for (final table in allTables) {
        await delete(table).go();
      }
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'expense_splitter.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
