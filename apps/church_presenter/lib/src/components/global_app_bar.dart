import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:configuration_engine/configuration_engine.dart';
import 'package:output_engine/output_engine.dart';
import 'package:presentation_engine/presentation_engine.dart';
import 'package:rendering_engine/rendering_engine.dart';

// Adjust these imports based on your exact file structure
import '../../main.dart';
import '../../command_center_panel.dart';
import '../../src/controllers/worship_controllers.dart';
import '../../src/controllers/bible_controllers.dart';
import 'package:flutter/services.dart';


import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:configuration_engine/configuration_engine.dart';
import 'package:output_engine/output_engine.dart';
import 'package:presentation_engine/presentation_engine.dart';
import 'package:rendering_engine/rendering_engine.dart';
import 'package:broadcast_engine/broadcast_engine.dart'; // 🚨 FIX: Brought back the OBS engine



class GlobalAppBar extends ConsumerWidget {
  const GlobalAppBar({super.key});

  void _openStudio(BuildContext context, WidgetRef ref) async {
    String liveText = "Select a song or verse\nto preview the theme design.";
    final liveState = ref.read(livePresentationProvider);
    final liveSlides = ref.read(liveGeneratedSlidesProvider);

    if (liveState.content?.type == 'bible' && liveState.content!.masterSections.isNotEmpty) {
      liveText = liveState.content!.masterSections.first.contentRaw
          .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n')
          .replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
    } else if (liveState.content != null && liveSlides.isNotEmpty && liveState.slideIndex >= 0 && liveState.slideIndex < liveSlides.length) {
      liveText = liveSlides[liveState.slideIndex].content
          .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').trim();
    }

    final activeTheme = ref.read(activeAudienceThemeProvider);
    ref.read(editingThemeProvider.notifier).state = activeTheme;

    final initialNodes = activeTheme.layers.map((layer) {
      return DesignNode(
        id: layer.id,
        type: layer.type == LayerType.media ? NodeType.media : NodeType.text,
        name: layer.name,
        x: layer.bounds.x * 1920.0,
        y: layer.bounds.y * 1080.0,
        width: layer.bounds.width * 1920.0,
        height: layer.bounds.height * 1080.0,
        typography: layer.typography,
        mediaPath: layer.type == LayerType.media ? layer.contentBinding : null,
      );
    }).toList();

    ref.read(canvasNodesProvider.notifier).state = initialNodes;
    if (initialNodes.isNotEmpty) {
      ref.read(selectedNodeIdsProvider.notifier).state = {initialNodes.last.id};
    }

    final updatedTheme = await showDialog<PresentationTheme>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ThemeDesignerScreen(previewText: liveText),
        ),
      ),
    );

    if (updatedTheme != null) {
      ref.read(activeAudienceThemeProvider.notifier).state = updatedTheme;
      ref.read(activeObsThemeProvider.notifier).state = updatedTheme;
      ref.invalidate(savedThemesProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentNavIndex = ref.watch(workspaceNavigationProvider);
    final router = ref.watch(outputWindowManagerProvider);
    final isObsActive = ref.watch(isBroadcastActiveProvider); // 🚨 FIX: Watch OBS State

    return Container(
      height: 76,
      padding: const EdgeInsets.only(top: 12),
      decoration: const BoxDecoration(
        color: Color(0xFF222222), // Deep ProPresenter Grey
        border: Border(bottom: BorderSide(color: Colors.black, width: 1)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ==========================================
          // ZONE 1: Mac Native Controls Spacer
          // ==========================================
          const SizedBox(width: 80),

          // ==========================================
          // ZONE 2: Search, Studio & Config
          // ==========================================
          _buildCircleButton(
            icon: Icons.search_rounded,
            label: 'Search',
            onTap: () {},
          ),
          const SizedBox(width: 12),

          _buildPillGroup([
            _PillItem(
              icon: Icons.design_services_rounded,
              label: 'Studio',
              isActive: false,
              onTap: () => _openStudio(context, ref),
            ),
            _PillItem(
              icon: Icons.tune_rounded,
              label: 'Config',
              isActive: false,
              onTap: () {},
            ),
          ]),

          const Spacer(),

          // ==========================================
          // ZONE 3: Core Workspace Navigation
          // ==========================================
          _buildPillGroup([
            _PillItem(
              icon: Icons.home_rounded,
              label: 'Home',
              isActive: currentNavIndex == 0,
              onTap: () => ref.read(workspaceNavigationProvider.notifier).state = 0,
            ),
            _PillItem(
              icon: Icons.menu_book_rounded,
              label: 'Bible',
              isActive: currentNavIndex == 1,
              onTap: () => ref.read(workspaceNavigationProvider.notifier).state = 1,
            ),
            _PillItem(
              icon: Icons.music_note_rounded,
              label: 'Songs',
              isActive: currentNavIndex == 2,
              onTap: () => ref.read(workspaceNavigationProvider.notifier).state = 2,
            ),
            _PillItem(
              icon: Icons.photo_library_rounded,
              label: 'Media',
              isActive: currentNavIndex == 3,
              onTap: () => ref.read(workspaceNavigationProvider.notifier).state = 3,
            ),
            _PillItem(
              icon: Icons.slideshow_rounded,
              label: 'Present',
              isActive: currentNavIndex == 4,
              onTap: () => ref.read(workspaceNavigationProvider.notifier).state = 4,
            ),
          ]),

          const Spacer(),

          // ==========================================
          // ZONE 4: Output Commands & Status
          // ==========================================

          // 🚨 FIX: Re-wired Live OBS Button
          _buildIconSquircle(
            'Live',
            Icons.cell_tower_rounded, // Antenna Icon
            isObsActive ? LumenColors.success : Colors.white54,
                () async {
              final server = ref.read(broadcastServerProvider);
              try {
                if (isObsActive) {
                  await server.stop();
                  ref.read(isBroadcastActiveProvider.notifier).state = false;
                } else {
                  await server.start();
                  ref.read(isBroadcastActiveProvider.notifier).state = true;
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('OBS Server Started! Copied URL to clipboard.', style: TextStyle(color: Colors.white)),
                          backgroundColor: LumenColors.success,
                        )
                    );
                    Clipboard.setData(const ClipboardData(text: 'http://localhost:8080/obs'));
                  }
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('Failed to start OBS Server: $e', style: const TextStyle(color: Colors.white)),
                    backgroundColor: LumenColors.danger,
                  ));
                }
              }
            },
          ),
          const SizedBox(width: 8),

          // 🚨 FIX: Added Musicians and fixed hollow red / solid green rules
          _buildRingSquircle(
              'Audience',
              router.isDisplayActive('audience'),
                  () => ref.read(outputWindowManagerProvider).toggleDisplay('audience')
          ),
          const SizedBox(width: 8),
          _buildRingSquircle(
              'Stage',
              router.isDisplayActive('stage'),
                  () => ref.read(outputWindowManagerProvider).toggleDisplay('stage')
          ),
          const SizedBox(width: 8),
          _buildRingSquircle(
              'Musicians',
              router.isDisplayActive('musicians'),
                  () => ref.read(outputWindowManagerProvider).toggleDisplay('musicians')
          ),
          const SizedBox(width: 8),

          _buildIconSquircle(
            'Status',
            Icons.notifications_rounded, // Bell icon
            Colors.white,
                () {},
          ),
          const SizedBox(width: 16),
        ],
      ),
    );
  }

  /// Circular standalone button (For Search)
  Widget _buildCircleButton({required IconData icon, required String label, required VoidCallback onTap}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white10),
            ),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w600)),
      ],
    );
  }

  /// 🚨 NEW: Builds squircle buttons specifically for icons (Live, Status)
  Widget _buildIconSquircle(String label, IconData icon, Color iconColor, VoidCallback onTap) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 54,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white10),
            ),
            child: Center(
              child: Icon(icon, color: iconColor, size: 20),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w600)),
      ],
    );
  }

  /// 🚨 NEW: Builds the strict Hollow Red (disabled) / Solid Green (enabled) status squircles
  Widget _buildRingSquircle(String label, bool isActive, VoidCallback onTap) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 54,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14), // Squircle look
              border: Border.all(color: Colors.white10),
            ),
            child: Center(
              child: Container(
                width: 16,
                height: 16,
                decoration: isActive
                    ? const BoxDecoration(
                  color: LumenColors.success, // Solid green circle
                  shape: BoxShape.circle,
                )
                    : BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: LumenColors.danger, width: 3.0), // Hollow red outline
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w600)),
      ],
    );
  }

  /// Dark pill wrapping icons
  Widget _buildPillGroup(List<_PillItem> items) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white10),
          ),
          child: Row(
            children: items.map((item) {
              return GestureDetector(
                onTap: item.onTap,
                child: Container(
                  width: 48,
                  height: 28,
                  decoration: BoxDecoration(
                    color: item.isActive ? Colors.white.withOpacity(0.15) : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(item.icon, color: item.isActive ? Colors.white : Colors.white70, size: 18),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: items.map((item) {
            return SizedBox(
              width: 48,
              child: Text(
                item.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: item.isActive ? Colors.white : Colors.white54,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _PillItem {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  _PillItem({required this.icon, required this.label, required this.isActive, required this.onTap});
}