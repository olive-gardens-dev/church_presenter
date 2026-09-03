import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../services/remote_client_service.dart';
import 'connection_screen.dart';
import 'simple_control_screen.dart';
import 'bible_browser_screen.dart';
import 'songs_browser_screen.dart';
import 'media_browser_screen.dart';
import 'output_matrix_screen.dart';
import 'confidence_monitor_screen.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remoteState = ref.watch(remoteClientProvider);

    if (remoteState.isRevoked) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(CupertinoIcons.lock_shield_fill, color: Colors.redAccent, size: 80),
              const SizedBox(height: 24),
              const Text('ACCESS REVOKED', style: TextStyle(color: Colors.redAccent, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2.0)),
              const SizedBox(height: 16),
              const Text('Your device connection has been terminated\nby the System Administrator.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 16, height: 1.5)),
              const SizedBox(height: 48),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.white10, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14)),
                onPressed: () {
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const ConnectionScreen()));
                },
                icon: const Icon(CupertinoIcons.arrow_left_square_fill),
                label: const Text('Return to Scanner', style: TextStyle(fontWeight: FontWeight.bold)),
              )
            ],
          ),
        ),
      );
    }

    final perms = remoteState.permissions;
    final hasAll = perms.contains('*');

    final List<Widget> activeScreens = [];
    final List<BottomNavigationBarItem> activeItems = [];

    void addTab(Widget screen, IconData icon, String label) {
      activeScreens.add(screen);
      activeItems.add(BottomNavigationBarItem(icon: Icon(icon), label: label));
    }

    if (hasAll || perms.any((p) => p.startsWith('presentation.'))) {
      addTab(const SimpleControlScreen(), CupertinoIcons.play_circle_fill, 'Live');
      addTab(const ConfidenceMonitorScreen(), CupertinoIcons.tv, 'Monitor');
    }
    if (hasAll || perms.any((p) => p.startsWith('bible.'))) {
      addTab(const BibleBrowserScreen(), CupertinoIcons.book_fill, 'Bible');
    }
    if (hasAll || perms.any((p) => p.startsWith('song.'))) {
      addTab(const SongsBrowserScreen(), CupertinoIcons.music_note_list, 'Songs');
    }
    if (hasAll || perms.any((p) => p.startsWith('media.'))) {
      addTab(const MediaBrowserScreen(), CupertinoIcons.photo_on_rectangle, 'Media');
    }
    if (hasAll || perms.any((p) => p.startsWith('output.') || p.startsWith('obs.'))) {
      addTab(const OutputMatrixScreen(), CupertinoIcons.slider_horizontal_3, 'Matrix');
    }

    if (activeScreens.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF000000),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(CupertinoIcons.hourglass, color: Colors.white38, size: 48),
              const SizedBox(height: 24),
              const Text(
                  "Your role has no interactive permissions.\nWaiting for Admin assignment...",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white54, height: 1.5, fontSize: 16)
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF007AFF),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                ),
                onPressed: () async {
                  // 🚨 FIX: Visual feedback ensuring the button executes the forced reconnect
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Syncing with Command Center...'), duration: Duration(seconds: 2)),
                  );
                  await ref.read(remoteClientProvider.notifier).refreshPermissions();
                },
                icon: const Icon(CupertinoIcons.refresh),
                label: const Text('Refresh Permissions', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      );
    }

    final safeIndex = _currentIndex < activeScreens.length ? _currentIndex : 0;

    return Scaffold(
      body: activeScreens[safeIndex],
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: const Color(0xFF111111),
        selectedItemColor: const Color(0xFF007AFF),
        unselectedItemColor: Colors.white38,
        type: BottomNavigationBarType.fixed,
        currentIndex: safeIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        items: activeItems,
      ),
    );
  }
}