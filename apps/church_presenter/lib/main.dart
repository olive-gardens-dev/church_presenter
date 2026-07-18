import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:core_engine/core_engine.dart';
import 'package:observability_engine/observability_engine.dart';
import 'package:configuration_engine/configuration_engine.dart'; // Imported

void main() {
  runApp(
    const ProviderScope(
      child: ChurchPresenterApp(),
    ),
  );
}

class ChurchPresenterApp extends StatelessWidget {
  const ChurchPresenterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LEFI Presenter',
      debugShowCheckedModeBanner: false,
      theme: LumenTheme.darkTheme,
      home: const FinalPhaseOneScreen(),
    );
  }
}

class FinalPhaseOneScreen extends ConsumerWidget {
  const FinalPhaseOneScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Wake up background diagnostic daemons
    ref.read(loggingManagerProvider);
    ref.read(metricsManagerProvider);

    // Watch the active state of our dynamic configurations
    final configState = ref.watch(configurationManagerProvider);
    final configManager = ref.read(configurationManagerProvider.notifier);

    final theme = Theme.of(context);

    // Check if the current profile configuration actively locks out editing features
    final isUiLocked = configManager.getBool('ui.lock_editing_panels');

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          Row(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: LumenSidebar(
                  items: [
                    LumenSidebarItem(label: 'Home', icon: Icons.home_rounded, isSelected: true, onTap: () {}),
                    LumenSidebarItem(label: 'Bible', icon: Icons.menu_book_rounded, onTap: () {}),
                    LumenSidebarItem(label: 'Songs', icon: Icons.music_note_rounded, onTap: () {}),
                    LumenSidebarItem(label: 'Presentation', icon: Icons.slideshow_rounded, onTap: () {}),
                  ],
                  bottomWidget: LumenButton(
                    label: 'Profile: ${configState.activeProfile.toUpperCase()}',
                    icon: Icons.tune_rounded,
                    variant: LumenButtonVariant.ghost,
                    onPressed: () {
                      // Alternate between standard global settings and live Service Mode
                      final nextProfile = configState.activeProfile == 'global' ? 'service' : 'global';
                      configManager.switchProfile(nextProfile);
                    },
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: LumenGlassCard(
                    width: 500,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Infrastructure Verified 🚀', style: theme.textTheme.titleLarge),
                            Icon(
                              isUiLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                              color: isUiLocked ? LumenColors.warning : LumenColors.success,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          isUiLocked
                              ? 'Lumen Service Mode Active. The configuration database has successfully frozen the user interface layout.'
                              : 'Global mode active. The relational SQL configuration engine is reading settings live with zero cache lag.',
                          style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            LumenButton(
                              label: isUiLocked ? 'UI Locked' : 'Modify Workspaces',
                              icon: Icons.shield_rounded,
                              variant: isUiLocked ? LumenButtonVariant.secondary : LumenButtonVariant.primary,
                              onPressed: isUiLocked ? null : () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Workspace modified successfully.')),
                                );
                              },
                            ),
                          ],
                        )
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}