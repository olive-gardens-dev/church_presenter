import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'schema_definition.dart';

class DatabaseProvider {
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase() async {
    // Initialize FFI for desktop compatibility
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    // 🚨 THE FIX: Use Application Support Directory instead of Documents
    final supportDir = await getApplicationSupportDirectory();

    // Build the precise, secure path: ~/Library/Application Support/Olive Presentation/databases/
    final customDbPath = join(supportDir.path, 'Olive Presentation', 'databases');

    // Ensure the directory actually exists before SQLite tries to write to it
    final dbDir = Directory(customDbPath);
    if (!await dbDir.exists()) {
      await dbDir.create(recursive: true);
    }

    final dbPath = join(dbDir.path, 'worship_content_engine.db');

    return await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 3, // BUMPED TO VERSION 2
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
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
          await db.execute('PRAGMA journal_mode = WAL');
        },
      ),
    );
  }

  Future<void> close() async {
    if (_db != null) {
      await _db!.close();
      _db = null;
    }
  }
}