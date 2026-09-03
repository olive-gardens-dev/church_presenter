import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/lan_scanner.dart';
import '../services/remote_client_service.dart';
import 'dashboard_screen.dart';

class ConnectionScreen extends ConsumerStatefulWidget {
  const ConnectionScreen({super.key});
  @override
  ConsumerState<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends ConsumerState<ConnectionScreen> {
  final LanScanner _scanner = LanScanner();
  List<DiscoveredPresenter> _presenters = [];
  bool _isScanning = false;
  bool _isAutoConnecting = true; // 🚨 Triggers Auto-Reconnect UI on boot

  @override
  void initState() {
    super.initState();
    _attemptAutoConnect();
  }

  void _attemptAutoConnect() async {
    final success = await ref.read(remoteClientProvider.notifier).tryAutoReconnect();
    if (success && mounted) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const DashboardScreen()));
    } else {
      if (mounted) {
        setState(() => _isAutoConnecting = false);
        _startScanning();
      }
    }
  }

  void _startScanning() async {
    if (!mounted) return;
    setState(() => _isScanning = true);
    _scanner.presentersStream.listen((presenters) {
      if (!mounted) return;
      setState(() {
        _presenters = presenters;
      });
    });
    await _scanner.startScanning();
  }

  void _refreshScan() async {
    await _scanner.stopScanning();
    setState(() {
      _presenters.clear();
    });
    _startScanning();
  }

  @override
  void dispose() {
    _scanner.stopScanning();
    super.dispose();
  }

  void _promptForPin(DiscoveredPresenter presenter) {
    final TextEditingController pinController = TextEditingController();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text('Pair Device', style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Enter the 6-digit PIN shown on ${presenter.name}',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: pinController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                style: const TextStyle(color: Colors.white, fontSize: 24, letterSpacing: 4),
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.black45,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  counterText: "",
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF007AFF)),
              onPressed: () {
                Navigator.pop(context);
                ref.read(remoteClientProvider.notifier).connect(
                    presenter.ipAddress,
                    presenter.port,
                    pinController.text
                );
                _scanner.stopScanning();
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const DashboardScreen()),
                );
              },
              child: const Text('Connect', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isAutoConnecting) {
      return Scaffold(
        backgroundColor: const Color(0xFF000000),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.shield_rounded, color: Color(0xFF007AFF), size: 48),
              SizedBox(height: 24),
              Text('Restoring Trust Connection...', style: TextStyle(color: Colors.white54, fontSize: 16)),
              SizedBox(height: 24),
              CircularProgressIndicator(color: Color(0xFF007AFF)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: const Color(0xFF111111),
        title: const Text('Olive Remote', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white54),
            onPressed: _refreshScan,
          ),
          if (_isScanning)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: SizedBox(
                  width: 20, height: 20,
                  child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2)
              ),
            )
        ],
      ),
      body: _presenters.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Looking for Presenters on Wi-Fi...',
              style: TextStyle(color: Colors.white54, fontSize: 16),
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: _refreshScan,
              icon: const Icon(Icons.search),
              label: const Text('Scan Again'),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFF007AFF)),
            )
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _presenters.length,
        itemBuilder: (context, index) {
          final p = _presenters[index];
          return Card(
            color: const Color(0xFF1E1E1E),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              leading: const Icon(Icons.desktop_mac, color: Colors.white, size: 32),
              title: Text(p.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: Text('${p.ipAddress}:${p.port}', style: const TextStyle(color: Colors.white54)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white54),
              onTap: () => _promptForPin(p),
            ),
          );
        },
      ),
    );
  }
}