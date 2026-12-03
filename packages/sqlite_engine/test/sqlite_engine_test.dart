import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite_engine/sqlite_engine.dart';

class _FakePathProviderPlatform extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  final String supportPath;

  _FakePathProviderPlatform(this.supportPath);

  @override
  Future<String?> getApplicationSupportPath() async => supportPath;
}

Future<void> _seedLegacySecurityTrustDb(
  String path, {
  int schemaVersion = 2,
  bool includeWal = false,
  String extraDeviceId = 'dev_legacy_1',
  String extraRoleId = 'role_legacy_custom',
}) async {
  await Directory(p.dirname(path)).create(recursive: true);
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: schemaVersion,
      singleInstance: false,
      onConfigure: includeWal
          ? (db) async {
              await db.rawQuery('PRAGMA journal_mode = WAL');
            }
          : null,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE roles (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            permissions TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE operators (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            username TEXT UNIQUE NOT NULL,
            roleId TEXT NOT NULL,
            isActive INTEGER NOT NULL DEFAULT 1,
            FOREIGN KEY (roleId) REFERENCES roles (id)
          )
        ''');
        await db.execute('''
          CREATE TABLE devices (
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
          CREATE TABLE audit_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            command TEXT NOT NULL,
            deviceId TEXT NOT NULL,
            operatorId TEXT NOT NULL,
            timestamp TEXT NOT NULL
          )
        ''');
        if (version >= 2) {
          await db.execute('''
            CREATE TABLE pairing_pins (
              pin TEXT PRIMARY KEY,
              expiresAt TEXT NOT NULL
            )
          ''');
        }
        await db.insert('roles', {
          'id': extraRoleId,
          'name': 'Custom Stage',
          'permissions': 'presentation.next,presentation.previous',
        });
        await db.insert('operators', {
          'id': 'usr_legacy',
          'name': 'Legacy Operator',
          'username': 'legacy_op',
          'roleId': extraRoleId,
          'isActive': 1,
        });
        await db.insert('devices', {
          'id': extraDeviceId,
          'name': 'Sanctuary iPad',
          'deviceType': 'iPad',
          'ipAddress': '192.168.1.42',
          'linkedUserId': 'usr_legacy',
          'isBlocked': 0,
          'pairedAt': '2026-01-01T10:00:00.000Z',
        });
        await db.insert('audit_logs', {
          'command': 'presentation.next',
          'deviceId': extraDeviceId,
          'operatorId': 'usr_legacy',
          'timestamp': '2026-01-01T10:05:00.000Z',
        });
      },
    ),
  );
  if (!includeWal) {
    await db.close();
  } else {
    await db.insert('audit_logs', {
      'command': 'presentation.clear',
      'deviceId': extraDeviceId,
      'operatorId': 'usr_legacy',
      'timestamp': '2026-01-01T10:06:00.000Z',
    });
    // Close without truncating WAL or leave WAL sidecar via a second connection?
    // When single connection closes in sqflite, SQLite checkpoints; to simulate
    // an uncheckpointed WAL file on disk, keep a second read-only connection
    // open while writing on the primary connection, copy files, then close both.
    await db.close();
  }
}

void main() {
  late Directory tempRoot;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('sqlite_engine_test_');
    SqliteRuntime.resetForTesting();
  });

  tearDown(() async {
    SqliteRuntime.resetForTesting();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('SqliteRuntime initialization & PRAGMAs', () {
    test('initializes desktop FFI exactly once across repeated calls', () {
      var customInitCalls = 0;

      final first = SqliteRuntime.ensureInitialized(
        isDesktopOverride: true,
        ffiInit: () {
          customInitCalls++;
          sqfliteFfiInit();
        },
        ffiFactory: databaseFactoryFfi,
      );
      final second = SqliteRuntime.ensureInitialized(
        isDesktopOverride: true,
        ffiInit: () {
          customInitCalls++;
        },
        ffiFactory: databaseFactoryFfi,
      );

      expect(SqliteRuntime.isInitialized, isTrue);
      expect(SqliteRuntime.ffiInitCount, 1);
      expect(customInitCalls, 1);
      expect(first, same(databaseFactoryFfi));
      expect(second, same(first));
    });

    test('skips FFI init on non-desktop platforms', () {
      var customInitCalls = 0;
      SqliteRuntime.ensureInitialized(
        isDesktopOverride: false,
        ffiInit: () {
          customInitCalls++;
        },
      );

      expect(SqliteRuntime.isInitialized, isTrue);
      expect(SqliteRuntime.ffiInitCount, 0);
      expect(customInitCalls, 0);
    });

    test('openConfiguredDatabase initializes FFI before opening and sets WAL + busy_timeout=5000', () async {
      final dbPath = p.join(tempRoot.path, 'configured.db');
      final db = await SqliteRuntime.openConfiguredDatabase(
        dbPath,
        version: 1,
        singleInstance: false,
        onCreate: (db, version) async {
          await db.execute('CREATE TABLE items (id INTEGER PRIMARY KEY)');
        },
      );
      try {
        expect(SqliteRuntime.isInitialized, isTrue);
        expect(SqliteRuntime.ffiInitCount, 1);

        final journalMode = await db.rawQuery('PRAGMA journal_mode');
        final busyTimeout = await db.rawQuery('PRAGMA busy_timeout');
        final foreignKeys = await db.rawQuery('PRAGMA foreign_keys');

        expect(journalMode.first.values.first.toString().toLowerCase(), 'wal');
        expect((busyTimeout.first.values.first as num).toInt(), 5000);
        expect((foreignKeys.first.values.first as num).toInt(), 1);
      } finally {
        await db.close();
      }
    });

    test('openConfiguredDatabase supports readOnly connections without WAL write', () async {
      final dbPath = p.join(tempRoot.path, 'readonly.db');
      final writableDb = await SqliteRuntime.openConfiguredDatabase(
        dbPath,
        version: 1,
        singleInstance: false,
        enableWal: false,
        onCreate: (db, version) async {
          await db.execute('CREATE TABLE verses (id INTEGER PRIMARY KEY, word TEXT)');
          await db.insert('verses', {'id': 1, 'word': 'In the beginning'});
        },
      );
      await writableDb.close();

      final roDb = await SqliteRuntime.openConfiguredDatabase(
        dbPath,
        readOnly: true,
        singleInstance: false,
      );
      try {
        final rows = await roDb.query('verses');
        expect(rows.length, 1);
        expect(rows.first['word'], 'In the beginning');

        final busyTimeout = await roDb.rawQuery('PRAGMA busy_timeout');
        expect((busyTimeout.first.values.first as num).toInt(), 5000);
      } finally {
        await roDb.close();
      }
    });
  });

  group('AppDatabasePaths', () {
    test('resolves canonical path via path_provider without hardcoded HOME/Library', () async {
      final previousPlatform = PathProviderPlatform.instance;
      final fakeSupportDir = p.join(tempRoot.path, 'app_support_root');
      PathProviderPlatform.instance = _FakePathProviderPlatform(fakeSupportDir);
      addTearDown(() => PathProviderPlatform.instance = previousPlatform);

      final securityPath = await AppDatabasePaths.resolveSecurityTrustDbPath();
      expect(
        securityPath,
        p.join(fakeSupportDir, 'ChurchPresenter', 'databases', 'security_trust.db'),
      );
      expect(await Directory(p.dirname(securityPath)).exists(), isTrue);

      final themePath = await AppDatabasePaths.resolveDatabaseFile(
        'lumen_themes.db',
        appFolder: AppDatabasePaths.legacyThemeAppFolder,
      );
      expect(
        themePath,
        p.join(fakeSupportDir, 'LEFI', 'databases', 'lumen_themes.db'),
      );
    });

    test('resolves legacy macOS path only on macOS with non-empty HOME', () {
      expect(
        AppDatabasePaths.resolveLegacyMacOsSecurityTrustPath(
          isMacOsOverride: true,
          homeDirectoryOverride: '/Users/tester',
        ),
        '/Users/tester/Library/Application Support/LEFI/security_trust.db',
      );
      expect(
        AppDatabasePaths.resolveLegacyMacOsSecurityTrustPath(
          isMacOsOverride: false,
          homeDirectoryOverride: '/Users/tester',
        ),
        isNull,
      );
      expect(
        AppDatabasePaths.resolveLegacyMacOsSecurityTrustPath(
          isMacOsOverride: true,
          homeDirectoryOverride: '',
        ),
        isNull,
      );
    });
  });

  group('SecurityTrustMigrator & SecurityTrustDatabase', () {
    test('fresh install creates v2 schema with WAL and busy_timeout=5000', () async {
      final supportDir = Directory(p.join(tempRoot.path, 'support'));
      final homeDir = p.join(tempRoot.path, 'home_empty');

      final db = await SecurityTrustDatabase.open(
        supportDirectoryProvider: () async => supportDir,
        isMacOsOverride: true,
        homeDirectoryOverride: homeDir,
        singleInstance: false,
      );
      try {
        final roles = await db.query('roles');
        final operators = await db.query('operators');
        final journalMode = await db.rawQuery('PRAGMA journal_mode');
        final busyTimeout = await db.rawQuery('PRAGMA busy_timeout');

        expect(roles.length, 1);
        expect(operators.length, 1);
        expect(journalMode.first.values.first.toString().toLowerCase(), 'wal');
        expect((busyTimeout.first.values.first as num).toInt(), 5000);
      } finally {
        await db.close();
      }
    });

    test('migrates legacy macOS security_trust.db safely with verified backup and idempotency', () async {
      SqliteRuntime.ensureInitialized();
      final supportDir = Directory(p.join(tempRoot.path, 'support'));
      final homeDir = p.join(tempRoot.path, 'home_legacy');
      final legacyPath = AppDatabasePaths.resolveLegacyMacOsSecurityTrustPath(
        isMacOsOverride: true,
        homeDirectoryOverride: homeDir,
      )!;
      final canonicalPath = await AppDatabasePaths.resolveSecurityTrustDbPath(
        supportDirectoryProvider: () async => supportDir,
      );

      await _seedLegacySecurityTrustDb(legacyPath);

      final report1 = await SecurityTrustMigrator.migrateIfNeeded(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
      );
      expect(report1.status, SecurityTrustMigrationStatus.migrated);
      expect(report1.backupPath, isNotNull);
      expect(await File(report1.backupPath!).exists(), isTrue);
      expect(await File(legacyPath).exists(), isTrue);
      expect(await File(canonicalPath).exists(), isTrue);

      // Backup bytes match legacy bytes exactly.
      expect(
        await File(report1.backupPath!).readAsBytes(),
        await File(legacyPath).readAsBytes(),
      );

      // Open canonical DB, verify all legacy rows preserved, then insert a new device.
      final db = await SecurityTrustDatabase.open(
        supportDirectoryProvider: () async => supportDir,
        isMacOsOverride: true,
        homeDirectoryOverride: homeDir,
        singleInstance: false,
      );
      try {
        final devices = await db.query('devices');
        final roles = await db.query('roles');
        final audits = await db.query('audit_logs');
        expect(devices.map((r) => r['id']), contains('dev_legacy_1'));
        expect(roles.map((r) => r['id']), contains('role_legacy_custom'));
        expect(audits.length, 1);

        await db.insert('devices', {
          'id': 'dev_new_post_migration',
          'name': 'New iPad',
          'deviceType': 'iPad',
          'ipAddress': '192.168.1.99',
          'linkedUserId': 'usr_legacy',
          'isBlocked': 0,
          'pairedAt': '2026-02-01T10:00:00.000Z',
        });
      } finally {
        await db.close();
      }

      // Idempotent second migration & open preserves post-migration writes.
      final report2 = await SecurityTrustMigrator.migrateIfNeeded(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
      );
      expect(report2.status, SecurityTrustMigrationStatus.alreadyMigrated);

      final db2 = await SecurityTrustDatabase.open(
        supportDirectoryProvider: () async => supportDir,
        isMacOsOverride: true,
        homeDirectoryOverride: homeDir,
        singleInstance: false,
      );
      try {
        final devices = await db2.query('devices');
        expect(
          devices.map((r) => r['id']),
          containsAll(['dev_legacy_1', 'dev_new_post_migration']),
        );
      } finally {
        await db2.close();
      }
    });

    test('upgrades v1 legacy schema to v2 without losing existing rows', () async {
      SqliteRuntime.ensureInitialized();
      final supportDir = Directory(p.join(tempRoot.path, 'support_v1'));
      final homeDir = p.join(tempRoot.path, 'home_v1');
      final legacyPath = AppDatabasePaths.resolveLegacyMacOsSecurityTrustPath(
        isMacOsOverride: true,
        homeDirectoryOverride: homeDir,
      )!;

      await _seedLegacySecurityTrustDb(legacyPath, schemaVersion: 1);

      final db = await SecurityTrustDatabase.open(
        supportDirectoryProvider: () async => supportDir,
        isMacOsOverride: true,
        homeDirectoryOverride: homeDir,
        singleInstance: false,
      );
      try {
        final devices = await db.query('devices');
        expect(devices.map((r) => r['id']), contains('dev_legacy_1'));
        await db.insert('pairing_pins', {
          'pin': '123456',
          'expiresAt': '2026-12-31T23:59:59.000Z',
        });
        final pins = await db.query('pairing_pins');
        expect(pins.length, 1);
      } finally {
        await db.close();
      }
    });

    test('fails closed on conflict when both legacy and canonical exist without receipt', () async {
      SqliteRuntime.ensureInitialized();
      final supportDir = Directory(p.join(tempRoot.path, 'support_conflict'));
      final homeDir = p.join(tempRoot.path, 'home_conflict');
      final legacyPath = AppDatabasePaths.resolveLegacyMacOsSecurityTrustPath(
        isMacOsOverride: true,
        homeDirectoryOverride: homeDir,
      )!;
      final canonicalPath = await AppDatabasePaths.resolveSecurityTrustDbPath(
        supportDirectoryProvider: () async => supportDir,
      );

      await _seedLegacySecurityTrustDb(legacyPath, extraDeviceId: 'dev_from_legacy');
      await _seedLegacySecurityTrustDb(canonicalPath, extraDeviceId: 'dev_from_canonical');

      final legacyBefore = await File(legacyPath).readAsBytes();
      final canonicalBefore = await File(canonicalPath).readAsBytes();

      await expectLater(
        () => SecurityTrustMigrator.migrateIfNeeded(
          canonicalPath: canonicalPath,
          legacyPath: legacyPath,
        ),
        throwsA(
          isA<SecurityTrustMigrationConflictException>().having(
            (e) => e.message,
            'message',
            allOf(contains(legacyPath), contains(canonicalPath)),
          ),
        ),
      );

      expect(await File(legacyPath).readAsBytes(), legacyBefore);
      expect(await File(canonicalPath).readAsBytes(), canonicalBefore);
    });

    test('fails closed if legacy DB is modified after migration', () async {
      SqliteRuntime.ensureInitialized();
      final supportDir = Directory(p.join(tempRoot.path, 'support_diverge'));
      final homeDir = p.join(tempRoot.path, 'home_diverge');
      final legacyPath = AppDatabasePaths.resolveLegacyMacOsSecurityTrustPath(
        isMacOsOverride: true,
        homeDirectoryOverride: homeDir,
      )!;
      final canonicalPath = await AppDatabasePaths.resolveSecurityTrustDbPath(
        supportDirectoryProvider: () async => supportDir,
      );

      await _seedLegacySecurityTrustDb(legacyPath);
      final report = await SecurityTrustMigrator.migrateIfNeeded(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
      );
      expect(report.status, SecurityTrustMigrationStatus.migrated);

      // Mutate legacy DB externally after migration.
      final legacyDb = await databaseFactoryFfi.openDatabase(
        legacyPath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await legacyDb.insert('devices', {
        'id': 'dev_after_migration',
        'name': 'Divergent Device',
        'deviceType': 'Phone',
        'ipAddress': '10.0.0.5',
        'linkedUserId': 'usr_legacy',
        'isBlocked': 0,
        'pairedAt': '2026-03-01T10:00:00.000Z',
      });
      await legacyDb.close();

      await expectLater(
        () => SecurityTrustMigrator.migrateIfNeeded(
          canonicalPath: canonicalPath,
          legacyPath: legacyPath,
        ),
        throwsA(isA<SecurityTrustMigrationConflictException>()),
      );
    });

    test('fails closed on corrupted or empty legacy DB without creating canonical file', () async {
      SqliteRuntime.ensureInitialized();
      final supportDir = Directory(p.join(tempRoot.path, 'support_corrupt'));
      final homeDir = p.join(tempRoot.path, 'home_corrupt');
      final legacyPath = AppDatabasePaths.resolveLegacyMacOsSecurityTrustPath(
        isMacOsOverride: true,
        homeDirectoryOverride: homeDir,
      )!;
      final canonicalPath = await AppDatabasePaths.resolveSecurityTrustDbPath(
        supportDirectoryProvider: () async => supportDir,
      );

      await Directory(p.dirname(legacyPath)).create(recursive: true);
      await File(legacyPath).writeAsString('not a valid sqlite file');

      await expectLater(
        () => SecurityTrustMigrator.migrateIfNeeded(
          canonicalPath: canonicalPath,
          legacyPath: legacyPath,
        ),
        throwsA(isA<SecurityTrustMigrationException>()),
      );
      expect(await File(canonicalPath).exists(), isFalse);
    });

    test('handles concurrent SecurityTrustMigrator calls safely', () async {
      SqliteRuntime.ensureInitialized();
      final supportDir = Directory(p.join(tempRoot.path, 'support_concurrent'));
      final homeDir = p.join(tempRoot.path, 'home_concurrent');
      final legacyPath = AppDatabasePaths.resolveLegacyMacOsSecurityTrustPath(
        isMacOsOverride: true,
        homeDirectoryOverride: homeDir,
      )!;
      final canonicalPath = await AppDatabasePaths.resolveSecurityTrustDbPath(
        supportDirectoryProvider: () async => supportDir,
      );

      await _seedLegacySecurityTrustDb(legacyPath);

      final results = await Future.wait([
        SecurityTrustMigrator.migrateIfNeeded(
          canonicalPath: canonicalPath,
          legacyPath: legacyPath,
        ),
        SecurityTrustMigrator.migrateIfNeeded(
          canonicalPath: canonicalPath,
          legacyPath: legacyPath,
        ),
      ]);

      expect(results[0].status, SecurityTrustMigrationStatus.migrated);
      expect(results[1].status, SecurityTrustMigrationStatus.migrated);
    });

    test('preserves uncommitted WAL frames when legacy security_trust.db has -wal sidecar', () async {
      SqliteRuntime.ensureInitialized();
      final supportDir = Directory(p.join(tempRoot.path, 'support_wal'));
      final homeDir = p.join(tempRoot.path, 'home_wal');
      final legacyPath = AppDatabasePaths.resolveLegacyMacOsSecurityTrustPath(
        isMacOsOverride: true,
        homeDirectoryOverride: homeDir,
      )!;
      final canonicalPath = await AppDatabasePaths.resolveSecurityTrustDbPath(
        supportDirectoryProvider: () async => supportDir,
      );

      // Seed a WAL database and snapshot it while a second connection holds WAL open.
      final walSourcePath = p.join(tempRoot.path, 'wal_source.db');
      await _seedLegacySecurityTrustDb(walSourcePath, includeWal: true);
      final writer = await databaseFactoryFfi.openDatabase(
        walSourcePath,
        options: OpenDatabaseOptions(
          singleInstance: false,
          onConfigure: (db) async => await db.rawQuery('PRAGMA journal_mode = WAL'),
        ),
      );
      final holder = await databaseFactoryFfi.openDatabase(
        walSourcePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await writer.insert('devices', {
        'id': 'dev_from_wal',
        'name': 'WAL iPad',
        'deviceType': 'iPad',
        'ipAddress': '192.168.1.77',
        'linkedUserId': 'usr_legacy',
        'isBlocked': 0,
        'pairedAt': '2026-01-05T00:00:00.000Z',
      });

      await Directory(p.dirname(legacyPath)).create(recursive: true);
      await File(walSourcePath).copy(legacyPath);
      if (await File('$walSourcePath-wal').exists()) {
        await File('$walSourcePath-wal').copy('$legacyPath-wal');
      }
      if (await File('$walSourcePath-shm').exists()) {
        await File('$walSourcePath-shm').copy('$legacyPath-shm');
      }
      await holder.close();
      await writer.close();

      final db = await SecurityTrustDatabase.open(
        supportDirectoryProvider: () async => supportDir,
        isMacOsOverride: true,
        homeDirectoryOverride: homeDir,
        singleInstance: false,
      );
      try {
        final devices = await db.query('devices');
        expect(
          devices.map((d) => d['id']),
          containsAll(['dev_legacy_1', 'dev_from_wal']),
        );
      } finally {
        await db.close();
      }
      expect(await File(canonicalPath).exists(), isTrue);
    });
  });
}
