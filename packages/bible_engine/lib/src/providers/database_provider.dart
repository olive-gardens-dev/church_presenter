import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

typedef CentralLogger = void Function(String message, [Object? error, StackTrace? stackTrace]);

class DatabaseProvider {
  final Map<String, Database> _openDatabases = {};
  final CentralLogger? logger;

  DatabaseProvider({this.logger});

  Future<Database> getDatabase(String dbFileName) async {
    if (_openDatabases.containsKey(dbFileName)) {
      return _openDatabases[dbFileName]!;
    }

    final database = await _initAndOpenDatabase(dbFileName);
    _openDatabases[dbFileName] = database;

    return database;
  }

  Future<Database> _initAndOpenDatabase(String dbFileName) async {
    final databasesPath = await getDatabasesPath();
    final path = join(databasesPath, dbFileName);

    final exists = await databaseExists(path);

    if (!exists) {
      try {
        await Directory(dirname(path)).create(recursive: true);

        final assetPath = 'packages/bible_engine/assets/databases/$dbFileName';

        // 🚨 NEW: Explicitly print the target path to easily identify missing assets
        print('Attempting to mount asset: $assetPath');

        final ByteData data = await rootBundle.load(assetPath);
        final List<int> bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

        await File(path).writeAsBytes(bytes, flush: true);
      } catch (e, stackTrace) {
        logger?.call('File System Exception: Failed to copy database $dbFileName', e, stackTrace);
        // 🚨 NEW: Error message points to the exact problem (missing from pubspec or case mismatch)
        throw Exception('Initialization Error: rootBundle could not find packages/bible_engine/assets/databases/$dbFileName. Verify pubspec.yaml and case sensitivity.');
      }
    }

    try {
      return await openDatabase(path, readOnly: true);
    } catch (e, stackTrace) {
      logger?.call('SQLite Exception: Failed to open database $dbFileName', e, stackTrace);
      throw Exception('Database Error: The file $dbFileName is corrupted or unreadable.');
    }
  }

  Future<void> closeAll() async {
    for (final db in _openDatabases.values) {
      if (db.isOpen) {
        await db.close();
      }
    }
    _openDatabases.clear();
  }
}