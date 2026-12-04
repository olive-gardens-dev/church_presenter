import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Centralizes desktop SQLite FFI initialization and SQLite connection PRAGMAs.
class SqliteRuntime {
  SqliteRuntime._();

  /// Default busy timeout (in milliseconds) configured on SQLite connections.
  static const int defaultBusyTimeoutMs = 5000;

  static bool _initialized = false;
  static int _ffiInitCount = 0;
  static DatabaseFactory? _assignedFactory;

  /// Returns true when running on a desktop OS where `sqflite_common_ffi` applies.
  static bool get isDesktopPlatform =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  /// Initializes desktop SQLite FFI exactly once before any desktop database access.
  ///
  /// Safe to call repeatedly across packages and app entrypoints; subsequent calls
  /// are deterministic no-ops and return the active [DatabaseFactory] when available.
  static DatabaseFactory? ensureInitialized({
    bool? isDesktopOverride,
    void Function()? ffiInit,
    DatabaseFactory? ffiFactory,
  }) {
    if (!_initialized) {
      final isDesktop = isDesktopOverride ?? isDesktopPlatform;
      if (isDesktop) {
        (ffiInit ?? sqfliteFfiInit)();
        final targetFactory = ffiFactory ?? databaseFactoryFfi;
        if (!identical(_assignedFactory, targetFactory)) {
          sqflite.databaseFactory = targetFactory;
          _assignedFactory = targetFactory;
        }
        _ffiInitCount++;
      }
      _initialized = true;
    }

    if (_assignedFactory != null) {
      return _assignedFactory;
    }
    try {
      return sqflite.databaseFactory;
    } catch (_) {
      return null;
    }
  }

  /// Applies standard SQLite connection PRAGMAs during `onConfigure`.
  static Future<void> configureConnection(
    Database db, {
    bool enableWal = true,
    int busyTimeoutMs = defaultBusyTimeoutMs,
    bool enableForeignKeys = true,
  }) async {
    if (enableForeignKeys) {
      await db.execute('PRAGMA foreign_keys = ON');
    }
    if (busyTimeoutMs > 0) {
      await _executePragma(db, 'PRAGMA busy_timeout = $busyTimeoutMs');
    }
    if (enableWal) {
      await _executePragma(db, 'PRAGMA journal_mode = WAL');
    }
  }

  /// Ensures initialization, configures connection PRAGMAs, and opens [path].
  static Future<Database> openConfiguredDatabase(
    String path, {
    int? version,
    OnDatabaseConfigureFn? onConfigure,
    OnDatabaseCreateFn? onCreate,
    OnDatabaseVersionChangeFn? onUpgrade,
    OnDatabaseVersionChangeFn? onDowngrade,
    OnDatabaseOpenFn? onOpen,
    bool readOnly = false,
    bool singleInstance = true,
    bool enableWal = true,
    int busyTimeoutMs = defaultBusyTimeoutMs,
    bool enableForeignKeys = true,
    DatabaseFactory? factoryOverride,
  }) async {
    final factory =
        factoryOverride ?? ensureInitialized() ?? sqflite.databaseFactory;
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: version,
        readOnly: readOnly,
        singleInstance: singleInstance,
        onConfigure: (db) async {
          await configureConnection(
            db,
            enableWal: readOnly ? false : enableWal,
            busyTimeoutMs: busyTimeoutMs,
            enableForeignKeys: readOnly ? false : enableForeignKeys,
          );
          if (onConfigure != null) {
            await onConfigure(db);
          }
        },
        onCreate: onCreate,
        onUpgrade: onUpgrade,
        onDowngrade: onDowngrade,
        onOpen: onOpen,
      ),
    );
  }

  static Future<void> _executePragma(Database db, String pragmaSql) async {
    try {
      await db.execute(pragmaSql);
    } catch (_) {
      // Some sqflite backends (e.g. older Android SQLite wrappers) reject
      // PRAGMAs returning rows when invoked via execute().
      await db.rawQuery(pragmaSql);
    }
  }

  /// Whether [ensureInitialized] has already run in this process.
  @visibleForTesting
  static bool get isInitialized => _initialized;

  /// Number of times desktop FFI initialization actually executed.
  @visibleForTesting
  static int get ffiInitCount => _ffiInitCount;

  /// Resets initialization tracking state for deterministic unit testing.
  @visibleForTesting
  static void resetForTesting() {
    _initialized = false;
    _ffiInitCount = 0;
    _assignedFactory = null;
  }
}
