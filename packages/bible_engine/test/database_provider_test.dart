import 'dart:io';

import 'package:bible_engine/bible_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite_engine/sqlite_engine.dart';

void main() {
  late Directory tempRoot;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('bible_engine_test_');
    SqliteRuntime.resetForTesting();
  });

  tearDown(() async {
    SqliteRuntime.resetForTesting();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('DatabaseProvider initializes desktop FFI, opens pre-existing read-only DB with busy_timeout=5000, and closes cleanly', () async {
    final supportDir = Directory(p.join(tempRoot.path, 'support'));
    final dbPath = await AppDatabasePaths.resolveDatabaseFile(
      'ENG_KJV.db',
      supportDirectoryProvider: () async => supportDir,
    );

    // Pre-create a minimal valid Bible SQLite file at the resolved path.
    final seedFactory = databaseFactoryFfi;
    sqfliteFfiInit();
    final seedDb = await seedFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        singleInstance: false,
        onCreate: (db, version) async {
          await db.execute(
            'CREATE TABLE words (bookNum INTEGER, chNum INTEGER, verseNum INTEGER, word TEXT)',
          );
          await db.insert('words', {
            'bookNum': 1,
            'chNum': 1,
            'verseNum': 1,
            'word': 'In the beginning God created the heaven and the earth.',
          });
        },
      ),
    );
    await seedDb.close();

    // Reset runtime tracking to verify DatabaseProvider triggers initialization itself.
    SqliteRuntime.resetForTesting();
    expect(SqliteRuntime.isInitialized, isFalse);

    final provider = DatabaseProvider(
      supportDirectoryProvider: () async => supportDir,
      singleInstance: false,
    );

    final results = await Future.wait([
      provider.getDatabase('ENG_KJV.db'),
      provider.getDatabase('ENG_KJV.db'),
    ]);

    expect(SqliteRuntime.isInitialized, isTrue);
    expect(SqliteRuntime.ffiInitCount, 1);
    expect(identical(results[0], results[1]), isTrue);
    expect(results[0].isOpen, isTrue);

    final busyTimeout = await results[0].rawQuery('PRAGMA busy_timeout');
    expect((busyTimeout.first.values.first as num).toInt(), 5000);

    final rows = await results[0].query('words');
    expect(rows.length, 1);

    await provider.closeAll();
    expect(results[0].isOpen, isFalse);
  });
}
