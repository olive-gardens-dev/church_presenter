import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:output_engine/output_engine.dart';
import 'package:presentation_engine/presentation_engine.dart';
import 'package:rendering_engine/rendering_engine.dart';
import 'package:songs_engine/song_engine.dart';
import 'package:video_player/video_player.dart';
import 'package:intl/intl.dart';
import 'package:broadcast_engine/broadcast_engine.dart';
import 'src/controllers/worship_controllers.dart';
import 'src/controllers/bible_controllers.dart';

// 🚨 BUG 5 FIX: Import the global tab navigation provider and the Quick Jump Signal
import 'main.dart' show workspaceNavigationProvider;
import 'src/screens/bible_workspace_screen.dart' show bibleQuickJumpSignalProvider;

final defaultAudienceTheme = PresentationTheme(
  id: 'default_audience',
  name: 'Default Audience Theme',
  category: 'worship',
  canvasBackgroundColor: 0x00000000,
  layers: [
    ThemeLayer(
      id: 'main_text',
      name: 'Main Text',
      type: LayerType.text,
      contentBinding: 'lyrics_current',
      bounds: const LayoutBounds(x: 0.05, y: 0.05, width: 0.90, height: 0.90),
      zIndex: 10,
      typography: const TypographyConfig(
        fontFamily: 'Roboto',
        maxSize: 120.0,
        minSize: 30.0,
        hasStroke: true,
        hasShadow: true,
      ),
    ),
  ],
);

final defaultObsTheme = PresentationTheme(
  id: 'default_obs',
  name: 'Default OBS Lower Third Theme',
  category: 'worship',
  canvasBackgroundColor: 0x00000000,
  layers: [
    ThemeLayer(
      id: 'main_text',
      name: 'Main Lyrics',
      type: LayerType.text,
      contentBinding: 'lyrics_current',
      bounds: const LayoutBounds(x: 0.05, y: 0.70, width: 0.90, height: 0.25),
      zIndex: 10,
      typography: const TypographyConfig(
        fontFamily: 'Roboto',
        maxSize: 80.0,
        minSize: 24.0,
        hasStroke: true,
        hasShadow: true,
      ),
    ),
  ],
);

final activeAudienceThemeProvider = StateProvider<PresentationTheme>((ref) => defaultAudienceTheme);
final activeObsThemeProvider = StateProvider<PresentationTheme>((ref) => defaultObsTheme);

final savedThemesProvider = FutureProvider.autoDispose<List<PresentationTheme>>((ref) async {
  return await ref.read(themeRepositoryProvider).getAllThemes();
});

class CommandCenterPanel extends ConsumerStatefulWidget {
  const CommandCenterPanel({super.key});

  @override
  ConsumerState<CommandCenterPanel> createState() => _CommandCenterPanelState();
}

class _CommandCenterPanelState extends ConsumerState<CommandCenterPanel> {
  int _activeTabIndex = 5;
  String _selectedPreviewScreen = 'audience';

  VideoPlayerController? _livePreviewController;
  String? _currentLiveBgPath;
  String _lastDispatchedJson = '';

  String _localIpAddress = 'localhost';

  @override
  void initState() {
    super.initState();
    _fetchLocalIpAddress();
  }

  Future<void> _fetchLocalIpAddress() async {
    try {
      final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
      for (var interface in interfaces) {
        if (interface.name.contains('en') || interface.name.contains('wlan') || interface.name.contains('eth')) {
          for (var addr in interface.addresses) {
            if (!addr.isLoopback) {
              if (mounted) {
                setState(() => _localIpAddress = addr.address);
              }
              return;
            }
          }
        }
      }
      for (var interface in interfaces) {
        for (var addr in interface.addresses) {
          if (!addr.isLoopback) {
            if (mounted) {
              setState(() => _localIpAddress = addr.address);
            }
            return;
          }
        }
      }
    } catch (e) {
      // Failsafe fallback to localhost
    }
  }

  @override
  void dispose() {
    _livePreviewController?.pause().then((_) => _livePreviewController?.dispose());
    super.dispose();
  }

  void _dispatchToProjectors() {
    final liveState = ref.read(livePresentationProvider);
    final liveSlides = ref.read(liveGeneratedSlidesProvider);
    final currentFont = ref.read(presentationFontProvider);
    final fontSize = ref.read(presentationFontSizeProvider);
    final fontColor = ref.read(presentationFontColorProvider);
    final shadowIntensity = ref.read(presentationShadowIntensityProvider);
    final router = ref.read(outputWindowManagerProvider);

    final liveMediaAsync = ref.read(liveContentMediaProvider);
    final bgMedia = liveMediaAsync.valueOrNull?.where((m) => m.isBackground).firstOrNull;
    final physicalMediaPath = bgMedia?.filePath;

    final audienceTheme = ref.read(activeAudienceThemeProvider);
    final obsTheme = ref.read(activeObsThemeProvider);

    String previewText = '';
    String? referenceText;

    if (liveState.content?.type == 'bible') {
      if (liveState.content!.masterSections.isNotEmpty) {
        previewText = liveState.content!.masterSections.first.contentRaw
            .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n')
            .replaceAll(RegExp(r'[\r\n]+'), ' ')
            .trim();
        referenceText = liveState.content!.title;
      }
    } else if (liveState.content != null && liveSlides.isNotEmpty && liveState.slideIndex >= 0 && liveState.slideIndex < liveSlides.length) {
      previewText = liveSlides[liveState.slideIndex].content
          .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n')
          .trim();
    }

    String cleanText = previewText.replaceAll(RegExp(r'\[.*?\]'), '').replaceAll('  ', ' ').trim();
    String stageText = previewText;

    String finalAudienceText = cleanText;
    String? finalAudienceRef = referenceText;

    if (referenceText != null && referenceText.isNotEmpty) {
      final hasRefLayer = audienceTheme.layers.any((l) => l.contentBinding == 'scripture_reference');
      if (!hasRefLayer) {
        finalAudienceText = '$referenceText\n$cleanText';
        finalAudienceRef = null;
      }
    }

    String finalObsText = cleanText;
    String? finalObsRef = referenceText;

    if (referenceText != null && referenceText.isNotEmpty) {
      final hasRefLayer = obsTheme.layers.any((l) => l.contentBinding == 'scripture_reference');
      if (!hasRefLayer) {
        finalObsText = '$referenceText\n$cleanText';
        finalObsRef = null;
      }
    }

    String finalStageText = stageText;
    String? finalStageRef = referenceText;
    if (referenceText != null && referenceText.isNotEmpty) {
      final hasRefLayer = audienceTheme.layers.any((l) => l.contentBinding == 'scripture_reference');
      if (!hasRefLayer) {
        finalStageText = '$referenceText\n$stageText';
        finalStageRef = null;
      }
    }

    final audiencePayload = RenderPayload(
      contentText: finalAudienceText,
      referenceText: finalAudienceRef,
      mediaPath: physicalMediaPath,
      isBlack: liveState.isBlack,
      theme: audienceTheme.toMap(),
      fontName: currentFont,
      fontSize: fontSize,
      fontColorValue: fontColor,
      shadowIntensity: shadowIntensity,
    );

    final obsPayload = RenderPayload(
      contentText: finalObsText,
      referenceText: finalObsRef,
      mediaPath: null,
      isBlack: liveState.isBlack,
      theme: obsTheme.toMap(),
      fontName: currentFont,
      fontSize: fontSize,
      fontColorValue: fontColor,
      shadowIntensity: shadowIntensity,
    );

    final stagePayload = RenderPayload(
      contentText: finalStageText,
      referenceText: finalStageRef,
      mediaPath: physicalMediaPath,
      isBlack: liveState.isBlack,
      theme: audienceTheme.toMap(),
      fontName: currentFont,
      fontSize: fontSize,
      fontColorValue: fontColor,
      shadowIntensity: shadowIntensity,
    );

    final audienceJsonStr = audiencePayload.toJson();
    final obsJsonStr = obsPayload.toJson();
    final combinedHash = audienceJsonStr + obsJsonStr;

    if (_lastDispatchedJson == combinedHash) return;
    _lastDispatchedJson = combinedHash;

    final isObsActive = ref.read(isBroadcastActiveProvider);
    if (isObsActive) {
      ref.read(broadcastServerProvider).broadcastPayload(obsPayload.toJson());
    }

    Future.microtask(() {
      if (liveState.content?.type == 'bible') {
        final routing = ref.read(scriptureRoutingProvider);
        if (routing['audience'] == true && router.isDisplayActive('audience')) router.dispatchPayload('audience', audiencePayload);
        if (routing['stage'] == true && router.isDisplayActive('stage')) router.dispatchPayload('stage', audiencePayload);
        if (routing['musicians'] == true && router.isDisplayActive('musicians')) router.dispatchPayload('musicians', audiencePayload);
      } else {
        if (router.isDisplayActive('audience')) router.dispatchPayload('audience', audiencePayload);
        if (router.isDisplayActive('stage')) router.dispatchPayload('stage', stagePayload);
        if (router.isDisplayActive('musicians')) router.dispatchPayload('musicians', stagePayload);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final liveMediaAsync = ref.watch(liveContentMediaProvider);
    final bgMedia = liveMediaAsync.valueOrNull?.where((m) => m.isBackground).firstOrNull;
    final targetPath = bgMedia?.filePath;

    if (targetPath != _currentLiveBgPath) {
      _currentLiveBgPath = targetPath;

      if (_livePreviewController != null) {
        _livePreviewController!.pause();
        _livePreviewController!.dispose();
        _livePreviewController = null;
      }

      if (targetPath != null) {
        final lower = targetPath.toLowerCase();
        if (lower.endsWith('.mp4') || lower.endsWith('.m4v') || lower.endsWith('.mov')) {
          _livePreviewController = VideoPlayerController.file(File(targetPath))
            ..initialize().then((_) {
              if (mounted) {
                _livePreviewController!.setLooping(true);
                _livePreviewController!.setVolume(0.0);
                setState(() {
                  _livePreviewController!.play();
                });
              }
            }).catchError((_) {
              if (mounted) setState(() {});
            });
        }
      } else {
        if (mounted) setState(() {});
      }
    }

    ref.listen(liveContentMediaProvider, (_, __) => _dispatchToProjectors());
    ref.listen(livePresentationProvider, (_, __) => _dispatchToProjectors());
    ref.listen(liveGeneratedSlidesProvider, (_, __) => _dispatchToProjectors());
    ref.listen(presentationFontProvider, (_, __) => _dispatchToProjectors());
    ref.listen(presentationFontSizeProvider, (_, __) => _dispatchToProjectors());
    ref.listen(presentationFontColorProvider, (_, __) => _dispatchToProjectors());
    ref.listen(presentationShadowIntensityProvider, (_, __) => _dispatchToProjectors());
    ref.listen(activeAudienceThemeProvider, (_, __) => _dispatchToProjectors());
    ref.listen(activeObsThemeProvider, (_, __) => _dispatchToProjectors());

    return Container(
      width: 400,
      decoration: const BoxDecoration(
        color: LumenColors.surfaceDark,
        border: Border(left: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Column(
        children: [
          _buildSection1GlobalHeader(),
          _buildSection2And3PreviewAndLayers(),
          _buildSection4TransportControls(),
          _buildSection5Palettes(),
          _buildSection6ActivePalette(),
          _buildSection7Footer(),
        ],
      ),
    );
  }

  Widget _buildSection1GlobalHeader() {
    final isObsActive = ref.watch(isBroadcastActiveProvider);

    if (!isObsActive) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: 'http://$_localIpAddress:8080/obs'));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('OBS URL Copied: http://$_localIpAddress:8080/obs', style: const TextStyle(color: Colors.white)),
                  backgroundColor: LumenColors.success,
                  duration: const Duration(seconds: 3),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: LumenColors.accentBlue.withOpacity(0.2),
                border: Border.all(color: LumenColors.accentBlue),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: const [
                  Icon(Icons.copy_rounded, color: LumenColors.accentBlue, size: 14),
                  SizedBox(width: 6),
                  Text('Copy OBS URL', style: TextStyle(color: LumenColors.accentBlue, fontSize: 11, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
  void _showHardwareRoutingDialog(BuildContext context, OutputWindowManager router) {
    router.refreshDisplays();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: LumenColors.surfaceElevatedDark,
        title: const Text('Hardware Display Routing', style: TextStyle(color: Colors.white, fontSize: 16)),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: router.availableDisplays.map((display) {
              final isMain = display.id == router.availableDisplays.first.id;
              final currentFeed = router.routingTable[display.id.toString()] ?? 'none';

              // 🚨 THE FIX: Pull the actual hardware name from the OS via screen_retriever
              // If the OS fails to provide a name, it gracefully falls back to the default labels.
              final String hardwareName = (display.name != null && display.name!.trim().isNotEmpty)
                  ? display.name!
                  : (isMain ? 'Built-in Display' : 'External Monitor');

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: LumenColors.surfaceDark,
                    border: Border.all(color: Colors.white10),
                    borderRadius: BorderRadius.circular(8)
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Renders the actual monitor name (e.g., "Mi TV" or "27G4")
                        Text(hardwareName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        Text('${display.size.width.toInt()}x${display.size.height.toInt()}', style: const TextStyle(color: Colors.white38, fontSize: 12)),
                      ],
                    ),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: currentFeed,
                        dropdownColor: LumenColors.backgroundDark,
                        style: const TextStyle(color: LumenColors.accentBlue, fontSize: 13, fontWeight: FontWeight.bold),
                        items: const [
                          DropdownMenuItem(value: 'none', child: Text('Unassigned')),
                          DropdownMenuItem(value: 'audience', child: Text('Audience')),
                          DropdownMenuItem(value: 'stage', child: Text('Stage Display')),
                          DropdownMenuItem(value: 'musicians', child: Text('Musicians')),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            router.assignDisplay(display, value);
                            Navigator.pop(context);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
  // void _showHardwareRoutingDialog(BuildContext context, OutputWindowManager router) {
  //   router.refreshDisplays();
  //
  //   showDialog(
  //     context: context,
  //     builder: (context) => AlertDialog(
  //       backgroundColor: LumenColors.surfaceElevatedDark,
  //       title: const Text('Hardware Display Routing', style: TextStyle(color: Colors.white, fontSize: 16)),
  //       content: SizedBox(
  //         width: 400,
  //         child: Column(
  //           mainAxisSize: MainAxisSize.min,
  //           children: router.availableDisplays.map((display) {
  //             final isMain = display.id == router.availableDisplays.first.id;
  //             final currentFeed = router.routingTable[display.id.toString()] ?? 'none';
  //
  //             return Container(
  //               margin: const EdgeInsets.only(bottom: 12),
  //               padding: const EdgeInsets.all(12),
  //               decoration: BoxDecoration(
  //                   color: LumenColors.surfaceDark,
  //                   border: Border.all(color: Colors.white10),
  //                   borderRadius: BorderRadius.circular(8)
  //               ),
  //               child: Row(
  //                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //                 children: [
  //                   Column(
  //                     crossAxisAlignment: CrossAxisAlignment.start,
  //                     children: [
  //                       Text(isMain ? 'Built-in Display' : 'External Monitor', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
  //                       Text('${display.size.width.toInt()}x${display.size.height.toInt()}', style: const TextStyle(color: Colors.white38, fontSize: 12)),
  //                     ],
  //                   ),
  //                   DropdownButtonHideUnderline(
  //                     child: DropdownButton<String>(
  //                       value: currentFeed,
  //                       dropdownColor: LumenColors.backgroundDark,
  //                       style: const TextStyle(color: LumenColors.accentBlue, fontSize: 13, fontWeight: FontWeight.bold),
  //                       items: const [
  //                         DropdownMenuItem(value: 'none', child: Text('Unassigned')),
  //                         DropdownMenuItem(value: 'audience', child: Text('Audience')),
  //                         DropdownMenuItem(value: 'stage', child: Text('Stage Display')),
  //                         DropdownMenuItem(value: 'musicians', child: Text('Musicians')),
  //                       ],
  //                       onChanged: (value) {
  //                         if (value != null) {
  //                           router.assignDisplay(display, value);
  //                           Navigator.pop(context);
  //                         }
  //                       },
  //                     ),
  //                   ),
  //                 ],
  //               ),
  //             );
  //           }).toList(),
  //         ),
  //       ),
  //     ),
  //   );
  // }

  Widget _buildSection2And3PreviewAndLayers() {
    final liveState = ref.watch(livePresentationProvider);
    final liveSlides = ref.watch(liveGeneratedSlidesProvider);
    final currentFont = ref.watch(presentationFontProvider);
    final router = ref.watch(outputWindowManagerProvider);

    final fontSize = ref.watch(presentationFontSizeProvider);
    final fontColor = ref.watch(presentationFontColorProvider);
    final shadowIntensity = ref.watch(presentationShadowIntensityProvider);

    String previewText = '';
    String? referenceText;

    if (liveState.content?.type == 'bible') {
      if (liveState.content!.masterSections.isNotEmpty) {
        previewText = liveState.content!.masterSections.first.contentRaw
            .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n')
            .replaceAll(RegExp(r'[\r\n]+'), ' ')
            .trim();
        referenceText = liveState.content!.title;
      }
    } else if (liveState.content != null && liveSlides.isNotEmpty && liveState.slideIndex >= 0 && liveState.slideIndex < liveSlides.length) {
      previewText = liveSlides[liveState.slideIndex].content.replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').trim();
    }

    String stageText = previewText;
    String cleanText = previewText.replaceAll(RegExp(r'\[.*?\]'), '').replaceAll('  ', ' ').trim();

    String finalPreviewText = cleanText;
    String? finalPreviewRef = referenceText;
    PresentationTheme previewTheme = ref.watch(activeAudienceThemeProvider);

    String? previewMediaPath = _currentLiveBgPath;
    VideoPlayerController? previewVideoController = _livePreviewController;

    if (_selectedPreviewScreen == 'obs') {
      finalPreviewText = cleanText;
      previewTheme = ref.watch(activeObsThemeProvider);
      previewMediaPath = null;
      previewVideoController = null;
    } else if (_selectedPreviewScreen == 'audience') {
      finalPreviewText = cleanText;
      previewTheme = ref.watch(activeAudienceThemeProvider);
    } else {
      finalPreviewText = stageText;
      previewTheme = ref.watch(activeAudienceThemeProvider);
    }

    if (finalPreviewRef != null && finalPreviewRef.isNotEmpty) {
      if (!previewTheme.layers.any((l) => l.contentBinding == 'scripture_reference')) {
        finalPreviewText = '$finalPreviewRef\n$finalPreviewText';
        finalPreviewRef = null;
      }
    }

    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white24, width: 1),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: Stack(
              children: [

                if (_selectedPreviewScreen == 'obs')
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _CheckerboardPainter(),
                    ),
                  ),

                if (previewVideoController != null && previewVideoController.value.isInitialized)
                  Positioned.fill(
                    child: SizedBox.expand(
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: previewVideoController.value.size.width,
                          height: previewVideoController.value.size.height,
                          child: VideoPlayer(previewVideoController),
                        ),
                      ),
                    ),
                  ),

                Positioned.fill(
                  child: SlideRenderer(
                    contentText: finalPreviewText,
                    referenceText: finalPreviewRef,
                    mediaPath: previewVideoController != null ? null : previewMediaPath,
                    videoController: null,
                    fontName: currentFont,
                    isCompact: false,
                    fontSize: fontSize,
                    fontColorValue: fontColor,
                    shadowIntensity: shadowIntensity,
                    theme: previewTheme,
                  ),
                ),

                Positioned(
                  left: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedPreviewScreen,
                        dropdownColor: LumenColors.surfaceElevatedDark,
                        icon: const Icon(Icons.arrow_drop_down, color: Colors.white54, size: 14),
                        isDense: true,
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                        items: const [
                          DropdownMenuItem(value: 'audience', child: Text('AUDIENCE')),
                          DropdownMenuItem(value: 'stage', child: Text('STAGE DISPLAY')),
                          DropdownMenuItem(value: 'obs', child: Text('OBS STREAM')),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedPreviewScreen = val);
                          }
                        },
                      ),
                    ),
                  ),
                ),

                Positioned(
                  left: 8,
                  bottom: 8,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _buildAudioMeter(0.6),
                      const SizedBox(width: 4),
                      _buildAudioMeter(0.7),
                    ],
                  ),
                ),
                Positioned(
                  left: 32,
                  bottom: 8,
                  child: InkOnce(
                    onTap: () => _showHardwareRoutingDialog(context, router),
                    child: Row(
                      children: const [
                        Icon(Icons.settings_input_hdmi_rounded, color: Colors.white70, size: 14),
                        SizedBox(width: 4),
                        Text('DISPLAYS', style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  bottom: 8,
                  child: Container(
                    width: 40,
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildClearIcon(Icons.music_note_rounded),
                        _buildClearIcon(Icons.send_rounded),
                        _buildClearIcon(Icons.layers_rounded),
                        _buildClearIcon(Icons.campaign_rounded),
                        _buildClearIcon(Icons.slideshow_rounded),
                        _buildClearIcon(Icons.image_rounded),
                        _buildClearIcon(Icons.videocam_rounded),
                        InkWell(
                          onTap: () => ref.read(livePresentationProvider.notifier).clearAudience(),
                          child: Container(
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: LumenColors.danger),
                            padding: const EdgeInsets.all(4),
                            child: const Icon(Icons.close_rounded, color: Colors.white, size: 16),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAudioMeter(double fill) {
    return Container(
      width: 6,
      height: 60,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [LumenColors.success, LumenColors.warning, LumenColors.danger],
          stops: [0.0, 0.7, 1.0],
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
        ),
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }

  Widget _buildClearIcon(IconData icon) {
    return Icon(icon, color: Colors.white70, size: 16);
  }

  Widget _buildSection4TransportControls() {
    final liveSlides = ref.watch(liveGeneratedSlidesProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
            alignment: Alignment.centerLeft,
            child: Container(
              width: 150,
              decoration: BoxDecoration(
                color: LumenColors.accentBlue,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              InkWell(
                onTap: () => ref.read(livePresentationProvider.notifier).clearAudience(),
                child: const Icon(Icons.replay_10_rounded, color: Colors.white70, size: 24),
              ),
              const SizedBox(width: 16),
              const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 32),
              const SizedBox(width: 16),
              InkWell(
                onTap: () => ref.read(livePresentationProvider.notifier).previousSlide(),
                child: const Icon(Icons.skip_previous_rounded, color: Colors.white70, size: 24),
              ),
              const SizedBox(width: 16),
              InkWell(
                onTap: () => ref.read(livePresentationProvider.notifier).nextSlide(liveSlides.length),
                child: const Icon(Icons.skip_next_rounded, color: Colors.white70, size: 24),
              ),
              const Spacer(),
              const Icon(Icons.playlist_play_rounded, color: Colors.white70, size: 24),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSection5Palettes() {
    final icons = [
      Icons.music_note_rounded,
      Icons.animation_rounded,
      Icons.timer_rounded,
      Icons.send_rounded,
      Icons.layers_rounded,
      Icons.history_rounded,
    ];

    return Container(
      height: 40,
      decoration: const BoxDecoration(
        color: LumenColors.surfaceElevatedDark,
        border: Border.symmetric(horizontal: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Row(
        children: List.generate(icons.length, (index) {
          final isActive = _activeTabIndex == index;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _activeTabIndex = index),
              child: Container(
                color: isActive ? LumenColors.accentBlue : Colors.transparent,
                child: Icon(
                  icons[index],
                  color: isActive ? Colors.white : Colors.white54,
                  size: 20,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildSection6ActivePalette() {
    if (_activeTabIndex == 5) return Expanded(child: _buildHistoryPalette());
    if (_activeTabIndex == 4) return Expanded(child: _buildThemePalette());
    return Expanded(child: _buildAudioPalette());
  }

  Widget _buildThemePalette() {
    final themesAsync = ref.watch(savedThemesProvider);
    final activeAudience = ref.watch(activeAudienceThemeProvider);
    final activeObs = ref.watch(activeObsThemeProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: LumenColors.surfaceElevatedDark,
          width: double.infinity,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('THEME ROUTING', style: TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 1.2)),
              InkWell(
                onTap: () => ref.invalidate(savedThemesProvider),
                child: const Icon(Icons.refresh_rounded, color: Colors.white54, size: 14),
              ),
            ],
          ),
        ),
        Expanded(
          child: themesAsync.when(
            data: (themes) {
              return ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  _buildThemeSelector('Audience Projector', activeAudience, themes, (t) {
                    ref.read(activeAudienceThemeProvider.notifier).state = t;
                  }),
                  const SizedBox(height: 16),
                  _buildThemeSelector('OBS Broadcast', activeObs, themes, (t) {
                    ref.read(activeObsThemeProvider.notifier).state = t;
                  }),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => Center(child: Text('Error: $err', style: const TextStyle(color: LumenColors.danger))),
          ),
        ),
      ],
    );
  }

  Widget _buildThemeSelector(String label, PresentationTheme current, List<PresentationTheme> themes, Function(PresentationTheme) onSelect) {
    final allThemes = <PresentationTheme>[defaultAudienceTheme, defaultObsTheme, ...themes];
    allThemes.add(current);

    final uniqueThemes = <String, PresentationTheme>{};
    for (var t in allThemes) {
      uniqueThemes[t.id] = t;
    }

    final displayList = uniqueThemes.values.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.black45,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.white10),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<PresentationTheme>(
              isExpanded: true,
              dropdownColor: LumenColors.surfaceElevatedDark,
              value: displayList.firstWhere((t) => t.id == current.id),
              items: displayList.map((t) => DropdownMenuItem(
                value: t,
                child: Text(t.name, style: const TextStyle(color: Colors.white70, fontSize: 13)),
              )).toList(),
              onChanged: (selected) {
                if (selected != null) onSelect(selected);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryPalette() {
    final history = ref.watch(presentationHistoryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: LumenColors.surfaceElevatedDark,
          width: double.infinity,
          child: const Text('PRESENTATION HISTORY', style: TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 1.2)),
        ),
        Expanded(
          child: history.isEmpty
              ? const Center(child: Text('No presentation history yet.', style: TextStyle(color: Colors.white38, fontSize: 12)))
              : ListView.separated(
            itemCount: history.length,
            separatorBuilder: (context, index) => const Divider(color: Colors.white10, height: 1),
            itemBuilder: (context, index) {
              final item = history[index];
              final timeString = DateFormat('HH:mm:ss').format(item.timestamp);

              return ListTile(
                dense: true,
                leading: Icon(
                  item.content.type == 'song' ? Icons.music_note_rounded : Icons.menu_book_rounded,
                  color: LumenColors.accentBlue,
                  size: 18,
                ),
                title: Text(item.content.title, style: const TextStyle(color: Colors.white, fontSize: 13)),
                trailing: Text(timeString, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                onTap: () {
                  ref.read(selectedWorshipContentProvider.notifier).state = item.content;

                  if (item.content.type == 'bible') {
                    // 1. Force UI Tab Switch to Bible Workspace
                    ref.read(workspaceNavigationProvider.notifier).state = 1;

                    // 2. Clear full-text search to avoid "No Results" trap
                    ref.read(bibleSearchControllerProvider.notifier).updateQuery('');

                    // 3. Fire the Quick Jump signal (e.g. "Psalms 119:170")
                    ref.read(bibleQuickJumpSignalProvider.notifier).state = item.content.title;

                  } else if (item.content.type == 'song') {
                    ref.read(workspaceNavigationProvider.notifier).state = 2;
                  }
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAudioPalette() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.white10,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.download_rounded, color: Colors.white54, size: 32),
          ),
          const SizedBox(height: 16),
          const Text('Import Media', style: TextStyle(color: Colors.white54)),
        ],
      ),
    );
  }

  Widget _buildSection7Footer() {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Row(
        children: [
          const Icon(Icons.shuffle_rounded, color: Colors.white54, size: 18),
          const SizedBox(width: 12),
          const Icon(Icons.filter_list_rounded, color: Colors.white54, size: 18),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('Filter...', style: TextStyle(color: Colors.white38, fontSize: 12)),
          ),
          const Icon(Icons.grid_view_rounded, color: Colors.white54, size: 16),
          const SizedBox(width: 8),
          SizedBox(
            width: 60,
            child: SliderTheme(
              data: SliderThemeData(
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                trackHeight: 2,
                activeTrackColor: LumenColors.accentBlue,
                inactiveTrackColor: Colors.white24,
                thumbColor: Colors.white,
              ),
              child: Slider(value: 0.5, onChanged: (v) {}),
            ),
          ),
        ],
      ),
    );
  }
}

class InkOnce extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;

  const InkOnce({super.key, required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    return InkOnceCustom(onTap: onTap, child: child);
  }
}

class InkOnceCustom extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;

  const InkOnceCustom({super.key, required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: child,
    );
  }
}

class _CheckerboardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const double squareSize = 20.0;
    final Paint lightPaint = Paint()..color = const Color(0xFFE0E0E0);
    final Paint darkPaint = Paint()..color = const Color(0xFFC0C0C0);

    for (double y = 0; y < size.height; y += squareSize) {
      for (double x = 0; x < size.width; x += squareSize) {
        final bool isLight = ((x / squareSize).floor() + (y / squareSize).floor()) % 2 == 0;
        canvas.drawRect(
          Rect.fromLTWH(x, y, squareSize, squareSize),
          isLight ? lightPaint : darkPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}