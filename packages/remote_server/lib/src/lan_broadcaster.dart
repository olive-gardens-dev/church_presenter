// 🚨 FIX: Scoped the nsd import to prevent namespace collisions
import 'package:nsd/nsd.dart' as nsd;
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

class LanBroadcaster {
  nsd.Registration? _registration;

  /// Starts advertising the Presenter on the local network
  Future<void> startAdvertising(int port, String presenterName) async {
    if (_registration != null) return;

    try {
      // 🚨 FIX: Explicitly use nsd.Service
      final service = nsd.Service(
        name: presenterName,
        type: '_olive._tcp', // Our custom unique service identifier
        port: port,
        txt: {
          'version': Uint8List.fromList(utf8.encode('1.0')),
          'app': Uint8List.fromList(utf8.encode('church_presenter')),
          'os': Uint8List.fromList(utf8.encode(Platform.operatingSystem)),
        },
      );

      // 🚨 FIX: Explicitly use nsd.register
      _registration = await nsd.register(service);
      print('📡 mDNS Broadcaster Active: "$presenterName" is visible on port $port');
    } catch (e) {
      print('⚠️ mDNS Broadcast Failed: $e');
    }
  }

  /// Stops advertising
  Future<void> stop() async {
    if (_registration != null) {
      // 🚨 FIX: Explicitly use nsd.unregister
      await nsd.unregister(_registration!);
      _registration = null;
      print('🛑 mDNS Broadcaster Stopped.');
    }
  }
}