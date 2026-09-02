import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../managers/device_trust_manager.dart'; // To read local SQLite
import '../models/security_models.dart';

class CloudSyncManager {
  final DeviceTrustManager localTrustManager;
  late FirebaseFirestore _firestore;
  bool _isInitialized = false;

  // The unique ID of this specific Church campus/installation
  final String churchId;

  CloudSyncManager({required this.localTrustManager, this.churchId = 'default_campus'});

  /// Initializes Firebase. Fails gracefully if offline.
  Future<void> init() async {
    try {
      await Firebase.initializeApp();
      _firestore = FirebaseFirestore.instance;
      _isInitialized = true;
      print('☁️ Cloud Sync Engine Initialized.');
    } catch (e) {
      print('⚠️ Cloud Sync Offline: $e');
      _isInitialized = false;
    }
  }

  /// Pushes the local Device Roster to Firestore
  Future<void> syncDevicesToCloud() async {
    if (!_isInitialized) return;

    try {
      final devices = await localTrustManager.getAllDevicesRaw();
      final batch = _firestore.batch();
      final collection = _firestore.collection('churches').doc(churchId).collection('devices');

      for (var d in devices) {
        final docRef = collection.doc(d['id'] as String);
        batch.set(docRef, {
          'name': d['name'],
          'deviceType': d['deviceType'],
          'ipAddress': d['ipAddress'],
          'linkedUserId': d['linkedUserId'],
          'isBlocked': d['isBlocked'] == 1,
          'pairedAt': d['pairedAt'],
          'lastSynced': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      await batch.commit();
      print('☁️ Successfully synced ${devices.length} devices to cloud.');
    } catch (e) {
      print('⚠️ Failed to sync devices: $e');
    }
  }

  /// Pushes the local Operators and Roles to Firestore
  Future<void> syncGovernanceToCloud() async {
    if (!_isInitialized) return;

    try {
      final operators = await localTrustManager.getAllOperatorsRaw();
      final roles = await localTrustManager.getAllRolesRaw();
      final batch = _firestore.batch();

      final opsCollection = _firestore.collection('churches').doc(churchId).collection('operators');
      final rolesCollection = _firestore.collection('churches').doc(churchId).collection('roles');

      // Sync Operators
      for (var op in operators) {
        final docRef = opsCollection.doc(op['id'] as String);
        batch.set(docRef, {
          'name': op['name'],
          'username': op['username'],
          'roleId': op['roleId'],
          'isActive': op['isActive'] == 1,
          'lastSynced': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      // Sync Roles
      for (var role in roles) {
        final docRef = rolesCollection.doc(role['id'] as String);
        batch.set(docRef, {
          'name': role['name'],
          'permissions': (role['permissions'] as String).split(','),
          'lastSynced': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      await batch.commit();
      print('☁️ Successfully synced Governance data to cloud.');
    } catch (e) {
      print('⚠️ Failed to sync governance: $e');
    }
  }

  /// Pushes NEW Audit Logs to Firestore (Only pushes logs that aren't already uploaded)
  Future<void> syncAuditLogsToCloud() async {
    if (!_isInitialized) return;

    try {
      // Get the last 100 logs from SQLite
      final logs = await localTrustManager.getAuditLogs(limit: 100);
      final batch = _firestore.batch();
      final collection = _firestore.collection('churches').doc(churchId).collection('audit_logs');

      for (var log in logs) {
        // Use the SQLite ID as the document ID to prevent duplicates
        final docId = 'log_${log['id']}';
        final docRef = collection.doc(docId);

        batch.set(docRef, {
          'command': log['command'],
          'deviceId': log['deviceId'],
          'operatorId': log['operatorId'],
          'timestamp': log['timestamp'],
        }, SetOptions(merge: true)); // Merge ensures we don't overwrite if it exists
      }

      await batch.commit();
      print('☁️ Successfully synced Audit Logs to cloud.');
    } catch (e) {
      print('⚠️ Failed to sync audit logs: $e');
    }
  }

  /// Triggers a full ecosystem sync
  Future<void> performFullSync() async {
    print('☁️ Starting Full Cloud Sync...');
    await syncDevicesToCloud();
    await syncGovernanceToCloud();
    await syncAuditLogsToCloud();
    print('☁️ Full Cloud Sync Complete.');
  }
}