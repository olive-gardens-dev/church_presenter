import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:remote_server/remote_server.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite_engine/sqlite_engine.dart';

void main() {
  late Directory tempRoot;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('remote_server_test_');
    SqliteRuntime.resetForTesting();
  });

  tearDown(() async {
    SqliteRuntime.resetForTesting();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('RemoteControlServer opens canonical security_trust.db with WAL, busy_timeout=5000, and closes on stop', () async {
    final supportDir = Directory(p.join(tempRoot.path, 'support'));
    final server = RemoteControlServer(
      supportDirectoryProvider: () async => supportDir,
      isMacOsOverride: false,
    );

    final db = await server.getDatabaseForTesting();
    expect(db.isOpen, isTrue);

    final journalMode = await db.rawQuery('PRAGMA journal_mode');
    final busyTimeout = await db.rawQuery('PRAGMA busy_timeout');
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name='devices'",
    );

    expect(journalMode.first.values.first.toString().toLowerCase(), 'wal');
    expect((busyTimeout.first.values.first as num).toInt(), 5000);
    expect(tables.length, 1);

    await server.stop();
    expect(db.isOpen, isFalse);
  });

  test('RemoteControlServer migrates legacy macOS security_trust.db safely', () async {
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
            'id': 'dev_remote_1',
            'name': 'Stage iPad',
            'deviceType': 'iPad',
            'ipAddress': '192.168.1.25',
            'linkedUserId': 'usr_admin',
            'isBlocked': 0,
            'pairedAt': '2026-01-02T00:00:00.000Z',
          });
        },
      ),
    );
    await legacyDb.close();

    final server = RemoteControlServer(
      supportDirectoryProvider: () async => supportDir,
      isMacOsOverride: true,
      homeDirectoryOverride: homeDir,
    );

    try {
      final db = await server.getDatabaseForTesting();
      final devices = await db.query('devices');
      expect(devices.map((d) => d['id']), contains('dev_remote_1'));
    } finally {
      await server.stop();
    }
  });
}
