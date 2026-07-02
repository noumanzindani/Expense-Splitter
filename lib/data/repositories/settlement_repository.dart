import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../db/database.dart';

/// Reads and writes recorded settlements (real payments between members).
class SettlementRepository {
  SettlementRepository(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  Stream<List<Settlement>> watchSettlements(String groupId) {
    return (_db.select(_db.settlements)
          ..where((t) => t.groupId.equals(groupId))
          ..orderBy([(t) => OrderingTerm.desc(t.date)]))
        .watch();
  }

  Future<void> addSettlement({
    required String groupId,
    required String fromMemberId,
    required String toMemberId,
    required int amountMinor,
    required DateTime date,
  }) {
    return _db.into(_db.settlements).insert(SettlementsCompanion.insert(
          id: _uuid.v4(),
          groupId: groupId,
          fromMemberId: fromMemberId,
          toMemberId: toMemberId,
          amountMinor: amountMinor,
          date: date,
        ));
  }
}
