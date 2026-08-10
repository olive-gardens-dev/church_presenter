import 'package:Olive/src/screens/media_workspace_screen.dart';
import 'package:Olive/src/screens/presentatio_workspace_screen.dart';
import 'package:Olive/src/screens/worship_workspace_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:core_engine/core_engine.dart';
import 'package:observability_engine/observability_engine.dart';
import 'package:configuration_engine/configuration_engine.dart';
import 'package:bible_engine/bible_engine.dart';
import 'package:output_engine/output_engine.dart';
import 'package:presentation_engine/src/ui/theme_designer_screen.dart';
import 'package:window_manager/window_manager.dart'; // Add window_manager

import 'src/components/global_app_bar.dart';
import 'src/screens/bible_workspace_screen.dart';
import 'src/screens/songs_workspace_screen.dart';
import 'command_center_panel.dart';
import 'ServiceTimelinePanel.dart';

final workspaceNavigationProvider = StateProvider<int>((ref) => 0);

final bibleInitializationProvider = FutureProvider<void>((ref) async {
  const targetTranslations = [
    'ENG_KJV', 'TEL_BSI', 'MAL_BSI', 'HIN_BSI', 'TAM_BSI', 'SPA_RV'
  ];
  await ref.read(bibleRepositoryProvider).initialize(targetTranslations);
});

void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  if (args.isNotEmpty && args.first == 'multi_window') {
    final argument = args[2];
    if (argument.startsWith('projector_')) {
      final parts = argument.split('_');
      final displayType = parts[1];

      // Extract the physical hardware ID
      final displayId = parts.length > 2 ? int.tryParse(parts[2]) : null;

      runApp(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ProjectorWindow(displayType: displayType, displayId: displayId),
      ));
      return;
    }
  }

  // 🚨 FIX: Force the main application window to maximize on launch
  await windowManager.ensureInitialized();
  WindowOptions windowOptions = const WindowOptions(
    title: 'Olive Presentation',
    center: true,
    skipTaskbar: false,
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
    await windowManager.maximize(); // This forces it to take up the whole screen
  });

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
      title: 'Olive Presentation',
      debugShowCheckedModeBanner: false,
      theme: LumenTheme.darkTheme,
      home: const EngineInitializationScreen(),
    );
  }
}

class EngineInitializationScreen extends ConsumerWidget {
  const EngineInitializationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initStatus = ref.watch(bibleInitializationProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0F2027),
      body: initStatus.when(
        data: (_) => const PresenterDashboardScreen(),
        loading: () => const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: LumenColors.primary),
              SizedBox(height: 24),
              Text(
                'Mounting Church Platform Databases...',
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),
            ],
          ),
        ),
        error: (error, stack) => Center(
          child: Text(
            'Initialization Failed: $error',
            style: const TextStyle(color: LumenColors.error),
          ),
        ),
      ),
    );
  }
}

class PresenterDashboardScreen extends ConsumerWidget {
  const PresenterDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(loggingManagerProvider);
    ref.read(metricsManagerProvider);

    final currentNavIndex = ref.watch(workspaceNavigationProvider);

    return Scaffold(
      backgroundColor: LumenColors.backgroundDark,
      body: Column(
        children: [
          const GlobalAppBar(),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _buildActiveWorkspace(currentNavIndex),
                ),
                const CommandCenterPanel(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveWorkspace(int index) {
    switch (index) {
      case 0:
        return const HomeWorkspaceScreen();
      case 1:
        return const BibleWorkspaceScreen();
      case 2:
        return const WorshipWorkspaceScreen();
      case 3:
        return const MediaWorkspaceScreen();
      case 4:
        return const PresentationWorkspaceScreen();

    // case 4:
    //   return const ThemeDesignerScreen();
      default:
        return const SizedBox.shrink();
    }
  }
}

// -----------------------------------------
// Core Workspaces
// -----------------------------------------

class HomeWorkspaceScreen extends StatefulWidget {
  const HomeWorkspaceScreen({super.key});

  @override
  State<HomeWorkspaceScreen> createState() => _HomeWorkspaceScreenState();
}

class _HomeWorkspaceScreenState extends State<HomeWorkspaceScreen> {
  int _activeLiveSlideIndex = 2;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const ServiceTimelinePanel(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildPresentationHeader('Good Grace', '04:30', Icons.music_note_rounded),
                const SizedBox(height: 16),
                Expanded(
                  child: GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      childAspectRatio: 16 / 9,
                    ),
                    itemCount: 8,
                    itemBuilder: (context, index) {
                      return _buildSlideCard(index);
                    },
                  ),
                ),
                _buildLocalGridControls(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPresentationHeader(String title, String duration, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: LumenColors.surfaceElevatedDark,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white70, size: 20),
          const SizedBox(width: 12),
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(width: 16),
          Text(duration, style: const TextStyle(color: Colors.white38, fontSize: 12)),
          const Spacer(),
          const Icon(Icons.timer_rounded, color: Colors.white54, size: 18),
          const SizedBox(width: 16),
          const Icon(Icons.movie_creation_rounded, color: Colors.white54, size: 18),
          const SizedBox(width: 16),
          const Icon(Icons.edit_document, color: Colors.white54, size: 18),
          const SizedBox(width: 16),
          const Icon(Icons.account_tree_rounded, color: Colors.white54, size: 18),
          const SizedBox(width: 16),
          const Icon(Icons.my_location_rounded, color: Colors.white54, size: 18),
        ],
      ),
    );
  }

  Widget _buildSlideCard(int index) {
    final isLive = _activeLiveSlideIndex == index;
    final isChorus = index == 2 || index == 3;
    final groupColor = isChorus ? LumenColors.danger : LumenColors.accentBlue;
    final groupName = isChorus ? 'Chorus' : 'Verse 1';
    final hotkey = isChorus ? 'C' : 'V';

    final lyrics = isChorus
        ? "DON'T LET YOUR HEART BE TROUBLED\nHOLD YOUR HEAD UP HIGH"
        : "PEOPLE COME TOGETHER\nSTRANGE AS NEIGHBOURS, OUR BLOOD IS ONE";

    return GestureDetector(
      onTap: () {
        setState(() {
          _activeLiveSlideIndex = index;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          boxShadow: isLive ? [
            BoxShadow(
              color: groupColor.withOpacity(0.6),
              blurRadius: 15,
              spreadRadius: 2,
            )
          ] : [],
          border: Border.all(
            color: isLive ? groupColor : Colors.white10,
            width: isLive ? 3 : 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            children: [
              Container(color: Colors.black45),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Text(
                    lyrics,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: LumenColors.accentAmber,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    hotkey,
                    style: const TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  color: groupColor.withOpacity(0.9),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${index + 1}  $groupName',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                      if (isLive)
                        const Icon(Icons.visibility_rounded, color: Colors.white, size: 12),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocalGridControls() {
    return Container(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        children: [
          const Icon(Icons.add, color: Colors.white54, size: 20),
          const SizedBox(width: 16),
          const Icon(Icons.play_arrow_rounded, color: Colors.white54, size: 20),
          const SizedBox(width: 8),
          const Icon(Icons.stop_rounded, color: Colors.white54, size: 20),
          const Spacer(),
          const Icon(Icons.grid_view_rounded, color: Colors.white54, size: 18),
          const SizedBox(width: 12),
          const Icon(Icons.format_size_rounded, color: Colors.white54, size: 18),
          const SizedBox(width: 12),
          SizedBox(
            width: 100,
            child: SliderTheme(
              data: SliderThemeData(
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                trackHeight: 2,
                activeTrackColor: LumenColors.accentBlue,
                inactiveTrackColor: Colors.white24,
                thumbColor: Colors.white,
              ),
              child: Slider(value: 0.6, onChanged: (v) {}),
            ),
          ),
        ],
      ),
    );
  }
}