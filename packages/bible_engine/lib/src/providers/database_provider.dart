import 'dart:io';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqlite_engine/sqlite_engine.dart';

typedef CentralLogger = void Function(String message, [Object? error, StackTrace? stackTrace]);

class DatabaseProvider {
  final Map<String, Database> _openDatabases = {};
  final Map<String, Future<Database>> _openingDatabases = {};
  final CentralLogger? logger;
  final SupportDirectoryProvider? _supportDirectoryProvider;
  final DatabaseFactory? _databaseFactoryOverride;
  final bool _singleInstance;

  DatabaseProvider({
    this.logger,
    SupportDirectoryProvider? supportDirectoryProvider,
    DatabaseFactory? databaseFactoryOverride,
    bool singleInstance = true,
  })  : _supportDirectoryProvider = supportDirectoryProvider,
        _databaseFactoryOverride = databaseFactoryOverride,
        _singleInstance = singleInstance;

  Future<Database> getDatabase(String dbFileName) async {
    final existing = _openDatabases[dbFileName];
    if (existing != null && existing.isOpen) {
      return existing;
    }

    final inFlight = _openingDatabases[dbFileName];
    if (inFlight != null) {
      return inFlight;
    }

    final future = () async {
      final database = await _initAndOpenDatabase(dbFileName);
      _openDatabases[dbFileName] = database;
      return database;
    }();
    _openingDatabases[dbFileName] = future;
    try {
      return await future;
    } finally {
      _openingDatabases.remove(dbFileName);
    }
  }

  Future<Database> _initAndOpenDatabase(String dbFileName) async {
    final factory = _databaseFactoryOverride ??
        SqliteRuntime.ensureInitialized() ??
        databaseFactory;
    final path = await AppDatabasePaths.resolveDatabaseFile(
      dbFileName,
      supportDirectoryProvider: _supportDirectoryProvider,
    );
    final exists = await factory.databaseExists(path);

    if (!exists) {
      try {
        final assetPath = 'packages/bible_engine/assets/databases/$dbFileName';
        print('Attempting to mount asset: $assetPath');

        final ByteData data = await rootBundle.load(assetPath);
        final List<int> bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

        final tempFile = File('$path.tmp');
        await tempFile.writeAsBytes(bytes, flush: true);
        await tempFile.rename(path);
      } catch (e, stackTrace) {
        logger?.call('File System Exception: Failed to copy database $dbFileName', e, stackTrace);
        throw Exception('Initialization Error: rootBundle could not find packages/bible_engine/assets/databases/$dbFileName. Verify pubspec.yaml and case sensitivity.');
      }
    }

    try {
      return await SqliteRuntime.openConfiguredDatabase(
        path,
        readOnly: true,
        singleInstance: _singleInstance,
        enableWal: false,
        enableForeignKeys: false,
        busyTimeoutMs: SqliteRuntime.defaultBusyTimeoutMs,
        factoryOverride: factory,
      );
    } catch (e, stackTrace) {
      logger?.call('SQLite Exception: Failed to open database $dbFileName', e, stackTrace);
      throw Exception('Database Error: The file $dbFileName is corrupted or unreadable.');
    }
  }

  Future<void> closeAll() async {
    if (_openingDatabases.isNotEmpty) {
      for (final future in _openingDatabases.values.toList()) {
        try {
          await future;
        } catch (_) {}
      }
    }
    for (final db in _openDatabases.values) {
      if (db.isOpen) {
        await db.close();
      }
    }
    _openDatabases.clear();
  }
}
