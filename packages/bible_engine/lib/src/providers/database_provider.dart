import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseProvider {
  final Map<String, Database> _openDatabases = {};

  /// Retrieves the active database connection for a specific translation.
  /// Expects a file name format such as 'ENG_KJV.db'.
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

        // Load from package packages.bible_engine.assets. The prefix is required for monorepo asset resolution.
        final ByteData data = await rootBundle.load('packages/bible_engine/packages.bible_engine.assets/databases/$dbFileName');
        final List<int> bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

        await File(path).writeAsBytes(bytes, flush: true);
      } catch (e) {
        throw Exception('Failed to copy database $dbFileName from packages.bible_engine.assets: $e');
      }
    }

    return await openDatabase(path, readOnly: true);
  }

  /// Closes all active database connections and clears the cache.
  Future<void> closeAll() async {
    for (final db in _openDatabases.values) {
      if (db.isOpen) {
        await db.close();
      }
    }
    _openDatabases.clear();
  }
}