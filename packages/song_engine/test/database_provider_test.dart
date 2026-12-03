import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:songs_engine/src/database/database_provider.dart';
import 'package:sqlite_engine/sqlite_engine.dart';

void main() {
  late Directory tempRoot;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('song_engine_test_');
    SqliteRuntime.resetForTesting();
  });

  tearDown(() async {
    SqliteRuntime.resetForTesting();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('DatabaseProvider initializes FFI once, sets WAL + busy_timeout=5000, and closes cleanly', () async {
    final supportDir = Directory(p.join(tempRoot.path, 'support'));
    final provider = DatabaseProvider(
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
      p.join(supportDir.path, 'ChurchPresenter', 'databases', 'worship_content_engine.db'),
    );

    final journalMode = await db.rawQuery('PRAGMA journal_mode');
    final busyTimeout = await db.rawQuery('PRAGMA busy_timeout');
    final foreignKeys = await db.rawQuery('PRAGMA foreign_keys');

    expect(journalMode.first.values.first.toString().toLowerCase(), 'wal');
    expect((busyTimeout.first.values.first as num).toInt(), 5000);
    expect((foreignKeys.first.values.first as num).toInt(), 1);

    await provider.close();
    expect(db.isOpen, isFalse);
  });
}
