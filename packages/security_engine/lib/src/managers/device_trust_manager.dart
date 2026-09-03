import 'dart:math';
import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';
import '../models/security_models.dart';

class DeviceTrustManager {
  final Random _random = Random.secure();
  late Database _db;

  Future<void> init() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    final homeDir = Platform.environment['HOME'];
    if (homeDir == null) throw Exception('Cannot determine HOME directory for secure storage.');

    final lefiAppSupportDir = join(homeDir, 'Library', 'Application Support', 'LEFI');
    await Directory(lefiAppSupportDir).create(recursive: true);

    final path = join(lefiAppSupportDir, 'security_trust.db');

    _db = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
          version: 2,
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

            await db.execute('''
            CREATE TABLE pairing_pins (
              pin TEXT PRIMARY KEY,
              expiresAt TEXT NOT NULL
            )
          ''');

            await db.insert('roles', {
              'id': 'role_super_admin',
              'name': 'Super Admin',
              'permissions': '*',
            });
            await db.insert('operators', {
              'id': 'usr_admin',
              'name': 'System Administrator',
              'username': 'admin',
              'roleId': 'role_super_admin',
              'isActive': 1,
            });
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
          }
      ),
    );
  }

  Future<String> generatePairingPin() async {
    final pin = (_random.nextInt(900000) + 100000).toString();
    final expiresAt = DateTime.now().add(const Duration(minutes: 5)).toIso8601String();

    await _db.insert('pairing_pins', {
      'pin': pin,
      'expiresAt': expiresAt
    }, conflictAlgorithm: ConflictAlgorithm.replace);

    return pin;
  }

  Future<void> deleteDevice(String deviceId) async {
    await _db.delete('devices', where: 'id = ?', whereArgs: [deviceId]);
  }

  Future<void> renameDevice(String deviceId, String newName) async {
    await _db.update('devices', {'name': newName}, where: 'id = ?', whereArgs: [deviceId]);
  }

  Future<void> assignOperatorToDevice(String deviceId, String operatorId) async {
    await _db.update('devices', {'linkedUserId': operatorId}, where: 'id = ?', whereArgs: [deviceId]);
  }

  Future<List<Map<String, dynamic>>> getAllDevicesRaw() async {
    return await _db.query('devices', orderBy: 'pairedAt DESC');
  }

  Future<bool> isDeviceTrusted(String deviceId) async {
    final results = await _db.query('devices', where: 'id = ?', whereArgs: [deviceId]);
    if (results.isEmpty) return false;
    return (results.first['isBlocked'] as int) == 0;
  }

  Future<void> blockDevice(String deviceId) async {
    await _db.update('devices', {'isBlocked': 1}, where: 'id = ?', whereArgs: [deviceId]);
  }

  Future<void> unblockDevice(String deviceId) async {
    await _db.update('devices', {'isBlocked': 0}, where: 'id = ?', whereArgs: [deviceId]);
  }

  Future<List<Map<String, dynamic>>> getAllOperatorsRaw() async {
    return await _db.query('operators');
  }

  Future<List<Map<String, dynamic>>> getAllRolesRaw() async {
    return await _db.query('roles');
  }

  Future<void> createRole(String id, String name, List<String> permissions) async {
    await _db.insert('roles', {
      'id': id,
      'name': name,
      'permissions': permissions.join(','),
    });
  }

  Future<void> createOperator(String id, String name, String username, String roleId) async {
    await _db.insert('operators', {
      'id': id,
      'name': name,
      'username': username,
      'roleId': roleId,
      'isActive': 1,
    });
  }

  Future<void> toggleOperatorStatus(String operatorId, bool isActive) async {
    await _db.update('operators', {'isActive': isActive ? 1 : 0}, where: 'id = ?', whereArgs: [operatorId]);
  }

  Future<AppUser?> getOperator(String userId) async {
    final results = await _db.query('operators', where: 'id = ?', whereArgs: [userId]);
    if (results.isEmpty) return null;

    final row = results.first;
    if ((row['isActive'] as int) == 0) return null;

    return AppUser(
      id: row['id'] as String,
      name: row['name'] as String,
      roleId: row['roleId'] as String,
    );
  }

  Future<void> logAudit(String command, String deviceId, String operatorId) async {
    await _db.insert('audit_logs', {
      'command': command,
      'deviceId': deviceId,
      'operatorId': operatorId,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getAuditLogs({int limit = 100}) async {
    return await _db.query('audit_logs', orderBy: 'timestamp DESC', limit: limit);
  }
}