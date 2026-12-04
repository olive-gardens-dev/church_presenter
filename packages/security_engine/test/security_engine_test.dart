import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:security_engine/security_engine.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite_engine/sqlite_engine.dart';

void main() {
  late Directory tempRoot;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('security_engine_test_');
    SqliteRuntime.resetForTesting();
  });

  tearDown(() async {
    SqliteRuntime.resetForTesting();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('DeviceTrustManager initializes once, supports CRUD, and closes cleanly', () async {
    final supportDir = Directory(p.join(tempRoot.path, 'support'));
    final manager = DeviceTrustManager(
      supportDirectoryProvider: () async => supportDir,
      isMacOsOverride: false,
      singleInstance: false,
    );

    expect(manager.isInitialized, isFalse);
    await expectLater(manager.getAllRolesRaw(), throwsStateError);

    // Concurrent init calls must both succeed cleanly.
    await Future.wait([manager.init(), manager.init()]);
    expect(manager.isInitialized, isTrue);

    final roles = await manager.getAllRolesRaw();
    expect(roles.map((r) => r['id']), contains('role_super_admin'));

    final pin = await manager.generatePairingPin();
    expect(pin.length, 6);

    await manager.createRole('role_stage', 'Stage Operator', ['presentation.next']);
    await manager.createOperator('usr_stage', 'Stage User', 'stage1', 'role_stage');
    final op = await manager.getOperator('usr_stage');
    expect(op?.name, 'Stage User');

    await manager.close();
    expect(manager.isInitialized, isFalse);
    await expectLater(manager.getAllRolesRaw(), throwsStateError);
  });

  test('DeviceTrustManager migrates legacy macOS security_trust.db and fails closed on conflict', () async {
    SqliteRuntime.ensureInitialized();
    final supportDir = Directory(p.join(tempRoot.path, 'support_mig'));
    final homeDir = p.join(tempRoot.path, 'home_mig');
    final legacyPath = AppDatabasePaths.resolveLegacyMacOsSecurityTrustPath(
      isMacOsOverride: true,
      homeDirectoryOverride: homeDir,
    )!;
    await Directory(p.dirname(legacyPath)).create(recursive: true);

    final legacyDb = await databaseFactoryFfi.openDatabase(
      legacyPath,
      options: OpenDatabaseOptions(
        version: 2,
        singleInstance: false,
        onCreate: (db, version) async {
          await db.execute(
            'CREATE TABLE roles (id TEXT PRIMARY KEY, name TEXT NOT NULL, permissions TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE operators (id TEXT PRIMARY KEY, name TEXT NOT NULL, username TEXT UNIQUE NOT NULL, roleId TEXT NOT NULL, isActive INTEGER NOT NULL DEFAULT 1)',
          );
          await db.execute(
            'CREATE TABLE devices (id TEXT PRIMARY KEY, name TEXT NOT NULL, deviceType TEXT NOT NULL, ipAddress TEXT NOT NULL, linkedUserId TEXT NOT NULL, isBlocked INTEGER NOT NULL DEFAULT 0, pairedAt TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE audit_logs (id INTEGER PRIMARY KEY AUTOINCREMENT, command TEXT NOT NULL, deviceId TEXT NOT NULL, operatorId TEXT NOT NULL, timestamp TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE pairing_pins (pin TEXT PRIMARY KEY, expiresAt TEXT NOT NULL)',
          );
          await db.insert('devices', {
            'id': 'dev_preserved',
            'name': 'Preserved iPad',
            'deviceType': 'iPad',
            'ipAddress': '192.168.1.50',
            'linkedUserId': 'usr_admin',
            'isBlocked': 0,
            'pairedAt': '2026-01-10T00:00:00.000Z',
          });
        },
      ),
    );
    await legacyDb.close();

    final manager = DeviceTrustManager(
      supportDirectoryProvider: () async => supportDir,
      isMacOsOverride: true,
      homeDirectoryOverride: homeDir,
      singleInstance: false,
    );
    await manager.init();
    try {
      expect(await manager.isDeviceTrusted('dev_preserved'), isTrue);
      final devices = await manager.getAllDevicesRaw();
      expect(devices.map((d) => d['id']), contains('dev_preserved'));
    } finally {
      await manager.close();
    }

    // Conflict scenario: separate canonical without receipt + legacy present.
    final supportConflict = Directory(p.join(tempRoot.path, 'support_conflict'));
    final conflictCanonical = await AppDatabasePaths.resolveSecurityTrustDbPath(
      supportDirectoryProvider: () async => supportConflict,
    );
    await File(legacyPath).copy(conflictCanonical);

    final conflictManager = DeviceTrustManager(
      supportDirectoryProvider: () async => supportConflict,
      isMacOsOverride: true,
      homeDirectoryOverride: homeDir,
      singleInstance: false,
    );
    await expectLater(
      conflictManager.init(),
      throwsA(isA<SecurityTrustMigrationConflictException>()),
    );
  });
}
