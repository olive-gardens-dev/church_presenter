import 'dart:math';
import '../models/security_models.dart';

class PairingSession {
  final String pin;
  final String deviceName;
  final DateTime expiresAt;

  PairingSession({
    required this.pin,
    required this.deviceName,
    required this.expiresAt,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

class DeviceTrustManager {
  // In-memory cache for live pairing requests
  final Map<String, PairingSession> _activePairingRequests = {};

  // Simulated local SQLite storage for trusted devices
  final Map<String, TrustedDevice> _trustedDevices = {};

  final Random _random = Random.secure();

  /// Generates a short-lived 6-digit PIN for a new device requesting to pair.
  String generatePairingPin(String deviceName) {
    // Generate a random 6-digit number
    final pin = (_random.nextInt(900000) + 100000).toString();

    // Create a session that expires in 5 minutes
    final session = PairingSession(
      pin: pin,
      deviceName: deviceName,
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
    );

    _activePairingRequests[pin] = session;
    return pin;
  }

  /// Called by the Admin App when an administrator approves a PIN.
  TrustedDevice? approvePairing(String pin, String userId) {
    final session = _activePairingRequests[pin];

    if (session == null || session.isExpired) {
      _activePairingRequests.remove(pin);
      return null; // Invalid or expired PIN
    }

    // Create the trusted device record
    final deviceId = 'dev_${DateTime.now().millisecondsSinceEpoch}';
    final trustedDevice = TrustedDevice(
      id: deviceId,
      name: session.deviceName,
      linkedUserId: userId,
      pairedAt: DateTime.now(),
    );

    // Save to "database" and clear the pairing request
    _trustedDevices[deviceId] = trustedDevice;
    _activePairingRequests.remove(pin);

    return trustedDevice;
  }

  /// Verifies if a given device ID is known, active, and not revoked.
  bool isDeviceTrusted(String deviceId) {
    final device = _trustedDevices[deviceId];
    if (device == null) return false;
    return !device.isRevoked;
  }

  /// Revokes a device's access immediately.
  void revokeDevice(String deviceId) {
    if (_trustedDevices.containsKey(deviceId)) {
      final device = _trustedDevices[deviceId]!;
      _trustedDevices[deviceId] = TrustedDevice(
        id: device.id,
        name: device.name,
        linkedUserId: device.linkedUserId,
        isRevoked: true, // Lock them out
        pairedAt: device.pairedAt,
      );
    }
  }
}