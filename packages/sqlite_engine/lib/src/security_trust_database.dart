import 'dart:async';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'app_database_paths.dart';
import 'security_trust_migration.dart';
import 'sqlite_runtime.dart';

/// Shared opener and schema manager for `security_trust.db`.
///
/// Used by both `security_engine` (`DeviceTrustManager`) and `remote_server`
/// (`RemoteControlServer`) so desktop FFI initialization, path resolution,
/// legacy macOS migration, WAL/busy_timeout setup, and schema creation are
/// completely consistent.
class SecurityTrustDatabase {
  SecurityTrustDatabase._();

  static const int schemaVersion = 2;
  static final Map<String, Future<void>> _openQueues = {};

  static Future<T> _runSerialized<T>(
    String canonicalPath,
    Future<T> Function() action,
  ) {
    final key = p.normalize(p.absolute(canonicalPath));
    final previous = _openQueues[key] ?? Future<void>.value();
    final completer = Completer<void>();
    final nextTail = previous.whenComplete(() {});
    _openQueues[key] = completer.future;

    return nextTail.then((_) async {
      try {
        return await action();
      } finally {
        if (identical(_openQueues[key], completer.future)) {
          _openQueues.remove(key);
        }
        if (!completer.isCompleted) {
          completer.complete();
        }
      }
    });
  }

  /// Resolves the canonical `security_trust.db` path, safely migrates any
  /// legacy macOS database, and opens it with WAL + `busy_timeout = 5000`.
  static Future<Database> open({
    SupportDirectoryProvider? supportDirectoryProvider,
    String? canonicalPathOverride,
    String? legacyPathOverride,
    bool? isMacOsOverride,
    String? homeDirectoryOverride,
    DatabaseFactory? databaseFactoryOverride,
    bool singleInstance = true,
  }) async {
    final factory = databaseFactoryOverride ??
        SqliteRuntime.ensureInitialized() ??
        databaseFactory;
    final canonicalPath = canonicalPathOverride ??
        await AppDatabasePaths.resolveSecurityTrustDbPath(
          supportDirectoryProvider: supportDirectoryProvider,
        );
    final legacyPath = legacyPathOverride ??
        AppDatabasePaths.resolveLegacyMacOsSecurityTrustPath(
          isMacOsOverride: isMacOsOverride,
          homeDirectoryOverride: homeDirectoryOverride,
        );

    return _runSerialized(canonicalPath, () async {
      final migrationReport = await SecurityTrustMigrator.migrateIfNeeded(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        databaseFactory: factory,
      );

    final db = await SqliteRuntime.openConfiguredDatabase(
      canonicalPath,
      version: schemaVersion,
      singleInstance: singleInstance,
      enableWal: true,
      busyTimeoutMs: SqliteRuntime.defaultBusyTimeoutMs,
      enableForeignKeys: true,
      factoryOverride: factory,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS roles (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            permissions TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS operators (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            username TEXT UNIQUE NOT NULL,
            roleId TEXT NOT NULL,
            isActive INTEGER NOT NULL DEFAULT 1,
            FOREIGN KEY (roleId) REFERENCES roles (id)
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS devices (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            deviceType TEXT NOT NULL,
            ipAddress TEXT NOT NULL,
            linkedUserId TEXT NOT NULL,
            isBlocked INTEGER NOT NULL DEFAULT 0,
            pairedAt TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS audit_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            command TEXT NOT NULL,
            deviceId TEXT NOT NULL,
            operatorId TEXT NOT NULL,
            timestamp TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS pairing_pins (
            pin TEXT PRIMARY KEY,
            expiresAt TEXT NOT NULL
          )
        ''');

        await db.insert(
          'roles',
          {
            'id': 'role_super_admin',
            'name': 'Super Admin',
            'permissions': '*',
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        await db.insert(
          'operators',
          {
            'id': 'usr_admin',
            'name': 'System Administrator',
            'username': 'admin',
            'roleId': 'role_super_admin',
            'isActive': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS pairing_pins (
              pin TEXT PRIMARY KEY,
              expiresAt TEXT NOT NULL
            )
          ''');
        }
      },
    );

    if (migrationReport.status != SecurityTrustMigrationStatus.notNeeded &&
        migrationReport.legacyPath != null &&
        migrationReport.receiptPath != null) {
      try {
        final integrityRows = await db.rawQuery('PRAGMA integrity_check');
        final integrityVal = integrityRows.isNotEmpty
            ? integrityRows.first.values.first?.toString().toLowerCase()
            : null;
        if (integrityRows.length != 1 || integrityVal != 'ok') {
          throw SecurityTrustMigrationException(
            'Canonical security_trust.db failed post-open integrity_check: $integrityRows',
          );
        }

        final tableRows = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
        );
        final tables = tableRows
            .map((r) => r['name'] as String?)
            .whereType<String>()
            .toSet();
        const requiredV2Tables = [
          'roles',
          'operators',
          'devices',
          'audit_logs',
          'pairing_pins',
        ];
        for (final required in requiredV2Tables) {
          if (!tables.contains(required)) {
            throw SecurityTrustMigrationException(
              'Canonical security_trust.db is missing required table "$required" after open.',
            );
          }
        }

        await SecurityTrustMigrator.markAccepted(
          canonicalPath: canonicalPath,
          legacyPath: migrationReport.legacyPath!,
          receiptPath: migrationReport.receiptPath!,
        );
      } catch (_) {
        await db.close();
        rethrow;
      }
    }

      return db;
    });
  }
}
