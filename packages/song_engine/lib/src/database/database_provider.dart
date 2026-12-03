import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqlite_engine/sqlite_engine.dart';
import 'schema_definition.dart';

class DatabaseProvider {
  final SupportDirectoryProvider? _supportDirectoryProvider;
  final DatabaseFactory? _databaseFactoryOverride;
  final bool _singleInstance;

  Database? _db;
  Future<Database>? _initFuture;

  DatabaseProvider({
    SupportDirectoryProvider? supportDirectoryProvider,
    DatabaseFactory? databaseFactoryOverride,
    bool singleInstance = true,
  })  : _supportDirectoryProvider = supportDirectoryProvider,
        _databaseFactoryOverride = databaseFactoryOverride,
        _singleInstance = singleInstance;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    if (_initFuture != null) return await _initFuture!;

    final future = _initDatabase();
    _initFuture = future;
    try {
      _db = await future;
      return _db!;
    } finally {
      _initFuture = null;
    }
  }

  Future<Database> _initDatabase() async {
    final dbPath = await AppDatabasePaths.resolveDatabaseFile(
      'worship_content_engine.db',
      supportDirectoryProvider: _supportDirectoryProvider,
    );

    return await SqliteRuntime.openConfiguredDatabase(
      dbPath,
      version: 3,
      singleInstance: _singleInstance,
      enableWal: true,
      busyTimeoutMs: SqliteRuntime.defaultBusyTimeoutMs,
      enableForeignKeys: true,
      factoryOverride: _databaseFactoryOverride,
      onCreate: (db, version) async {
        // Runs ONLY if the database does not exist at all
        for (final table in SchemaDefinition.createTables) {
          await db.execute(table);
        }
        for (final index in SchemaDefinition.createIndices) {
          await db.execute(index);
        }
        await db.execute('''
          CREATE VIRTUAL TABLE content_search USING fts5(
            content_id UNINDEXED,
            title, type, language, lyrics_derived, tags, themes
          );
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Runs if the database exists but the version number increased
        if (oldVersion < 2) {
          print('Upgrading SQLite Database to Version 2...');
          await db.execute('''
            CREATE TABLE content_arrangements (
              id TEXT PRIMARY KEY,
              content_id TEXT NOT NULL,
              name TEXT NOT NULL,
              is_master INTEGER DEFAULT 0,
              FOREIGN KEY (content_id) REFERENCES content(id) ON DELETE CASCADE
            );
          ''');
          await db.execute('''
            CREATE TABLE arrangement_sections (
              id TEXT PRIMARY KEY,
              arrangement_id TEXT NOT NULL,
              section_id TEXT NOT NULL,
              sort_order INTEGER NOT NULL,
              FOREIGN KEY (arrangement_id) REFERENCES content_arrangements(id) ON DELETE CASCADE,
              FOREIGN KEY (section_id) REFERENCES content_sections(id) ON DELETE CASCADE
            );
          ''');
          await db.execute('CREATE INDEX idx_arrangements_content ON content_arrangements(content_id);');
        }
      },
    );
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
}
