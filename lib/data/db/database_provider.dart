import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database.dart';

/// Single app-wide Drift database instance. Repositories read this provider.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
