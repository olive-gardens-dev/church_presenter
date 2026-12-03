import 'dart:io';

import 'package:configuration_engine/src/persistence/config_db_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite_engine/sqlite_engine.dart';

void main() {
  late Directory tempRoot;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('config_engine_test_');
    SqliteRuntime.resetForTesting();
  });

  tearDown(() async {
    SqliteRuntime.resetForTesting();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('ConfigDbProvider initializes FFI, enables WAL + busy_timeout=5000, and closes cleanly', () async {
    final supportDir = Directory('${tempRoot.path}${Platform.pathSeparator}support');
    final provider = ConfigDbProvider(
      supportDirectoryProvider: () async => supportDir,
      singleInstance: false,
    );

    final dbs = await Future.wait([provider.database, provider.database]);
    expect(identical(dbs[0], dbs[1]), isTrue);
    expect(SqliteRuntime.isInitialized, isTrue);
    expect(SqliteRuntime.ffiInitCount, 1);

    final db = dbs[0];
    expect(
      db.path,
      '${supportDir.path}${Platform.pathSeparator}ChurchPresenter${Platform.pathSeparator}databases${Platform.pathSeparator}lumen_settings.db',
    );

    final journalMode = await db.rawQuery('PRAGMA journal_mode');
    final busyTimeout = await db.rawQuery('PRAGMA busy_timeout');
    expect(journalMode.first.values.first.toString().toLowerCase(), 'wal');
    expect((busyTimeout.first.values.first as num).toInt(), 5000);

    final seeded = await db.query('system_config');
    expect(seeded.length, 3);

    await provider.close();
    expect(db.isOpen, isFalse);
  });
}
