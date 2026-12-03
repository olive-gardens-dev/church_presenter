import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:sqlite_engine/sqlite_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'presentation_theme.dart';

final themeRepositoryProvider = Provider<ThemeRepository>((ref) {
  final repo = SqliteThemeRepository();
  ref.onDispose(repo.close);
  return repo;
});

abstract class ThemeRepository {
  Future<void> saveTheme(PresentationTheme theme);
  Future<List<PresentationTheme>> getAllThemes();
  Future<void> deleteTheme(String id);
}

class SqliteThemeRepository implements ThemeRepository {
  final SupportDirectoryProvider? _supportDirectoryProvider;
  final DatabaseFactory? _databaseFactoryOverride;
  final bool _singleInstance;

  Database? _db;
  Future<Database>? _initFuture;

  SqliteThemeRepository({
    SupportDirectoryProvider? supportDirectoryProvider,
    DatabaseFactory? databaseFactoryOverride,
    bool singleInstance = true,
  })  : _supportDirectoryProvider = supportDirectoryProvider,
        _databaseFactoryOverride = databaseFactoryOverride,
        _singleInstance = singleInstance;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    if (_initFuture != null) return await _initFuture!;

    final future = () async {
      final path = await AppDatabasePaths.resolveDatabaseFile(
        'lumen_themes.db',
        appFolder: AppDatabasePaths.legacyThemeAppFolder,
        supportDirectoryProvider: _supportDirectoryProvider,
      );

      final db = await SqliteRuntime.openConfiguredDatabase(
        path,
        version: 1,
        singleInstance: _singleInstance,
        enableWal: true,
        busyTimeoutMs: SqliteRuntime.defaultBusyTimeoutMs,
        enableForeignKeys: true,
        factoryOverride: _databaseFactoryOverride,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE themes(
              id TEXT PRIMARY KEY,
              name TEXT,
              category TEXT,
              payload TEXT
            )
          ''');
        },
      );
      _db = db;
      return db;
    }();
    _initFuture = future;
    try {
      return await future;
    } finally {
      _initFuture = null;
    }
  }

  Future<void> close() async {
    if (_initFuture != null) {
      try {
        await _initFuture;
      } catch (_) {}
    }
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }

  @override
  Future<void> saveTheme(PresentationTheme theme) async {
    final db = await database;
    await db.insert(
      'themes',
      {
        'id': theme.id,
        'name': theme.name,
        'category': theme.category,
        'payload': json.encode(theme.toMap()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<PresentationTheme>> getAllThemes() async {
    final db = await database;
    final maps = await db.query('themes', orderBy: 'name ASC');
    if (maps.isEmpty) return [];

    return maps.map((map) {
      final payload = json.decode(map['payload'] as String);
      return PresentationTheme.fromMap(payload);
    }).toList();
  }

  @override
  Future<void> deleteTheme(String id) async {
    final db = await database;
    await db.delete('themes', where: 'id = ?', whereArgs: [id]);
  }
}
