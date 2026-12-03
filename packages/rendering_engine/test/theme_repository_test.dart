import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rendering_engine/rendering_engine.dart';
import 'package:sqlite_engine/sqlite_engine.dart';

void main() {
  late Directory tempRoot;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('rendering_engine_test_');
    SqliteRuntime.resetForTesting();
  });

  tearDown(() async {
    SqliteRuntime.resetForTesting();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('SqliteThemeRepository initializes FFI, configures WAL + busy_timeout=5000, and closes cleanly', () async {
    final supportDir = Directory(p.join(tempRoot.path, 'support'));
    final repo = SqliteThemeRepository(
      supportDirectoryProvider: () async => supportDir,
      singleInstance: false,
    );

    final db = await repo.database;
    expect(SqliteRuntime.isInitialized, isTrue);
    expect(SqliteRuntime.ffiInitCount, 1);
    expect(
      db.path,
      p.join(supportDir.path, 'LEFI', 'databases', 'lumen_themes.db'),
    );

    final journalMode = await db.rawQuery('PRAGMA journal_mode');
    final busyTimeout = await db.rawQuery('PRAGMA busy_timeout');
    expect(journalMode.first.values.first.toString().toLowerCase(), 'wal');
    expect((busyTimeout.first.values.first as num).toInt(), 5000);

    await repo.saveTheme(
      PresentationTheme(
        id: 'theme_1',
        name: 'Test Theme',
        category: 'worship',
        canvasBackgroundColor: 0xFF000000,
        layers: const [],
      ),
    );
    final themes = await repo.getAllThemes();
    expect(themes.length, 1);
    expect(themes.first.id, 'theme_1');

    await repo.close();
    expect(db.isOpen, isFalse);
  });
}
