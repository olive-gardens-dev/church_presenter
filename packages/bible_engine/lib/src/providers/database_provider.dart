import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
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
    // 🚨 THE FIX: Use Application Support Directory instead of getDatabasesPath()
    final supportDir = await getApplicationSupportDirectory();
    final customDbDir = Directory(join(supportDir.path, 'ChurchPresenter', 'databases'));

    if (!await customDbDir.exists()) {
      await customDbDir.create(recursive: true);
    }

    final path = join(customDbDir.path, dbFileName);
    final exists = await databaseExists(path);

    if (!exists) {
      try {
        final assetPath = 'packages/bible_engine/assets/databases/$dbFileName';
        print('Attempting to mount asset: $assetPath');

        final ByteData data = await rootBundle.load(assetPath);
        final List<int> bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

        await File(path).writeAsBytes(bytes, flush: true);
      } catch (e, stackTrace) {
        logger?.call('File System Exception: Failed to copy database $dbFileName', e, stackTrace);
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