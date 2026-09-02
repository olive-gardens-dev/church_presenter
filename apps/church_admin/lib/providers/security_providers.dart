import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:security_engine/security_engine.dart';

// ==========================================
// LOCAL UI MODELS
// ==========================================
class PairedDevice {
  final String deviceId;
  final String deviceName;
  final String deviceType;
  final String ipAddress;
  final String linkedUserId;
  final DateTime pairedAt;
  final bool isBlocked;

  PairedDevice({
    required this.deviceId, required this.deviceName, required this.deviceType,
    required this.ipAddress, required this.linkedUserId, required this.pairedAt, required this.isBlocked,
  });
}

class OperatorRole {
  final String id;
  final String name;
  final List<String> permissions;

  OperatorRole({required this.id, required this.name, required this.permissions});
}

class LocalOperator {
  final String id;
  final String name;
  final String username;
  final String roleId;
  final bool isActive;

  LocalOperator({
    required this.id, required this.name, required this.username, required this.roleId, required this.isActive,
  });
}

class AuditLogDisplay {
  final String command;
  final String deviceId;
  final String operatorId;
  final DateTime timestamp;
  final bool isFlagged;

  AuditLogDisplay(this.command, this.deviceId, this.operatorId, this.timestamp, this.isFlagged);
}

// ==========================================
// THE PROVIDERS & CLOUD SYNC ENGINE
// ==========================================

final deviceTrustManagerProvider = FutureProvider<DeviceTrustManager>((ref) async {
  final manager = DeviceTrustManager();
  await manager.init();
  return manager;
});

final cloudSyncProvider = FutureProvider<CloudSyncManager>((ref) async {
  final localTrustManager = await ref.watch(deviceTrustManagerProvider.future);
  final cloudManager = CloudSyncManager(localTrustManager: localTrustManager);

  await cloudManager.init();

  cloudManager.performFullSync();

  Timer.periodic(const Duration(minutes: 5), (timer) {
    cloudManager.performFullSync();
  });

  return cloudManager;
});

// --- DEVICES ---
class DeviceRosterNotifier extends AsyncNotifier<List<PairedDevice>> {
  Timer? _pollingTimer;

  @override
  Future<List<PairedDevice>> build() async {
    // 🚨 SILENT BACKGROUND POLLING: Updates UI live without manual refresh
    _pollingTimer ??= Timer.periodic(const Duration(seconds: 2), (_) => _refreshBackground());
    ref.onDispose(() => _pollingTimer?.cancel());
    return _fetchDevices();
  }

  Future<List<PairedDevice>> _fetchDevices() async {
    final manager = await ref.watch(deviceTrustManagerProvider.future);
    final rawDevices = await manager.getAllDevicesRaw();

    return rawDevices.map((d) => PairedDevice(
      deviceId: d['id'] as String,
      deviceName: d['name'] as String,
      deviceType: d['deviceType'] as String,
      ipAddress: d['ipAddress'] as String,
      linkedUserId: d['linkedUserId'] as String,
      pairedAt: DateTime.parse(d['pairedAt'] as String),
      isBlocked: (d['isBlocked'] as int) == 1,
    )).toList();
  }

  Future<void> _refreshBackground() async {
    state = AsyncData(await _fetchDevices());
  }

  Future<void> toggleBlock(String deviceId, bool block) async {
    final manager = await ref.read(deviceTrustManagerProvider.future);
    if (block) {
      await manager.blockDevice(deviceId);
    } else {
      await manager.unblockDevice(deviceId);
    }
    await _refreshBackground();

    final cloud = await ref.read(cloudSyncProvider.future);
    cloud.syncDevicesToCloud();
  }

  // 🚨 NEW: Dynamic Role Assignment
  Future<void> assignOperator(String deviceId, String operatorId) async {
    final manager = await ref.read(deviceTrustManagerProvider.future);
    await manager.assignOperatorToDevice(deviceId, operatorId);
    await _refreshBackground();
  }
}
final deviceRosterProvider = AsyncNotifierProvider<DeviceRosterNotifier, List<PairedDevice>>(DeviceRosterNotifier.new);

// --- ROLES ---
class RolesNotifier extends AsyncNotifier<List<OperatorRole>> {
  @override
  Future<List<OperatorRole>> build() async {
    final manager = await ref.watch(deviceTrustManagerProvider.future);
    final rawRoles = await manager.getAllRolesRaw();

    return rawRoles.map((r) => OperatorRole(
      id: r['id'] as String,
      name: r['name'] as String,
      permissions: (r['permissions'] as String).split(','),
    )).toList();
  }

  Future<void> addRole(String name, List<String> permissions) async {
    final manager = await ref.read(deviceTrustManagerProvider.future);
    final newId = 'role_${DateTime.now().millisecondsSinceEpoch}';
    await manager.createRole(newId, name, permissions);
    ref.invalidateSelf();

    final cloud = await ref.read(cloudSyncProvider.future);
    cloud.syncGovernanceToCloud();
  }
}
final rolesProvider = AsyncNotifierProvider<RolesNotifier, List<OperatorRole>>(RolesNotifier.new);

// --- OPERATORS ---
class OperatorsNotifier extends AsyncNotifier<List<LocalOperator>> {
  @override
  Future<List<LocalOperator>> build() async {
    final manager = await ref.watch(deviceTrustManagerProvider.future);
    final rawOps = await manager.getAllOperatorsRaw();

    return rawOps.map((op) => LocalOperator(
      id: op['id'] as String,
      name: op['name'] as String,
      username: op['username'] as String,
      roleId: op['roleId'] as String,
      isActive: (op['isActive'] as int) == 1,
    )).toList();
  }

  Future<void> addOperator(String name, String username, String roleId) async {
    final manager = await ref.read(deviceTrustManagerProvider.future);
    final newId = 'usr_${DateTime.now().millisecondsSinceEpoch}';
    await manager.createOperator(newId, name, username, roleId);
    ref.invalidateSelf();

    final cloud = await ref.read(cloudSyncProvider.future);
    cloud.syncGovernanceToCloud();
  }

  Future<void> toggleStatus(String operatorId, bool currentStatus) async {
    final manager = await ref.read(deviceTrustManagerProvider.future);
    await manager.toggleOperatorStatus(operatorId, !currentStatus);
    ref.invalidateSelf();

    final cloud = await ref.read(cloudSyncProvider.future);
    cloud.syncGovernanceToCloud();
  }
}
final operatorsProvider = AsyncNotifierProvider<OperatorsNotifier, List<LocalOperator>>(OperatorsNotifier.new);

// --- AUDIT LOGS ---
class AuditLogsNotifier extends AsyncNotifier<List<AuditLogDisplay>> {
  Timer? _logTimer;

  @override
  Future<List<AuditLogDisplay>> build() async {
    // 🚨 SILENT BACKGROUND POLLING: Real-time logs as the operator taps!
    _logTimer ??= Timer.periodic(const Duration(seconds: 2), (_) => _refreshBackground());
    ref.onDispose(() => _logTimer?.cancel());
    return _fetchLogs();
  }

  Future<List<AuditLogDisplay>> _fetchLogs() async {
    final manager = await ref.watch(deviceTrustManagerProvider.future);
    final rawLogs = await manager.getAuditLogs(limit: 50);

    return rawLogs.map((log) {
      final isUnauthorized = log['operatorId'] == 'unauthorized';
      return AuditLogDisplay(
        log['command'] as String,
        log['deviceId'] as String,
        log['operatorId'] as String,
        DateTime.parse(log['timestamp'] as String),
        isUnauthorized,
      );
    }).toList();
  }

  Future<void> _refreshBackground() async {
    state = AsyncData(await _fetchLogs());
  }
}
final auditLogsProvider = AsyncNotifierProvider<AuditLogsNotifier, List<AuditLogDisplay>>(AuditLogsNotifier.new);