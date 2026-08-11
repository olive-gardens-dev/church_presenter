import 'dart:async';
import 'package:nsd/nsd.dart' as nsd;

class DiscoveredPresenter {
  final String name;
  final String ipAddress;
  final int port;

  DiscoveredPresenter({
    required this.name,
    required this.ipAddress,
    required this.port,
  });
}

class LanScanner {
  nsd.Discovery? _discovery;
  final StreamController<List<DiscoveredPresenter>> _presentersController = StreamController.broadcast();

  Stream<List<DiscoveredPresenter>> get presentersStream => _presentersController.stream;

  /// Starts scanning the local Wi-Fi for running Church Presenters
  Future<void> startScanning() async {
    if (_discovery != null) return;

    try {
      print('🔍 Scanning local network for Presenters...');
      // 🚨 FIX: Explicitly call the top-level startDiscovery function from the nsd package
      _discovery = await nsd.startDiscovery(
        '_olive._tcp',
        ipLookupType: nsd.IpLookupType.v4,
      );

      // Listen for when a Presenter is found or lost
      _discovery!.addListener(() {
        final presenters = _discovery!.services.map((service) {
          return DiscoveredPresenter(
            name: service.name ?? 'Unknown Presenter',
            ipAddress: service.host ?? '',
            port: service.port ?? 8080,
          );
        }).where((p) => p.ipAddress.isNotEmpty).toList();

        _presentersController.add(presenters);
      });
    } catch (e) {
      print('⚠️ Scanner Error: $e');
    }
  }

  /// Stops scanning to save iPad battery
  Future<void> stopScanning() async {
    if (_discovery != null) {
      // 🚨 FIX: Explicitly call the top-level stopDiscovery function
      await nsd.stopDiscovery(_discovery!);
      _discovery = null;
      print('🛑 Network Scanner Stopped.');
    }
  }
}