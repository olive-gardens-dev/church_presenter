import 'dart:ui';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:sqlite_engine/sqlite_engine.dart';
import 'firebase_options.dart';

import 'screens/dashboard_screen.dart';
import 'screens/content_manager_screen.dart';
import 'screens/user_directory_screen.dart';
import 'screens/role_manager_screen.dart';
import 'screens/device_roster_screen.dart';
import 'screens/audit_log_screen.dart';
import 'screens/feature_control_screen.dart';

import 'providers/security_providers.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SqliteRuntime.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    print("🔥 Firebase initialized successfully.");
  } catch (e) {
    print("⚠️ Firebase initialization failed (check flutterfire configure): $e");
  }

  await windowManager.ensureInitialized();

  WindowOptions windowOptions = WindowOptions(
    size: const Size(1280, 800),
    minimumSize: const Size(1024, 768),
    center: true,
    titleBarStyle: Platform.isMacOS ? TitleBarStyle.hidden : TitleBarStyle.normal,
    backgroundColor: Colors.transparent,
  );

  windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
    runApp(const ProviderScope(child: ChurchAdminApp()));
  });
}

class ChurchAdminApp extends StatelessWidget {
  const ChurchAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Olive Command Center',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'Inter',
        // 🚨 REFERENCE UI: Deep charcoal background (Haulix style)
        scaffoldBackgroundColor: const Color(0xFF131417),
        useMaterial3: true,
      ),
      home: const AdminShell(),
    );
  }
}

// 🚨 NUKED GLASSMORPHISM: Replaced with TonalCard matching reference images
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24.0),
    this.borderRadius = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: const Color(0xFF1C1E24), // Tonal card background
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: const Color(0xFF2B2E36), width: 1.5), // Crisp subtle border
      ),
      child: child,
    );
  }
}

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  int _selectedIndex = 0;

  final List<Widget> _screens = [
    const DashboardScreen(),
    const ContentManagerScreen(),
    const UserDirectoryScreen(),
    const RoleManagerScreen(),
    const DeviceRosterScreen(),
    const AuditLogScreen(),
    const FeatureControlScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(cloudSyncProvider.future);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          if (Platform.isMacOS)
            SizedBox(
              height: 32,
              child: DragToMoveArea(
                child: Container(
                  width: double.infinity,
                  color: Colors.transparent,
                  padding: const EdgeInsets.only(left: 80),
                  alignment: Alignment.centerLeft,
                  child: const Text(
                    'LEFI Command Center',
                    style: TextStyle(
                      color: Color(0xFF8A8F9E),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ),
            ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSidebar(),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 32, 32),
                    child: _screens[_selectedIndex],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 260,
      margin: const EdgeInsets.fromLTRB(24, 0, 16, 32),
      decoration: BoxDecoration(
        color: const Color(0xFF181A1F), // Slightly darker sidebar
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF2B2E36), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2C974), // Muted yellow from reference
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(CupertinoIcons.bolt_horizontal_fill, color: Color(0xFF131417), size: 20),
                ),
                const SizedBox(width: 16),
                const Text('LEFI SYSTEM', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16, letterSpacing: 1.0)),
              ],
            ),
            const SizedBox(height: 40),

            _buildNavItem(0, CupertinoIcons.square_grid_2x2_fill, 'Dashboard'),
            _buildNavItem(1, CupertinoIcons.play_rectangle_fill, 'Media & Content'),
            const Padding(
              padding: EdgeInsets.only(top: 24.0, bottom: 8.0, left: 16.0),
              child: Align(alignment: Alignment.centerLeft, child: Text('OPERATIONS', style: TextStyle(color: Color(0xFF717684), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2))),
            ),
            _buildNavItem(2, CupertinoIcons.person_2_fill, 'User Directory'),
            _buildNavItem(3, CupertinoIcons.lock_shield_fill, 'Role Manager'),
            const Padding(
              padding: EdgeInsets.only(top: 24.0, bottom: 8.0, left: 16.0),
              child: Align(alignment: Alignment.centerLeft, child: Text('INFRASTRUCTURE', style: TextStyle(color: Color(0xFF717684), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2))),
            ),
            _buildNavItem(4, CupertinoIcons.device_desktop, 'Device Roster'),
            _buildNavItem(5, CupertinoIcons.doc_text_fill, 'Audit Logs'),
            _buildNavItem(6, CupertinoIcons.slider_horizontal_3, 'Feature Flags'),

            const Spacer(),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFF131417), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF2B2E36))),
              child: Row(
                children: [
                  const CircleAvatar(radius: 16, backgroundColor: Color(0xFF2B2E36), child: Icon(CupertinoIcons.person_solid, color: Color(0xFF8A8F9E), size: 16)),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Super Admin', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                        Text('Active', style: TextStyle(color: Color(0xFF79D5A0), fontSize: 11, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  const Icon(CupertinoIcons.chevron_down, color: Color(0xFF8A8F9E), size: 14),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _selectedIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2B2E36) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? Colors.white : const Color(0xFF8A8F9E), size: 18),
            const SizedBox(width: 16),
            Text(label, style: TextStyle(color: isSelected ? Colors.white : const Color(0xFF8A8F9E), fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}