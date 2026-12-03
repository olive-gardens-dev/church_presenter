import 'package:sqflite/sqflite.dart';
import 'package:sqlite_engine/sqlite_engine.dart';

/// Manages the secure SQL local persistence layer for all platform configuration.
class ConfigDbProvider {
  final SupportDirectoryProvider? _supportDirectoryProvider;
  final DatabaseFactory? _databaseFactoryOverride;
  final bool _singleInstance;

  Database? _database;
  Future<Database>? _initFuture;

  ConfigDbProvider({
    SupportDirectoryProvider? supportDirectoryProvider,
    DatabaseFactory? databaseFactoryOverride,
    bool singleInstance = true,
  })  : _supportDirectoryProvider = supportDirectoryProvider,
        _databaseFactoryOverride = databaseFactoryOverride,
        _singleInstance = singleInstance;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    if (_initFuture != null) return await _initFuture!;

    final future = _initDatabase();
    _initFuture = future;
    try {
      _database = await future;
      return _database!;
    } finally {
      _initFuture = null;
    }
  }

  Future<Database> _initDatabase() async {
    final path = await AppDatabasePaths.resolveDatabaseFile(
      'lumen_settings.db',
      supportDirectoryProvider: _supportDirectoryProvider,
    );

    return await SqliteRuntime.openConfiguredDatabase(
      path,
      version: 1,
      singleInstance: _singleInstance,
      enableWal: true,
      busyTimeoutMs: SqliteRuntime.defaultBusyTimeoutMs,
      enableForeignKeys: true,
      factoryOverride: _databaseFactoryOverride,
      onCreate: (db, version) async {
        // Core table enforcing typed scopes, defaults, and quick indices
        await db.execute('''
          CREATE TABLE system_config (
            key TEXT NOT NULL,
            profile_scope TEXT NOT NULL, -- 'global', 'service', 'ultradim', 'light'
            value_type TEXT NOT NULL,    -- 'string', 'int', 'double', 'bool'
            value TEXT NOT NULL,
            requires_restart INTEGER DEFAULT 0,
            PRIMARY KEY (key, profile_scope)
          )
        ''');

        // Fast index to ensure override queries resolve instantly
        await db.execute(
            'CREATE INDEX idx_config_scope ON system_config (profile_scope)'
        );

        // Seed mandatory foundational defaults
        await _seedDefaults(db);
      },
    );
  }

  Future<void> close() async {
    if (_initFuture != null) {
      try {
        await _initFuture;
      } catch (_) {}
    }
    if (_database != null && _database!.isOpen) {
      await _database!.close();
    }
    _database = null;
  }

  Future<void> _seedDefaults(Database db) async {
    final batch = db.batch();

    // Seed standard global defaults
    batch.insert('system_config', {
      'key': 'presentation.default_transition',
      'profile_scope': 'global',
      'value_type': 'string',
      'value': 'Fade',
      'requires_restart': 0,
    });

    batch.insert('system_config', {
      'key': 'theme.accent_color',
      'profile_scope': 'global',
      'value_type': 'string',
      'value': 'Blue',
      'requires_restart': 0,
    });

    // Seed locked down rules for Service Mode
    batch.insert('system_config', {
      'key': 'ui.lock_editing_panels',
      'profile_scope': 'service',
      'value_type': 'bool',
      'value': 'true',
      'requires_restart': 0,
    });

    await batch.commit(noResult: true);
  }
}
