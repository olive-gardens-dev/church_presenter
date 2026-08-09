import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:songs_engine/song_engine.dart';
import 'package:file_picker/file_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:video_player/video_player.dart';
import '../controllers/worship_controllers.dart';
import 'package:presentation_engine/presentation_engine.dart';
import 'package:rendering_engine/rendering_engine.dart';
import 'package:songs_engine/src/acquisition/content_provider.dart';
import 'package:songs_engine/src/acquisition/acquisition_orchestrator.dart';

Color _getGlobalSectionColor(String sectionName) {
  final lower = sectionName.toLowerCase();
  if (lower.contains('verse')) return const Color(0xFF1976D2);
  if (lower.contains('chorus')) return const Color(0xFFC62828);
  if (lower.contains('bridge')) return const Color(0xFF6A1B9A);
  if (lower.contains('pre')) return const Color(0xFFE65100);
  if (lower.contains('tag') || lower.contains('end')) return const Color(0xFF2E7D32);
  return const Color(0xFFaEE2FF);
}

class WorshipWorkspaceScreen extends ConsumerStatefulWidget {
  const WorshipWorkspaceScreen({super.key});

  @override
  ConsumerState<WorshipWorkspaceScreen> createState() => _WorshipWorkspaceScreenState();
}

class _WorshipWorkspaceScreenState extends ConsumerState<WorshipWorkspaceScreen> {
  final TextEditingController _searchController = TextEditingController();

  final Set<String> _downloadedFonts = {'Roboto', 'Open Sans', 'Noto Sans Telugu'};
  late final List<String> _allAvailableFonts;

  bool _isInspectorOpen = false;
  bool _isReflowMode = false;
  bool _isAcquiring = false;
  int? _hoveredSlideIndex;

  VideoPlayerController? _thumbnailController;
  VideoPlayerController? _hoverController;
  String? _currentBgPath;

  @override
  void initState() {
    super.initState();
    _allAvailableFonts = GoogleFonts.asMap().keys.toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _thumbnailController?.dispose();
    _hoverController?.dispose();
    super.dispose();
  }

  void _showSearchablePicker({
    required String title, required List<String> items, required String currentValue,
    required ValueChanged<String> onSelected, bool isFontPicker = false,
  }) {
    showDialog(
      context: context,
      builder: (context) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (context, setDialogState) {
            List<String> displayedItems = items.where((item) => item.toLowerCase().contains(searchQuery.toLowerCase())).toList();
            return Dialog(
              backgroundColor: LumenColors.surfaceElevatedDark,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              child: Container(
                width: 340, height: 500, padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    TextField(
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Search...', prefixIcon: const Icon(Icons.search, color: Colors.white54, size: 18),
                        filled: true, fillColor: Colors.black26,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide.none), isDense: true,
                      ),
                      onChanged: (val) => setDialogState(() => searchQuery = val),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: displayedItems.isEmpty ? const Center(child: Text('No results found.', style: TextStyle(color: Colors.white54)))
                          : ListView.builder(
                        itemCount: displayedItems.length,
                        itemBuilder: (context, index) {
                          final item = displayedItems[index];
                          final isSelected = item == currentValue;
                          final isFontDownloaded = isFontPicker && _downloadedFonts.contains(item);
                          return ListTile(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                            tileColor: isSelected ? LumenColors.accentBlue.withOpacity(0.15) : Colors.transparent,
                            title: Text(item, style: isFontPicker ? GoogleFonts.getFont(item, textStyle: TextStyle(color: isSelected ? LumenColors.accentBlue : Colors.white, fontSize: 15)) : TextStyle(color: isSelected ? LumenColors.accentBlue : Colors.white, fontSize: 14)),
                            trailing: isFontPicker ? (isFontDownloaded ? const Icon(Icons.check_circle, color: Colors.white24, size: 18) : const Icon(Icons.cloud_download_outlined, color: LumenColors.accentAmber, size: 18)) : (isSelected ? const Icon(Icons.check_rounded, color: LumenColors.accentBlue, size: 18) : null),
                            onTap: () {
                              if (isFontPicker) _downloadedFonts.add(item);
                              onSelected(item); Navigator.of(context).pop();
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openArrangementBuilder(WorshipContent content) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _ArrangementBuilderDialog(
        content: content,
        onSave: (newArrangement) async {
          final updatedArrangements = List<ContentArrangement>.from(content.arrangements)..add(newArrangement);
          final updatedContent = content.copyWith(arrangements: updatedArrangements);

          final repo = ref.read(worshipContentRepositoryProvider);
          await repo.saveContent(updatedContent);

          ref.read(selectedWorshipContentProvider.notifier).state = updatedContent;
          ref.read(activeArrangementIdProvider.notifier).state = newArrangement.id;
        },
      ),
    );
  }

  void _showWebSearchDialog() {
    final TextEditingController webQueryController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: LumenColors.surfaceElevatedDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white10)),
        title: const Text('Search Online', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: webQueryController,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Enter song title...',
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: Colors.black26,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide.none),
          ),
          onSubmitted: (value) {
            Navigator.pop(context);
            if (value.trim().isNotEmpty) {
              _importFromSource(ProviderSourceType.webSearch, AcquisitionQuery(rawQuery: value.trim()));
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: LumenColors.accentBlue),
            onPressed: () {
              Navigator.pop(context);
              if (webQueryController.text.trim().isNotEmpty) {
                _importFromSource(ProviderSourceType.webSearch, AcquisitionQuery(rawQuery: webQueryController.text.trim()));
              }
            },
            child: const Text('Search & Import', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showImportMenu() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: LumenColors.surfaceElevatedDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white10)),
        title: const Text('Acquire Content', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.travel_explore_rounded, color: LumenColors.accentBlue),
              title: const Text('Search Online', style: TextStyle(color: Colors.white, fontSize: 14)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              hoverColor: Colors.white10,
              onTap: () {
                Navigator.pop(context);
                _showWebSearchDialog();
              },
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.content_paste_rounded, color: LumenColors.accentBlue),
              title: const Text('Paste from Clipboard', style: TextStyle(color: Colors.white, fontSize: 14)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              hoverColor: Colors.white10,
              onTap: () {
                Navigator.pop(context);
                _importFromSource(ProviderSourceType.clipboard, const AcquisitionQuery(rawQuery: ''));
              },
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.insert_drive_file_rounded, color: LumenColors.accentBlue),
              title: const Text('Import Text File', style: TextStyle(color: Colors.white, fontSize: 14)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              hoverColor: Colors.white10,
              onTap: () async {
                Navigator.pop(context);
                FilePickerResult? result = await FilePicker.platform.pickFiles(
                  type: FileType.custom,
                  allowedExtensions: ['txt', 'csv'],
                );
                if (result != null && result.files.single.path != null) {
                  _importFromSource(ProviderSourceType.localFile, AcquisitionQuery(rawQuery: result.files.single.path!));
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _importFromSource(ProviderSourceType type, AcquisitionQuery query) async {
    setState(() => _isAcquiring = true);
    try {
      final orchestrator = ref.read(acquisitionOrchestratorProvider);
      final transientContent = await orchestrator.acquireContent(type, query);

      if (transientContent != null) {
        setState(() {
          _isReflowMode = true;
          _isInspectorOpen = false;
        });
        ref.read(activeArrangementIdProvider.notifier).state = null;
        ref.read(selectedWorshipContentProvider.notifier).state = transientContent;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No lyrics could be extracted from this source.', style: TextStyle(color: Colors.white)),
            backgroundColor: LumenColors.error,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Acquisition failure: $e', style: const TextStyle(color: Colors.white)),
          backgroundColor: LumenColors.error,
        ),
      );
    } finally {
      setState(() => _isAcquiring = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<ContentMedia>>>(contentMediaProvider, (previous, next) {
      next.whenData((mediaList) {
        final bgMedia = mediaList.where((m) => m.isBackground).firstOrNull;
        final newPath = bgMedia?.filePath;

        if (newPath != _currentBgPath) {
          _currentBgPath = newPath;

          _thumbnailController?.dispose();
          _hoverController?.dispose();
          _thumbnailController = null;
          _hoverController = null;

          if (newPath != null) {
            final lower = newPath.toLowerCase();
            if (lower.endsWith('.mp4') || lower.endsWith('.m4v') || lower.endsWith('.mov')) {
              _thumbnailController = VideoPlayerController.file(File(newPath))
                ..initialize().then((_) {
                  _thumbnailController!.seekTo(Duration.zero);
                  _thumbnailController!.pause();
                  if (mounted) setState(() {});
                }).catchError((_) {
                  if (mounted) setState(() {});
                });

              _hoverController = VideoPlayerController.file(File(newPath))
                ..initialize().then((_) {
                  _hoverController!.setLooping(true);
                  if (mounted) setState(() {});
                }).catchError((_) {
                  if (mounted) setState(() {});
                });
            } else {
              if (mounted) setState(() {});
            }
          } else {
            if (mounted) setState(() {});
          }
        }
      });
    });

    return Column(
      children: [
        _buildGlobalToolbar(),
        Expanded(
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLibraryPane(),
                  Expanded(child: _buildActionCanvas()),
                  if (_isInspectorOpen && !_isReflowMode) _buildInspectorPane(),
                ],
              ),
              if (_isAcquiring)
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withOpacity(0.6),
                    child: const Center(
                      child: CircularProgressIndicator(color: LumenColors.accentBlue),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLibraryPane() {
    final searchResultsAsync = ref.watch(worshipSearchResultsProvider);
    final selectedShallowContent = ref.watch(selectedWorshipContentProvider);
    final currentFont = ref.watch(presentationFontProvider);

    return Container(
      width: 280,
      decoration: const BoxDecoration(color: LumenColors.backgroundDark, border: Border(right: BorderSide(color: Colors.white10, width: 1))),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12), color: Colors.black26,
            child: Row(
              children: const [
                Icon(Icons.library_music_rounded, color: Colors.white54, size: 16), SizedBox(width: 8),
                Text('Master Library', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
                Spacer(), Icon(Icons.unfold_more_rounded, color: Colors.white54, size: 16),
              ],
            ),
          ),
          Expanded(
            child: searchResultsAsync.when(
              data: (contents) {
                if (contents.isEmpty) return const Center(child: Text('No songs match filters.', style: TextStyle(color: Colors.white38)));
                return ListView.separated(
                  padding: EdgeInsets.zero, itemCount: contents.length,
                  separatorBuilder: (context, index) => const Divider(color: Colors.white10, height: 1),
                  itemBuilder: (context, index) {
                    final shallowContent = contents[index];
                    final isSelected = shallowContent.id == selectedShallowContent?.id;

                    final langText = shallowContent.language == 'Unknown' ? 'General' : shallowContent.language;
                    final categoryText = shallowContent.metadata.tags.isNotEmpty ? shallowContent.metadata.tags.first : 'Uncategorized';

                    return InkWell(
                      onTap: () {
                        setState(() {
                          _isReflowMode = false;
                        });
                        ref.read(activeArrangementIdProvider.notifier).state = null;
                        ref.read(selectedWorshipContentProvider.notifier).state = shallowContent;
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: isSelected ? LumenColors.accentBlue.withOpacity(0.15) : Colors.transparent,
                          border: Border(left: BorderSide(color: isSelected ? LumenColors.accentBlue : Colors.transparent, width: 3)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                shallowContent.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.getFont(currentFont, textStyle: TextStyle(color: isSelected ? Colors.white : Colors.white70, fontSize: 14, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500))
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$langText • $categoryText',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white38, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator(color: LumenColors.primary)),
              error: (err, _) => Center(child: Text('Error: $err', style: const TextStyle(color: LumenColors.error))),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCanvas() {
    final deepContentAsync = ref.watch(activeWorshipContentProvider);

    return deepContentAsync.when(
      data: (deepContent) {
        if (deepContent == null) return const Center(child: Text('Select a song from the library or import to begin.', style: TextStyle(color: Colors.white38)));
        return Column(
          children: [
            _buildSongCommandBar(deepContent),
            Expanded(
              child: Container(
                color: const Color(0xFF0F0F0F),
                child: _isReflowMode
                    ? Row(
                  children: [
                    Expanded(flex: 1, child: _ReflowEditorPane(content: deepContent)),
                    Container(width: 1, color: Colors.white10),
                    Expanded(
                      flex: 1,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: _buildDenseSlideGrid(compact: true),
                      ),
                    ),
                  ],
                )
                    : Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: _buildDenseSlideGrid(),
                ),
              ),
            ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: LumenColors.primary)),
      error: (err, _) => Center(child: Text('Error fetching lyrics: $err', style: const TextStyle(color: LumenColors.error))),
    );
  }

  Widget _buildSongCommandBar(WorshipContent content) {
    final activeArrId = ref.watch(activeArrangementIdProvider);
    final currentFont = ref.watch(presentationFontProvider);
    final filterDataAsync = ref.watch(worshipFilterDataProvider);
    final existingCategories = filterDataAsync.valueOrNull?['categories']?.where((c) => c != 'All').toList() ?? [];

    ContentArrangement? activeArrangement;
    if (activeArrId != 'MASTER_AUTO' && content.arrangements.isNotEmpty) {
      if (activeArrId != null) {
        activeArrangement = content.arrangements.where((a) => a.id == activeArrId).firstOrNull;
      }
      activeArrangement ??= content.arrangements.where((a) => a.isMaster).firstOrNull;
    }

    final isAutoMaster = activeArrId == 'MASTER_AUTO' || activeArrangement == null;
    final arrangementName = isAutoMaster ? 'Master (Auto)' : activeArrangement.name;

    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: LumenColors.surfaceElevatedDark,
        border: Border(bottom: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    if (content.isTransient) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: LumenColors.accentAmber.withOpacity(0.2), borderRadius: BorderRadius.circular(4), border: Border.all(color: LumenColors.accentAmber)),
                        child: const Text('UNSAVED', style: TextStyle(color: LumenColors.accentAmber, fontSize: 9, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(content.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.getFont(currentFont, textStyle: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700))),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text('Key: ${content.metadata.defaultKey.isEmpty ? '-' : content.metadata.defaultKey}', style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w500)),
                    const SizedBox(width: 8),
                    Text('BPM: ${content.metadata.defaultBpm == 0 ? '-' : content.metadata.defaultBpm}', style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w500)),
                  ],
                )
              ],
            ),
          ),
          const SizedBox(width: 16),

          PopupMenuButton<String>(
            color: LumenColors.surfaceElevatedDark,
            offset: const Offset(0, 40),
            onSelected: (value) {
              if (value == 'NEW') {
                _openArrangementBuilder(content);
              } else {
                ref.read(activeArrangementIdProvider.notifier).state = value;
              }
            },
            itemBuilder: (context) {
              final hasMaster = content.arrangements.any((a) => a.isMaster);
              final List<PopupMenuEntry<String>> items = [];

              if (!hasMaster) {
                items.add(PopupMenuItem<String>(
                  value: 'MASTER_AUTO',
                  child: Row(
                    children: [
                      Icon(Icons.route_rounded, color: isAutoMaster ? LumenColors.accentBlue : Colors.white54, size: 16),
                      const SizedBox(width: 12),
                      Text('Master (Auto)', style: TextStyle(color: isAutoMaster ? LumenColors.accentBlue : Colors.white)),
                    ],
                  ),
                ));
              }

              for (var a in content.arrangements) {
                items.add(PopupMenuItem<String>(
                  value: a.id,
                  child: Row(
                    children: [
                      Icon(Icons.route_rounded, color: a.id == activeArrangement?.id ? LumenColors.accentBlue : Colors.white54, size: 16),
                      const SizedBox(width: 12),
                      Text(a.name, style: TextStyle(color: a.id == activeArrangement?.id ? LumenColors.accentBlue : Colors.white)),
                    ],
                  ),
                ));
              }

              if (items.isNotEmpty) items.add(const PopupMenuDivider(height: 1));

              items.add(
                  const PopupMenuItem<String>(
                    value: 'NEW',
                    child: Row(
                      children: [
                        Icon(Icons.add_circle_outline_rounded, color: LumenColors.accentAmber, size: 16),
                        SizedBox(width: 12),
                        Text('New Arrangement...', style: TextStyle(color: LumenColors.accentAmber)),
                      ],
                    ),
                  )
              );
              return items;
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.white24)),
              child: Row(
                children: [
                  const Icon(Icons.route_rounded, color: Colors.white54, size: 14), const SizedBox(width: 8),
                  Text(arrangementName, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)), const SizedBox(width: 8),
                  const Icon(Icons.keyboard_arrow_down, color: Colors.white54, size: 16),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Container(width: 1, height: 24, color: Colors.white24),
          const SizedBox(width: 16),

          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal, reverse: true,
              child: Row(
                children: [
                  if (_isReflowMode) ...[
                    _actionIconButton(
                        Icons.save_rounded,
                        content.isTransient ? 'Save to Database' : 'Save Edits',
                        LumenColors.success,
                        isFilled: true,
                        onTap: () async {
                          final repo = ref.read(worshipContentRepositoryProvider);

                          if (content.isTransient) {
                            final existingContents = await repo.getShallowContentList();
                            final normalizedNewTitle = content.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\u0C00-\u0C7F]'), '');

                            WorshipContent? duplicate;
                            for (var existing in existingContents) {
                              final normalizedExisting = existing.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\u0C00-\u0C7F]'), '');
                              if (normalizedExisting.isNotEmpty && normalizedNewTitle == normalizedExisting) {
                                duplicate = existing;
                                break;
                              }
                            }

                            bool proceedWithSave = true;

                            if (duplicate != null) {
                              if (!mounted) return;
                              proceedWithSave = await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  backgroundColor: LumenColors.surfaceElevatedDark,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white10)),
                                  title: Row(
                                    children: const [
                                      Icon(Icons.warning_amber_rounded, color: LumenColors.accentAmber, size: 24),
                                      SizedBox(width: 8),
                                      Text('Duplicate Detected', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                  content: Text('A song closely matching "${content.title}" already exists in your library. How would you like to proceed?', style: const TextStyle(color: Colors.white70, fontSize: 14)),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(dialogContext, false),
                                      child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(dialogContext, true),
                                      child: const Text('Keep Both', style: TextStyle(color: Colors.white)),
                                    ),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(backgroundColor: LumenColors.danger),
                                      onPressed: () async {
                                        Navigator.pop(dialogContext, false);
                                        final mergedContent = content.copyWith(
                                          id: duplicate!.id,
                                          isTransient: false,
                                        );
                                        await repo.saveContent(mergedContent);
                                        ref.read(selectedWorshipContentProvider.notifier).state = mergedContent;
                                        setState(() => _isReflowMode = false);
                                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Existing song overwritten.', style: TextStyle(color: Colors.white)), backgroundColor: LumenColors.success));
                                      },
                                      child: const Text('Overwrite Existing', style: TextStyle(color: Colors.white)),
                                    ),
                                  ],
                                ),
                              ) ?? false;
                            }

                            if (proceedWithSave) {
                              if (!mounted) return;
                              final metadataResult = await showDialog<_MetadataResult>(
                                context: context,
                                builder: (context) => _SaveMetadataDialog(
                                  initialTitle: duplicate != null ? '${content.title} (Copy)' : content.title,
                                  existingCategories: existingCategories,
                                ),
                              );

                              if (metadataResult != null) {
                                final finalContent = content.copyWith(
                                  title: metadataResult.title,
                                  metadata: content.metadata.copyWith(tags: [metadataResult.category]),
                                  isTransient: false,
                                );
                                await repo.saveContent(finalContent);
                                ref.invalidate(worshipFilterDataProvider);
                                ref.read(selectedWorshipContentProvider.notifier).state = finalContent;
                                setState(() => _isReflowMode = false);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Song saved to library.', style: TextStyle(color: Colors.white)), backgroundColor: LumenColors.success),
                                );
                              }
                            }
                            return;
                          }

                          final finalContent = content.isTransient
                              ? content.copyWith(isTransient: false)
                              : content;

                          await repo.saveContent(finalContent);
                          ref.read(selectedWorshipContentProvider.notifier).state = finalContent;
                          setState(() => _isReflowMode = false);

                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Song saved to library.', style: TextStyle(color: Colors.white)), backgroundColor: LumenColors.success),
                          );
                        }
                    ),
                    const SizedBox(width: 8),
                  ],
                  _actionIconButton(
                      Icons.edit_note_rounded,
                      'Reflow',
                      _isReflowMode ? LumenColors.accentBlue : Colors.white,
                      onTap: () => setState(() {
                        _isReflowMode = !_isReflowMode;
                        if (_isReflowMode) _isInspectorOpen = false;
                      })
                  ),
                  const SizedBox(width: 8),
                  _actionIconButton(
                      _isInspectorOpen ? Icons.info_rounded : Icons.info_outline_rounded,
                      'Inspector',
                      _isInspectorOpen ? LumenColors.accentBlue : Colors.white54,
                      onTap: () => setState(() {
                        _isInspectorOpen = !_isInspectorOpen;
                        if (_isInspectorOpen) _isReflowMode = false;
                      })
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionIconButton(IconData icon, String label, Color color, {bool isFilled = false, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: isFilled ? color.withOpacity(0.2) : (color == LumenColors.accentBlue ? color.withOpacity(0.1) : Colors.transparent), borderRadius: BorderRadius.circular(6), border: Border.all(color: isFilled || color == LumenColors.accentBlue ? color : Colors.white10)),
        child: Row(children: [Icon(icon, color: color, size: 14), const SizedBox(width: 6), Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold))]),
      ),
    );
  }

  Widget _buildDenseSlideGrid({bool compact = false}) {
    final slides = ref.watch(generatedSlidesProvider);
    final liveState = ref.watch(livePresentationProvider);
    final deepContentAsync = ref.watch(activeWorshipContentProvider);
    final selectedContent = deepContentAsync.valueOrNull;
    final activeArrId = ref.watch(activeArrangementIdProvider);

    final currentFont = ref.watch(presentationFontProvider);
    final fontSize = ref.watch(presentationFontSizeProvider);
    final fontColor = ref.watch(presentationFontColorProvider);
    final shadowIntensity = ref.watch(presentationShadowIntensityProvider);

    return GridView.builder(
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: compact ? 220 : 300,
        childAspectRatio: 16 / 9,
        crossAxisSpacing: compact ? 12 : 16,
        mainAxisSpacing: compact ? 12 : 16,
      ),
      itemCount: slides.length,
      itemBuilder: (context, index) {
        final slide = slides[index];
        final displayContent = slide.content
            .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n')
            .replaceAll(RegExp(r'\[.*?\]'), '')
            .replaceAll('  ', ' ')
            .trim();

        final sectionColor = _getGlobalSectionColor(slide.sectionName);

        final isLive = liveState.content?.id == selectedContent?.id && liveState.slideIndex == index;
        final isHovered = _hoveredSlideIndex == index;

        String hotkey = slide.sectionName.substring(0, 1).toUpperCase();
        if (slide.sectionName.contains(RegExp(r'[0-9]'))) {
          hotkey += slide.sectionName.replaceAll(RegExp(r'[^0-9]'), '');
        }

        return MouseRegion(
          onEnter: (_) {
            if (_currentBgPath != null) {
              setState(() => _hoveredSlideIndex = index);
              if (_hoverController?.value.isInitialized == true) {
                _hoverController?.play();
              }
            }
          },
          onExit: (_) {
            if (_currentBgPath != null) {
              setState(() => _hoveredSlideIndex = null);
              if (_hoverController?.value.isInitialized == true) {
                _hoverController?.pause();
              }
            }
          },
          child: GestureDetector(
            onTap: () {
              if (selectedContent != null) {
                ref.read(livePresentationProvider.notifier).goLive(selectedContent, index, activeArrId);
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                boxShadow: isLive ? [BoxShadow(color: LumenColors.danger.withOpacity(0.5), blurRadius: 15, spreadRadius: 1)] : [const BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 2))],
                border: Border.all(color: isLive ? LumenColors.danger : Colors.white12, width: isLive ? 3 : 1),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: Stack(
                  children: [
                    SlideRenderer(
                      contentText: displayContent,
                      mediaPath: _currentBgPath,
                      videoController: isHovered ? _hoverController : _thumbnailController,
                      fontName: currentFont,
                      isCompact: true,
                      fontSize: fontSize,
                      fontColorValue: fontColor,
                      shadowIntensity: shadowIntensity,
                    ),
                    Positioned(
                      top: 0, left: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Colors.black.withOpacity(0.4), borderRadius: const BorderRadius.only(bottomRight: Radius.circular(6))),
                        child: Text(slide.sectionName, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                      ),
                    ),
                    Positioned(
                      bottom: 0, left: 0, right: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        color: sectionColor.withOpacity(0.95),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Slide ${index + 1}', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
                            Row(
                              children: [
                                if (isLive) ...[const Icon(Icons.visibility_rounded, color: Colors.white, size: 12), const SizedBox(width: 8)],
                                Text(hotkey, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                              ],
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
      },
    );
  }

  Widget _buildInspectorPane() {
    final insightsAsync = ref.watch(contentInsightsProvider);
    final selectedContent = ref.watch(selectedWorshipContentProvider);
    final mediaAsync = ref.watch(contentMediaProvider);

    return Container(
      width: 280, decoration: const BoxDecoration(color: LumenColors.surfaceDark, border: Border(left: BorderSide(color: Colors.white10, width: 1))),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12), decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white10))),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded, color: Colors.white54, size: 16), const SizedBox(width: 8),
                const Text('Inspector', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
                const Spacer(),
                InkWell(onTap: () => setState(() => _isInspectorOpen = false), child: const Icon(Icons.close_rounded, color: Colors.white54, size: 16)),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('MEDIA', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                const SizedBox(height: 12),
                mediaAsync.when(
                  data: (mediaList) {
                    final bgVideo = mediaList.where((m) => m.isBackground).firstOrNull;
                    final audioTrack = mediaList.where((m) => m.mediaType == MediaType.audio).firstOrNull;
                    return Column(
                      children: [
                        _buildMediaSlot(
                          icon: Icons.wallpaper_rounded,
                          label: 'Background Loop',
                          value: bgVideo != null ? bgVideo.filePath.split('/').last : 'Default (Black)',
                          isActive: bgVideo != null,
                          onTap: () async {
                            if (selectedContent == null) return;
                            FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.media);
                            if (result != null && result.files.single.path != null) {
                              await ref.read(mediaControllerProvider).attachMedia(selectedContent.id, MediaType.video, result.files.single.path!, true);
                            }
                          },
                          onClear: bgVideo != null ? () async {
                            await ref.read(mediaControllerProvider).removeMedia(bgVideo.id);
                          } : null,
                        ),
                        const SizedBox(height: 8),
                        _buildMediaSlot(
                          icon: Icons.audio_file_rounded,
                          label: 'Backing Track',
                          value: audioTrack != null ? audioTrack.filePath.split('/').last : 'None attached',
                          isActive: audioTrack != null,
                          onTap: () async {
                            if (selectedContent == null) return;
                            FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.audio);
                            if (result != null && result.files.single.path != null) {
                              await ref.read(mediaControllerProvider).attachMedia(selectedContent.id, MediaType.audio, result.files.single.path!, false);
                            }
                          },
                          onClear: audioTrack != null ? () async {
                            await ref.read(mediaControllerProvider).removeMedia(audioTrack.id);
                          } : null,
                        ),
                      ],
                    );
                  },
                  loading: () => const CircularProgressIndicator(),
                  error: (_, __) => const Text('Error loading media'),
                ),
                const Divider(color: Colors.white10, height: 32),
                const Text('OUTPUT ROUTING', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                const SizedBox(height: 12),
                _buildToggleRow('Congregation Display', true), _buildToggleRow('Stage Display (Chords)', true), _buildToggleRow('Live Stream (Lower Third)', false),
                const Divider(color: Colors.white10, height: 32),
                const Text('INTELLIGENCE', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                const SizedBox(height: 12),
                insightsAsync.when(
                  data: (insights) {
                    if (insights == null) return const Text('No data.', style: TextStyle(color: Colors.white38));
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (insights.isRecentlyUsed) ...[const Text('⚠️ Sung recently!', style: TextStyle(color: LumenColors.error, fontSize: 12, fontWeight: FontWeight.bold)), const SizedBox(height: 8)],
                        Text('Usage: Sung ${insights.usageCountLastYear} times this year', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                        if (insights.frequentContexts.isNotEmpty) ...[const SizedBox(height: 4), Text('Context: ${insights.frequentContexts.first}', style: const TextStyle(color: Colors.white70, fontSize: 12))]
                      ],
                    );
                  },
                  loading: () => const CircularProgressIndicator(), error: (_, __) => const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaSlot({
    required IconData icon, required String label, required String value,
    required bool isActive, required VoidCallback onTap, VoidCallback? onClear,
  }) {
    return Material(
      color: isActive ? LumenColors.accentBlue.withOpacity(0.1) : Colors.black26,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), border: Border.all(color: isActive ? LumenColors.accentBlue : Colors.white10)),
          child: Row(
              children: [
                Icon(icon, color: isActive ? LumenColors.accentBlue : Colors.white54, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: TextStyle(color: isActive ? LumenColors.accentBlue : Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: isActive ? Colors.white70 : Colors.white38, fontSize: 11)),
                      ]
                  ),
                ),
                if (isActive && onClear != null)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 16),
                    onPressed: onClear, padding: EdgeInsets.zero, constraints: const BoxConstraints(), splashRadius: 16,
                  ),
              ]
          ),
        ),
      ),
    );
  }

  Widget _buildToggleRow(String label, bool isActive) {
    return Padding(padding: const EdgeInsets.only(bottom: 12.0), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)), Icon(isActive ? Icons.toggle_on_rounded : Icons.toggle_off_rounded, color: isActive ? LumenColors.accentBlue : Colors.white24, size: 28)]));
  }

  Widget _buildGlobalToolbar() {
    final filterDataAsync = ref.watch(worshipFilterDataProvider);
    final selectedLang = ref.watch(worshipLanguageFilterProvider);
    final selectedCat = ref.watch(worshipCategoryFilterProvider);
    final currentFont = ref.watch(presentationFontProvider);
    final fontSize = ref.watch(presentationFontSizeProvider);
    final fontColor = Color(ref.watch(presentationFontColorProvider));

    return Container(
      height: 56, padding: const EdgeInsets.symmetric(horizontal: 16), decoration: const BoxDecoration(color: LumenColors.backgroundDark, border: Border(bottom: BorderSide(color: Colors.white10, width: 1))),
      child: Row(
        children: [
          Container(
            width: 260, height: 36, padding: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.white24)),
            child: Row(children: [const Icon(Icons.search_rounded, color: LumenColors.accentAmber, size: 16), const SizedBox(width: 8), Expanded(child: TextField(controller: _searchController, style: const TextStyle(color: Colors.white, fontSize: 13), decoration: const InputDecoration(hintText: 'Quick Search...', hintStyle: TextStyle(color: Colors.white38, fontSize: 13), isDense: true, contentPadding: EdgeInsets.zero, border: InputBorder.none), onChanged: (value) => ref.read(worshipSearchQueryProvider.notifier).state = value))]),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: filterDataAsync.when(
              data: (data) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterButton(Icons.language_rounded, selectedLang, () => _showSearchablePicker(title: 'Select Language', items: data['languages']!, currentValue: selectedLang, onSelected: (val) => ref.read(worshipLanguageFilterProvider.notifier).state = val)),
                    const SizedBox(width: 8),
                    _buildFilterButton(Icons.folder_rounded, selectedCat == 'All' ? 'Category' : selectedCat, () => _showSearchablePicker(title: 'Select Category', items: data['categories']!, currentValue: selectedCat, onSelected: (val) => ref.read(worshipCategoryFilterProvider.notifier).state = val)),
                  ],
                ),
              ),
              loading: () => const SizedBox.shrink(), error: (_, __) => const SizedBox.shrink(),
            ),
          ),
          _buildFilterButton(Icons.add_to_drive_rounded, 'Import', _showImportMenu, isHighlight: true),
          const SizedBox(width: 8),

          _buildFilterButton(Icons.font_download_rounded, currentFont, () => _showSearchablePicker(title: 'Presentation Font', items: _allAvailableFonts, currentValue: currentFont, isFontPicker: true, onSelected: (val) => ref.read(presentationFontProvider.notifier).state = val), isHighlight: true),
          const SizedBox(width: 8),
          Container(
            height: 36,
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.white10)),
            child: Row(
              children: [
                IconButton(icon: const Icon(Icons.remove, color: Colors.white70, size: 14), onPressed: () => ref.read(presentationFontSizeProvider.notifier).update((s) => (s - 4).clamp(20.0, 400.0))),
                SizedBox(width: 24, child: Center(child: Text('${fontSize.toInt()}', style: const TextStyle(color: Colors.white, fontSize: 12)))),
                IconButton(icon: const Icon(Icons.add, color: Colors.white70, size: 14), onPressed: () => ref.read(presentationFontSizeProvider.notifier).update((s) => (s + 4).clamp(20.0, 400.0))),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _buildFilterButton(Icons.format_color_text_rounded, '', () {
            showDialog(context: context, builder: (_) => const _ProColorPicker());
          }, iconColor: fontColor),
          const SizedBox(width: 8),
          _buildFilterButton(Icons.layers_rounded, 'Shadow', () {
            showDialog(context: context, builder: (_) => const _ProShadowPicker());
          }),
        ],
      ),
    );
  }

  Widget _buildFilterButton(IconData icon, String label, VoidCallback onTap, {bool isHighlight = false, Color? iconColor}) {
    return InkWell(
      onTap: onTap, borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 36, padding: EdgeInsets.symmetric(horizontal: label.isEmpty ? 8 : 12), decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.white10)),
        child: Row(children: [
          Icon(icon, color: iconColor ?? (isHighlight ? LumenColors.accentBlue : Colors.white54), size: 14),
          if (label.isNotEmpty) ...[
            const SizedBox(width: 6),
            Container(constraints: const BoxConstraints(maxWidth: 100), child: Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(color: isHighlight ? LumenColors.accentBlue : Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)))
          ]
        ]),
      ),
    );
  }
}

class _MetadataResult {
  final String title;
  final String category;
  _MetadataResult(this.title, this.category);
}

class _SaveMetadataDialog extends StatefulWidget {
  final String initialTitle;
  final List<String> existingCategories;

  const _SaveMetadataDialog({required this.initialTitle, required this.existingCategories});

  @override
  State<_SaveMetadataDialog> createState() => _SaveMetadataDialogState();
}

class _SaveMetadataDialogState extends State<_SaveMetadataDialog> {
  late TextEditingController _titleController;
  late TextEditingController _newCategoryController;
  String _selectedCategory = 'General';
  bool _isCreatingNewCategory = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle);
    _newCategoryController = TextEditingController();
    if (widget.existingCategories.isNotEmpty) {
      _selectedCategory = widget.existingCategories.first;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _newCategoryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: LumenColors.surfaceElevatedDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white10)),
      title: const Text('Save to Library', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Song Title', style: TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 8),
            TextField(
              controller: _titleController,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.black26,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide.none),
                isDense: true,
              ),
            ),
            const SizedBox(height: 16),
            const Text('Category', style: TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 8),
            if (!_isCreatingNewCategory) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    dropdownColor: LumenColors.surfaceElevatedDark,
                    value: _selectedCategory,
                    items: [
                      ...widget.existingCategories.map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(color: Colors.white, fontSize: 14)))),
                      const DropdownMenuItem(value: 'NEW', child: Text('+ Create New Category...', style: TextStyle(color: LumenColors.accentBlue, fontSize: 14, fontWeight: FontWeight.bold))),
                    ],
                    onChanged: (val) {
                      if (val == 'NEW') {
                        setState(() => _isCreatingNewCategory = true);
                      } else if (val != null) {
                        setState(() => _selectedCategory = val);
                      }
                    },
                  ),
                ),
              ),
            ] else ...[
              TextField(
                controller: _newCategoryController,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Enter new category name',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: Colors.black26,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide.none),
                  isDense: true,
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white54, size: 18),
                    onPressed: () => setState(() => _isCreatingNewCategory = false),
                  ),
                ),
              ),
            ]
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: LumenColors.accentBlue),
          onPressed: () {
            final finalCategory = _isCreatingNewCategory ? _newCategoryController.text.trim() : _selectedCategory;
            if (_titleController.text.trim().isEmpty || finalCategory.isEmpty) return;
            Navigator.pop(context, _MetadataResult(_titleController.text.trim(), finalCategory));
          },
          child: const Text('Save', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

class _ProColorPicker extends ConsumerStatefulWidget {
  const _ProColorPicker();
  @override
  ConsumerState<_ProColorPicker> createState() => _ProColorPickerState();
}

class _ProColorPickerState extends ConsumerState<_ProColorPicker> {
  late double r, g, b;

  @override
  void initState() {
    super.initState();
    final currentColor = Color(ref.read(presentationFontColorProvider));
    r = currentColor.red.toDouble();
    g = currentColor.green.toDouble();
    b = currentColor.blue.toDouble();
  }

  void _updateColor() {
    final newColor = Color.fromRGBO(r.toInt(), g.toInt(), b.toInt(), 1.0);
    ref.read(presentationFontColorProvider.notifier).state = newColor.value;
  }

  @override
  Widget build(BuildContext context) {
    final previewColor = Color.fromRGBO(r.toInt(), g.toInt(), b.toInt(), 1.0);
    final hexCode = '#${previewColor.value.toRadixString(16).substring(2).toUpperCase()}';

    final presetColors = [
      0xFFFFFFFF, 0xFFE0E0E0, 0xFF9E9E9E, 0xFF000000,
      0xFFF44336, 0xFFE91E63, 0xFF9C27B0, 0xFF673AB7,
      0xFF3F51B5, 0xFF2196F3, 0xFF03A9F4, 0xFF00BCD4,
      0xFF009688, 0xFF4CAF50, 0xFF8BC34A, 0xFFCDDC39,
      0xFFFFEB3B, 0xFFFFC107, 0xFFFF9800, 0xFFFF5722,
    ];

    return Dialog(
      backgroundColor: LumenColors.surfaceElevatedDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white10)),
      child: Container(
        width: 380,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Advanced Color Inspector', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                IconButton(icon: const Icon(Icons.close, color: Colors.white54, size: 18), onPressed: () => Navigator.pop(context), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Container(
                  width: 60, height: 60,
                  decoration: BoxDecoration(color: previewColor, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white24)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.white10)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('HEX', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold)),
                        Text(hexCode, style: const TextStyle(color: Colors.white, fontSize: 14, fontFamily: 'monospace')),
                      ],
                    ),
                  ),
                )
              ],
            ),
            const SizedBox(height: 24),
            _buildSliderRow('R', r, Colors.redAccent, (v) => setState(() { r = v; _updateColor(); })),
            _buildSliderRow('G', g, Colors.greenAccent, (v) => setState(() { g = v; _updateColor(); })),
            _buildSliderRow('B', b, Colors.blueAccent, (v) => setState(() { b = v; _updateColor(); })),
            const SizedBox(height: 24),
            const Text('Presets', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: presetColors.map((c) => InkWell(
                onTap: () {
                  setState(() {
                    final col = Color(c);
                    r = col.red.toDouble(); g = col.green.toDouble(); b = col.blue.toDouble();
                    _updateColor();
                  });
                },
                child: Container(width: 28, height: 28, decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: Colors.white24))),
              )).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliderRow(String label, double value, Color activeColor, ValueChanged<double> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        children: [
          SizedBox(width: 20, child: Text(label, style: const TextStyle(color: Colors.white54, fontSize: 13, fontWeight: FontWeight.bold))),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(trackHeight: 4, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6), activeTrackColor: activeColor, inactiveTrackColor: Colors.black45, thumbColor: Colors.white),
              child: Slider(value: value, min: 0, max: 255, onChanged: onChanged),
            ),
          ),
          SizedBox(width: 32, child: Text(value.toInt().toString(), textAlign: TextAlign.right, style: const TextStyle(color: Colors.white, fontSize: 12))),
        ],
      ),
    );
  }
}

class _ProShadowPicker extends ConsumerWidget {
  const _ProShadowPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shadowVal = ref.watch(presentationShadowIntensityProvider);

    return Dialog(
      backgroundColor: LumenColors.surfaceElevatedDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white10)),
      child: Container(
        width: 320,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: const [
                    Icon(Icons.layers_rounded, color: LumenColors.accentBlue, size: 20),
                    SizedBox(width: 8),
                    Text('Shadow Engine', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                IconButton(icon: const Icon(Icons.close, color: Colors.white54, size: 18), onPressed: () => Navigator.pop(context), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Intensity & Depth', style: TextStyle(color: Colors.white70, fontSize: 13)),
                Text('${(shadowVal * 50).toInt()}%', style: const TextStyle(color: LumenColors.accentBlue, fontSize: 14, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(8)),
              child: SliderTheme(
                data: SliderThemeData(
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                  activeTrackColor: LumenColors.accentBlue,
                  inactiveTrackColor: Colors.white10,
                  thumbColor: Colors.white,
                  overlayColor: LumenColors.accentBlue.withOpacity(0.2),
                ),
                child: Slider(
                  value: shadowVal,
                  min: 0.0,
                  max: 2.0,
                  onChanged: (val) => ref.read(presentationShadowIntensityProvider.notifier).state = val,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArrangementBuilderDialog extends StatefulWidget {
  final WorshipContent content;
  final ValueChanged<ContentArrangement> onSave;

  const _ArrangementBuilderDialog({required this.content, required this.onSave});

  @override
  State<_ArrangementBuilderDialog> createState() => _ArrangementBuilderDialogState();
}

class _ArrangementBuilderDialogState extends State<_ArrangementBuilderDialog> {
  final TextEditingController _nameController = TextEditingController(text: 'New Arrangement');
  final Uuid _uuid = const Uuid();
  late List<ContentSection> _sequence;

  @override
  void initState() {
    super.initState();
    if (widget.content.arrangements.isNotEmpty) {
      final masterArr = widget.content.arrangements.firstWhere((a) => a.isMaster, orElse: () => widget.content.arrangements.first);
      _sequence = List.from(masterArr.orderedSections);
    } else {
      _sequence = List.from(widget.content.masterSections);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, ContentSection> uniqueGroups = {};
    for (var sec in widget.content.masterSections) {
      if (!uniqueGroups.containsKey(sec.name)) uniqueGroups[sec.name] = sec;
    }

    return Dialog(
      backgroundColor: LumenColors.backgroundDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white10)),
      child: SizedBox(
        width: 800, height: 600,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white10))),
              child: Row(
                children: [
                  const Icon(Icons.account_tree_rounded, color: LumenColors.accentBlue, size: 28),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Arrangement Builder', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                      Text(widget.content.title, style: const TextStyle(color: Colors.white54, fontSize: 13)),
                    ],
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 250,
                    child: TextField(
                      controller: _nameController,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'Arrangement Name', labelStyle: const TextStyle(color: Colors.white54, fontSize: 12),
                        filled: true, fillColor: Colors.black26,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Colors.white24)),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  Container(
                    width: 250, padding: const EdgeInsets.all(24),
                    decoration: const BoxDecoration(border: Border(right: BorderSide(color: Colors.white10))),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('GROUPS', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                        const SizedBox(height: 16),
                        const Text('Tap a group to add it to the bottom of your arrangement sequence.', style: TextStyle(color: Colors.white38, fontSize: 12)),
                        const SizedBox(height: 24),
                        Expanded(
                          child: ListView(
                            children: uniqueGroups.values.map((sec) {
                              final color = _getGlobalSectionColor(sec.name);
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: InkWell(
                                  onTap: () => setState(() => _sequence.add(sec)),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    decoration: BoxDecoration(color: color.withOpacity(0.2), border: Border.all(color: color), borderRadius: BorderRadius.circular(6)),
                                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(sec.name, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)), const Icon(Icons.add_circle_outline_rounded, color: Colors.white54, size: 18)]),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(24), color: Colors.black12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('SEQUENCE', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                          const SizedBox(height: 16),
                          Expanded(
                            child: _sequence.isEmpty
                                ? const Center(child: Text('Sequence is empty.\nTap groups on the left to build.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38)))
                                : ReorderableListView.builder(
                              itemCount: _sequence.length,
                              onReorder: (oldIndex, newIndex) {
                                setState(() {
                                  if (newIndex > oldIndex) newIndex -= 1;
                                  final item = _sequence.removeAt(oldIndex);
                                  _sequence.insert(newIndex, item);
                                });
                              },
                              itemBuilder: (context, index) {
                                final sec = _sequence[index];
                                final color = _getGlobalSectionColor(sec.name);
                                return Padding(
                                  key: ValueKey('${sec.id}_$index'),
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    decoration: BoxDecoration(color: LumenColors.surfaceElevatedDark, border: Border.all(color: color.withOpacity(0.5), width: 2), borderRadius: BorderRadius.circular(6), boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))]),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.drag_indicator_rounded, color: Colors.white38, size: 20), const SizedBox(width: 16),
                                        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)), child: Text(sec.name, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold))),
                                        const SizedBox(width: 16),
                                        Expanded(child: Text(sec.contentRaw.replaceAll(RegExp(r'<br>', caseSensitive: false), ' / '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 13))),
                                        IconButton(icon: const Icon(Icons.close_rounded, color: Colors.white38, size: 18), onPressed: () => setState(() => _sequence.removeAt(index)))
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(16), decoration: const BoxDecoration(border: Border(top: BorderSide(color: Colors.white10))),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: LumenColors.accentBlue, foregroundColor: Colors.white),
                    onPressed: () {
                      if (_sequence.isEmpty || _nameController.text.trim().isEmpty) return;
                      widget.onSave(ContentArrangement(id: _uuid.v4(), contentId: widget.content.id, name: _nameController.text.trim(), isMaster: false, orderedSections: _sequence));
                      Navigator.of(context).pop();
                    },
                    child: const Text('Save Arrangement'),
                  ),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}

class _ReflowEditorPane extends ConsumerStatefulWidget {
  final WorshipContent content;
  const _ReflowEditorPane({required this.content});

  @override
  ConsumerState<_ReflowEditorPane> createState() => _ReflowEditorPaneState();
}

class _ReflowEditorPaneState extends ConsumerState<_ReflowEditorPane> {
  final Map<String, TextEditingController> _controllers = {};
  Timer? _debounceTimer;

  @override
  void didUpdateWidget(covariant _ReflowEditorPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content.id != widget.content.id) {
      _debounceTimer?.cancel();
      _controllers.forEach((_, c) => c.dispose());
      _controllers.clear();
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    for (var c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _updateContent() {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      final updatedSections = widget.content.masterSections.map((sec) {
        final ctrl = _controllers[sec.id];
        if (ctrl != null) {
          final newRaw = ctrl.text.replaceAll('\n', '<br>');
          return ContentSection(
              id: sec.id, type: sec.type, name: sec.name, contentRaw: newRaw, sortOrder: sec.sortOrder, repeatCount: sec.repeatCount
          );
        }
        return sec;
      }).toList();

      final newArrangements = widget.content.arrangements.map((a) {
        return ContentArrangement(
          id: a.id, contentId: a.contentId, name: a.name, isMaster: a.isMaster,
          orderedSections: a.orderedSections.map((oSec) {
            return updatedSections.firstWhere((mSec) => mSec.id == oSec.id, orElse: () => oSec);
          }).toList(),
        );
      }).toList();

      final updatedContent = WorshipContent(
        id: widget.content.id, parentId: widget.content.parentId, title: widget.content.title,
        type: widget.content.type, language: widget.content.language, createdAt: widget.content.createdAt,
        modifiedAt: widget.content.modifiedAt, metadata: widget.content.metadata,
        masterSections: updatedSections, arrangements: newArrangements,
        isTransient: widget.content.isTransient,
      );

      ref.read(selectedWorshipContentProvider.notifier).state = updatedContent;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: LumenColors.backgroundDark,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: widget.content.masterSections.length,
        itemBuilder: (context, index) {
          final sec = widget.content.masterSections[index];

          if (!_controllers.containsKey(sec.id)) {
            _controllers[sec.id] = TextEditingController(text: sec.contentRaw.replaceAll(RegExp(r'<br>', caseSensitive: false), '\n'));
          }
          final color = _getGlobalSectionColor(sec.name);

          return Container(
            key: ValueKey(sec.id),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: LumenColors.surfaceElevatedDark,
              border: Border(left: BorderSide(color: color, width: 4)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: color.withOpacity(0.1)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(sec.name, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
                      Text('Section ${index + 1}', style: const TextStyle(color: Colors.white38, fontSize: 10)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    controller: _controllers[sec.id],
                    onChanged: (val) => _updateContent(),
                    maxLines: null,
                    style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.5),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}