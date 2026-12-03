import 'dart:math';

import 'package:sqflite/sqflite.dart';
import 'package:sqlite_engine/sqlite_engine.dart';

import '../models/security_models.dart';

class DeviceTrustManager {
  final Random _random = Random.secure();
  final SupportDirectoryProvider? _supportDirectoryProvider;
  final String? _canonicalPathOverride;
  final String? _legacyPathOverride;
  final bool? _isMacOsOverride;
  final String? _homeDirectoryOverride;
  final DatabaseFactory? _databaseFactoryOverride;
  final bool _singleInstance;

  Database? _db;
  Future<void>? _initFuture;

  DeviceTrustManager({
    SupportDirectoryProvider? supportDirectoryProvider,
    String? canonicalPathOverride,
    String? legacyPathOverride,
    bool? isMacOsOverride,
    String? homeDirectoryOverride,
    DatabaseFactory? databaseFactoryOverride,
    bool singleInstance = true,
  })  : _supportDirectoryProvider = supportDirectoryProvider,
        _canonicalPathOverride = canonicalPathOverride,
        _legacyPathOverride = legacyPathOverride,
        _isMacOsOverride = isMacOsOverride,
        _homeDirectoryOverride = homeDirectoryOverride,
        _databaseFactoryOverride = databaseFactoryOverride,
        _singleInstance = singleInstance;

  bool get isInitialized => _db != null && _db!.isOpen;

  Database get _requireDb {
    final db = _db;
    if (db == null || !db.isOpen) {
      throw StateError(
        'DeviceTrustManager is not initialized. Call init() before accessing the database.',
      );
    }
    return db;
  }

  Future<void> init() async {
    if (isInitialized) return;
    if (_initFuture != null) {
      await _initFuture;
      return;
    }

    final future = () async {
      _db = await SecurityTrustDatabase.open(
        supportDirectoryProvider: _supportDirectoryProvider,
        canonicalPathOverride: _canonicalPathOverride,
        legacyPathOverride: _legacyPathOverride,
        isMacOsOverride: _isMacOsOverride,
        homeDirectoryOverride: _homeDirectoryOverride,
        databaseFactoryOverride: _databaseFactoryOverride,
        singleInstance: _singleInstance,
      );
    }();
    _initFuture = future;
    try {
      await future;
    } finally {
      _initFuture = null;
    }
  }

  Future<void> close() async {
    if (_initFuture != null) {
      try {
        await _initFuture;
      } catch (_) {}
    }
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }

  Future<String> generatePairingPin() async {
    final db = _requireDb;
    final pin = (_random.nextInt(900000) + 100000).toString();
    final expiresAt = DateTime.now().add(const Duration(minutes: 5)).toIso8601String();

    await db.insert('pairing_pins', {
      'pin': pin,
      'expiresAt': expiresAt
    }, conflictAlgorithm: ConflictAlgorithm.replace);

    return pin;
  }

  Future<void> deleteDevice(String deviceId) async {
    await _requireDb.delete('devices', where: 'id = ?', whereArgs: [deviceId]);
  }

  Future<void> renameDevice(String deviceId, String newName) async {
    await _requireDb.update('devices', {'name': newName}, where: 'id = ?', whereArgs: [deviceId]);
  }

  Future<void> assignOperatorToDevice(String deviceId, String operatorId) async {
    await _requireDb.update('devices', {'linkedUserId': operatorId}, where: 'id = ?', whereArgs: [deviceId]);
  }

  Future<List<Map<String, dynamic>>> getAllDevicesRaw() async {
    return await _requireDb.query('devices', orderBy: 'pairedAt DESC');
  }

  Future<bool> isDeviceTrusted(String deviceId) async {
    final results = await _requireDb.query('devices', where: 'id = ?', whereArgs: [deviceId]);
    if (results.isEmpty) return false;
    return (results.first['isBlocked'] as int) == 0;
  }

  Future<void> blockDevice(String deviceId) async {
    await _requireDb.update('devices', {'isBlocked': 1}, where: 'id = ?', whereArgs: [deviceId]);
  }

  Future<void> unblockDevice(String deviceId) async {
    await _requireDb.update('devices', {'isBlocked': 0}, where: 'id = ?', whereArgs: [deviceId]);
  }

  Future<List<Map<String, dynamic>>> getAllOperatorsRaw() async {
    return await _requireDb.query('operators');
  }

  Future<List<Map<String, dynamic>>> getAllRolesRaw() async {
    return await _requireDb.query('roles');
  }

  Future<void> createRole(String id, String name, List<String> permissions) async {
    await _requireDb.insert('roles', {
      'id': id,
      'name': name,
      'permissions': permissions.join(','),
    });
  }

  Future<void> createOperator(String id, String name, String username, String roleId) async {
    await _requireDb.insert('operators', {
      'id': id,
      'name': name,
      'username': username,
      'roleId': roleId,
      'isActive': 1,
    });
  }

  Future<void> toggleOperatorStatus(String operatorId, bool isActive) async {
    await _requireDb.update('operators', {'isActive': isActive ? 1 : 0}, where: 'id = ?', whereArgs: [operatorId]);
  }

  Future<AppUser?> getOperator(String userId) async {
    final results = await _requireDb.query('operators', where: 'id = ?', whereArgs: [userId]);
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
    await _requireDb.insert('audit_logs', {
      'command': command,
      'deviceId': deviceId,
      'operatorId': operatorId,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getAuditLogs({int limit = 100}) async {
    return await _requireDb.query('audit_logs', orderBy: 'timestamp DESC', limit: limit);
  }
}
