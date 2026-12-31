import 'package:bukutimbang/core/db/schema.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:powersync/powersync.dart';

const String defaultDatabaseFileName = 'bukutimbang.db';

/// Resolves the on-device SQLite file path for PowerSync.
///
/// On Flutter Web, PowerSync stores SQLite in browser storage by database name
/// and does not use `path_provider`.
Future<String> resolveDatabasePath({
  String fileName = defaultDatabaseFileName,
}) async {
  if (kIsWeb) {
    return fileName;
  }
  final dir = await getApplicationSupportDirectory();
  return p.join(dir.path, fileName);
}

/// Opens and initializes the local PowerSync SQLite database without
/// connecting to any remote server (works fully in airplane mode).
Future<PowerSyncDatabase> openLocalDatabase({String? path}) async {
  final dbPath = path ?? await resolveDatabasePath();
  final db = PowerSyncDatabase(
    schema: appSchema,
    path: dbPath,
  );
  await db.initialize();
  return db;
}

/// Provides the initialized local [PowerSyncDatabase].
///
/// Must be overridden in `ProviderScope` (e.g. in `main()` or tests) with an
/// already-initialized instance from [openLocalDatabase].
final databaseProvider = Provider<PowerSyncDatabase>((ref) {
  throw UnimplementedError(
    'databaseProvider must be overridden with an initialized PowerSyncDatabase',
  );
});
