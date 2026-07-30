import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:output_engine/output_engine.dart';
import 'package:presentation_engine/presentation_engine.dart';
import 'package:rendering_engine/rendering_engine.dart';
import 'package:songs_engine/song_engine.dart';
import 'package:video_player/video_player.dart';
import 'package:intl/intl.dart';
import 'src/controllers/worship_controllers.dart';
import 'src/controllers/bible_controllers.dart';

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

    String previewText = '';

    if (liveState.content?.type == 'bible') {
      if (liveState.content!.masterSections.isNotEmpty) {
        previewText = liveState.content!.masterSections.first.contentRaw
            .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n')
            .replaceAll(RegExp(r'[\r\n]+'), ' ')
            .trim();
      }
    }
    else if (liveState.content != null && liveSlides.isNotEmpty && liveState.slideIndex >= 0 && liveState.slideIndex < liveSlides.length) {
      previewText = liveSlides[liveState.slideIndex].content
          .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n')
          .trim();
    }

    final payload = RenderPayload(
      contentText: previewText,
      mediaPath: _currentLiveBgPath,
      fontName: currentFont,
      isBlack: liveState.isBlack,
      fontSize: fontSize,
      fontColorValue: fontColor,
      shadowIntensity: shadowIntensity,
    );

    final jsonStr = payload.toJson();
    if (_lastDispatchedJson == jsonStr) return;
    _lastDispatchedJson = jsonStr;

    // 🚨 UPDATED: Apply routing logic independently for Bible verses
    Future.microtask(() {
      if (liveState.content?.type == 'bible') {
        final routing = ref.read(scriptureRoutingProvider);
        if (routing['audience'] == true && router.isDisplayActive('audience')) router.dispatchPayload('audience', payload);
        if (routing['stage'] == true && router.isDisplayActive('stage')) router.dispatchPayload('stage', payload);
        if (routing['musicians'] == true && router.isDisplayActive('musicians')) router.dispatchPayload('musicians', payload);
      } else {
        if (router.isDisplayActive('audience')) router.dispatchPayload('audience', payload);
        if (router.isDisplayActive('stage')) router.dispatchPayload('stage', payload);
        if (router.isDisplayActive('musicians')) router.dispatchPayload('musicians', payload);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<ContentMedia>>>(liveContentMediaProvider, (previous, next) {
      next.whenData((mediaList) {
        final bgMedia = mediaList.where((m) => m.isBackground).firstOrNull;
        final newPath = bgMedia?.filePath;

        if (newPath != _currentLiveBgPath) {
          _currentLiveBgPath = newPath;

          if (_livePreviewController != null) {
            final oldController = _livePreviewController!;
            oldController.pause().then((_) => oldController.dispose());
            _livePreviewController = null;
          }

          if (newPath != null) {
            final lower = newPath.toLowerCase();
            if (lower.endsWith('.mp4') || lower.endsWith('.m4v') || lower.endsWith('.mov')) {
              _livePreviewController = VideoPlayerController.file(File(newPath))
                ..initialize().then((_) {
                  if (mounted) {
                    _livePreviewController!.setLooping(true);
                    _livePreviewController!.play();
                    setState(() {});
                  }
                });
            }
          }
          _dispatchToProjectors();
        }
      });
    });

    ref.listen(livePresentationProvider, (_, __) => _dispatchToProjectors());
    ref.listen(liveGeneratedSlidesProvider, (_, __) => _dispatchToProjectors());
    ref.listen(presentationFontProvider, (_, __) => _dispatchToProjectors());
    ref.listen(presentationFontSizeProvider, (_, __) => _dispatchToProjectors());
    ref.listen(presentationFontColorProvider, (_, __) => _dispatchToProjectors());
    ref.listen(presentationShadowIntensityProvider, (_, __) => _dispatchToProjectors());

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
    final router = ref.watch(outputWindowManagerProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              InkWell(
                onTap: () => ref.read(outputWindowManagerProvider).toggleDisplay('audience'),
                child: _buildStatusDot('Audience', router.isDisplayActive('audience') ? LumenColors.success : LumenColors.danger),
              ),
              const SizedBox(width: 16),
              InkWell(
                onTap: () => ref.read(outputWindowManagerProvider).toggleDisplay('stage'),
                child: _buildStatusDot('Stage', router.isDisplayActive('stage') ? LumenColors.success : LumenColors.danger),
              ),
            ],
          ),
          Row(
            children: [
              const Icon(Icons.notifications_none_rounded, color: Colors.white70, size: 20),
              const SizedBox(width: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: LumenColors.accentAmber,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text('1', style: TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusDot(String label, Color color) {
    return Column(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
      ],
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
                        Text(isMain ? 'Built-in Display' : 'External Monitor', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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

  Widget _buildSection2And3PreviewAndLayers() {
    final liveState = ref.watch(livePresentationProvider);
    final liveSlides = ref.watch(liveGeneratedSlidesProvider);
    final currentFont = ref.watch(presentationFontProvider);
    final router = ref.watch(outputWindowManagerProvider);

    final fontSize = ref.watch(presentationFontSizeProvider);
    final fontColor = ref.watch(presentationFontColorProvider);
    final shadowIntensity = ref.watch(presentationShadowIntensityProvider);

    String previewText = '';

    if (liveState.content?.type == 'bible') {
      if (liveState.content!.masterSections.isNotEmpty) {
        previewText = liveState.content!.masterSections.first.contentRaw
            .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n')
            .replaceAll(RegExp(r'[\r\n]+'), ' ')
            .trim();
      }
    } else if (liveState.content != null && liveSlides.isNotEmpty && liveState.slideIndex >= 0 && liveState.slideIndex < liveSlides.length) {
      previewText = liveSlides[liveState.slideIndex].content.replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').trim();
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
                SlideRenderer(
                  contentText: previewText,
                  mediaPath: _currentLiveBgPath,
                  videoController: _livePreviewController,
                  fontName: currentFont,
                  isCompact: true,
                  fontSize: fontSize,
                  fontColorValue: fontColor,
                  shadowIntensity: shadowIntensity,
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
                      children: [
                        Text(
                            _selectedPreviewScreen.toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.settings_input_hdmi_rounded, color: Colors.white70, size: 14),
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
    return Expanded(
      child: _activeTabIndex == 5
          ? _buildHistoryPalette()
          : _buildAudioPalette(),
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
    return InkWell(
      onTap: onTap,
      child: child,
    );
  }
}