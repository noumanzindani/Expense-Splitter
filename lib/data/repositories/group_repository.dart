import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../db/database.dart';

/// Reads and writes groups and their members.
class GroupRepository {
  GroupRepository(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  Stream<List<Group>> watchGroups() {
    return (_db.select(_db.groups)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Stream<Group?> watchGroup(String groupId) {
    return (_db.select(_db.groups)..where((t) => t.id.equals(groupId)))
        .watchSingleOrNull();
  }

  Stream<List<Member>> watchMembers(String groupId) {
    return (_db.select(_db.members)
          ..where((t) => t.groupId.equals(groupId))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<List<Member>> getMembers(String groupId) {
    return (_db.select(_db.members)..where((t) => t.groupId.equals(groupId)))
        .get();
  }

  /// Creates a group with [memberNames] as its members, atomically. Returns the
  /// new group's id.
  Future<String> createGroup({
    required String name,
    required String currencyCode,
    required List<String> memberNames,
  }) async {
    final groupId = _uuid.v4();
    final now = DateTime.now();
    await _db.transaction(() async {
      await _db.into(_db.groups).insert(GroupsCompanion.insert(
            id: groupId,
            name: name,
            currencyCode: currencyCode,
            createdAt: now,
          ));
      for (final memberName in memberNames) {
        await _db.into(_db.members).insert(MembersCompanion.insert(
              id: _uuid.v4(),
              groupId: groupId,
              name: memberName,
            ));
      }
    });
    return groupId;
  }

  Future<void> addMember(String groupId, String name) {
    return _db.into(_db.members).insert(MembersCompanion.insert(
          id: _uuid.v4(),
          groupId: groupId,
          name: name,
        ));
  }

  Future<void> deleteGroup(String groupId) {
    // Cascades to members, expenses, splits and settlements via FK.
    return (_db.delete(_db.groups)..where((t) => t.id.equals(groupId))).go();
  }
}
