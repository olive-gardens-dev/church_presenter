import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';

/// Manages the secure SQL local persistence layer for all platform configuration.
class ConfigDbProvider {
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    // 🚨 THE FIX: Use Application Support Directory instead of getDatabasesPath()
    final supportDir = await getApplicationSupportDirectory();
    final customDbDir = Directory(join(supportDir.path, 'ChurchPresenter', 'databases'));

    if (!await customDbDir.exists()) {
      await customDbDir.create(recursive: true);
    }

    final path = join(customDbDir.path, 'lumen_settings.db');

    return await openDatabase(
      path,
      version: 1,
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