import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:configuration_engine/configuration_engine.dart';

import '../../main.dart';

// Assuming this provider is defined in your main.dart or a routing file
// final workspaceNavigationProvider = StateProvider<int>((ref) => 0);

class GlobalAppBar extends ConsumerWidget {
  const GlobalAppBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentNavIndex = ref.watch(workspaceNavigationProvider);
    final configState = ref.watch(configurationManagerProvider);
    final configManager = ref.read(configurationManagerProvider.notifier);

    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: LumenColors.backgroundDark,
        border: Border(bottom: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Row(
        children: [
          // ==========================================
          // ZONE 1: Mac Native Controls Spacer
          // ==========================================
          // Leaves 80px of empty space for the macOS Red/Yellow/Green traffic lights.
          const SizedBox(width: 80),

          // ==========================================
          // ZONE 2: Core Workspaces
          // ==========================================
          Row(
            children: [
              _buildWorkspaceTab(ref, index: 0, currentIndex: currentNavIndex, icon: Icons.home_rounded, label: 'Home'),
              _buildWorkspaceTab(ref, index: 1, currentIndex: currentNavIndex, icon: Icons.menu_book_rounded, label: 'Bible'),
              _buildWorkspaceTab(ref, index: 2, currentIndex: currentNavIndex, icon: Icons.music_note_rounded, label: 'Songs'),
              _buildWorkspaceTab(ref, index: 3, currentIndex: currentNavIndex, icon: Icons.photo_library_rounded, label: 'Media'),
              _buildWorkspaceTab(ref, index: 4, currentIndex: currentNavIndex, icon: Icons.slideshow_rounded, label: 'Presentation'),
            ],
          ),

          const Spacer(), // Pushes the rest to the right

          // ==========================================
          // ZONE 3: Global Utilities & Configuration
          // ==========================================
          Row(
            children: [
              // Global Search Bar Placeholder
              Container(
                width: 200,
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: LumenColors.surfaceElevatedDark,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white10),
                ),
                child: Row(
                  children: const [
                    Icon(Icons.search_rounded, color: Colors.white54, size: 16),
                    SizedBox(width: 8),
                    Text('Search library...', style: TextStyle(color: Colors.white38, fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(width: 24),

              // Profile Switcher (Global vs Service)
              LumenButton(
                label: configState.activeProfile.toUpperCase(),
                icon: Icons.tune_rounded,
                variant: LumenButtonVariant.ghost,
                onPressed: () {
                  final nextProfile = configState.activeProfile == 'global' ? 'service' : 'global';
                  configManager.switchProfile(nextProfile);
                },
              ),
              const SizedBox(width: 8),

              // Global Settings
              IconButton(
                icon: const Icon(Icons.settings_rounded, color: Colors.white70, size: 20),
                onPressed: () {},
                splashRadius: 20,
              ),
            ],
          ),

          // Divider between Utilities and Output Commands
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            width: 1,
            color: Colors.white10,
          ),

          // ==========================================
          // ZONE 4: Output Command
          // ==========================================
          Row(
            children: [
              _buildOutputToggle('Audience', LumenColors.danger), // Red = Offline
              const SizedBox(width: 24),
              _buildOutputToggle('Stage', LumenColors.success),   // Green = Live
              const SizedBox(width: 24),

              // System Status / Notifications
              Stack(
                alignment: Alignment.topRight,
                children: [
                  const Icon(Icons.notifications_none_rounded, color: Colors.white70, size: 22),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: LumenColors.accentBlue,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 24),
            ],
          ),
        ],
      ),
    );
  }

  /// Builds a clickable, state-aware tab for the main navigation
  Widget _buildWorkspaceTab(WidgetRef ref, {required int index, required int currentIndex, required IconData icon, required String label}) {
    final isActive = index == currentIndex;

    return GestureDetector(
      onTap: () => ref.read(workspaceNavigationProvider.notifier).state = index,
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isActive ? LumenColors.accentBlue : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: isActive ? LumenColors.accentBlue : Colors.white54, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.white : Colors.white54,
                fontSize: 11,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the master output toggles with a colored status indicator
  Widget _buildOutputToggle(String label, Color statusColor) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: statusColor,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: statusColor.withOpacity(0.3),
                blurRadius: 6,
                spreadRadius: 2,
              )
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }
}