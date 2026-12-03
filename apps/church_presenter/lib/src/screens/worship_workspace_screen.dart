import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

// =============================================================================
// REFLOW TRANSACTION STATE & CONTROLLER (Embedded for modularity)
// =============================================================================

class ReflowState {
  final WorshipContent draft;
  final List<WorshipContent> undoStack;
  final List<WorshipContent> redoStack;
  final bool isDirty;
  final int? focusedSectionIndex;
  final int structureVersion; // Prevents text fields from resetting mid-keystroke

  ReflowState({required this.draft, required this.undoStack, required this.redoStack, required this.isDirty, this.focusedSectionIndex, required this.structureVersion});

  ReflowState copyWith({WorshipContent? draft, List<WorshipContent>? undoStack, List<WorshipContent>? redoStack, bool? isDirty, int? focusedSectionIndex, bool clearFocus = false, int? structureVersion}) {
    return ReflowState(
      draft: draft ?? this.draft, undoStack: undoStack ?? this.undoStack, redoStack: redoStack ?? this.redoStack, isDirty: isDirty ?? this.isDirty,
      focusedSectionIndex: clearFocus ? null : (focusedSectionIndex ?? this.focusedSectionIndex), structureVersion: structureVersion ?? this.structureVersion,
    );
  }
}

class ReflowController extends Notifier<ReflowState?> {
  @override
  ReflowState? build() => null;

  void initialize(WorshipContent content) {
    state = ReflowState(draft: content.copyWith(), undoStack: [], redoStack: [], isDirty: false, structureVersion: 0);
  }

  void _commitMutation(List<ContentSection> newSections, {int? newFocusIndex, bool isStructural = true}) {
    if (state == null) return;
    final newUndo = List<WorshipContent>.from(state!.undoStack)..add(state!.draft);
    if (newUndo.length > 50) newUndo.removeAt(0);

    // 🚨 BUG FIX 2: Synchronize text and name mutations to all existing arrangements
    final sectionMap = { for (var sec in newSections) sec.id: sec };
    final updatedArrangements = state!.draft.arrangements.map((arr) {
      final updatedOrdered = arr.orderedSections.map((sec) {
        final master = sectionMap[sec.id];
        if (master != null) {
          return ContentSection(
            id: sec.id,
            type: master.type,
            name: master.name,
            contentRaw: master.contentRaw,
            sortOrder: sec.sortOrder,
            repeatCount: sec.repeatCount,
          );
        }
        return sec;
      }).toList();

      return ContentArrangement(
        id: arr.id,
        contentId: arr.contentId,
        name: arr.name,
        isMaster: arr.isMaster,
        orderedSections: updatedOrdered,
      );
    }).toList();

    final newDraft = state!.draft.copyWith(
        masterSections: newSections,
        arrangements: updatedArrangements
    );

    state = state!.copyWith(draft: newDraft, undoStack: newUndo, redoStack: [], isDirty: true, focusedSectionIndex: newFocusIndex, structureVersion: isStructural ? state!.structureVersion + 1 : state!.structureVersion);
  }

  void updateText(int sectionIndex, String newText) {
    if (state == null) return;
    final sections = List<ContentSection>.from(state!.draft.masterSections);
    if (sections[sectionIndex].contentRaw == newText) return;
    sections[sectionIndex] = ContentSection(id: sections[sectionIndex].id, type: sections[sectionIndex].type, name: sections[sectionIndex].name, contentRaw: newText, sortOrder: sections[sectionIndex].sortOrder, repeatCount: sections[sectionIndex].repeatCount);
    _commitMutation(sections, newFocusIndex: sectionIndex, isStructural: false); // isStructural false preserves typing
  }

  void splitSlide(int sectionIndex, int cursorPosition) {
    if (state == null) return;
    final sections = List<ContentSection>.from(state!.draft.masterSections);
    final sec = sections[sectionIndex];
    final text = sec.contentRaw;
    final safeCursor = cursorPosition.clamp(0, text.length);
    sections[sectionIndex] = ContentSection(id: sec.id, type: sec.type, name: sec.name, contentRaw: text.substring(0, safeCursor).trim(), sortOrder: sec.sortOrder, repeatCount: sec.repeatCount);
    sections.insert(sectionIndex + 1, ContentSection(id: const Uuid().v4(), type: sec.type, name: sec.name, contentRaw: text.substring(safeCursor).trim(), sortOrder: sec.sortOrder + 1, repeatCount: sec.repeatCount));
    _commitMutation(sections, newFocusIndex: sectionIndex + 1, isStructural: true);
  }

  void mergeWithPrevious(int sectionIndex) {
    if (state == null || sectionIndex <= 0) return;
    final sections = List<ContentSection>.from(state!.draft.masterSections);
    final prev = sections[sectionIndex - 1];
    final curr = sections[sectionIndex];
    sections[sectionIndex - 1] = ContentSection(id: prev.id, type: prev.type, name: prev.name, contentRaw: '${prev.contentRaw}\n${curr.contentRaw}'.trim(), sortOrder: prev.sortOrder, repeatCount: prev.repeatCount);
    sections.removeAt(sectionIndex);
    _commitMutation(sections, newFocusIndex: sectionIndex - 1, isStructural: true);
  }

  void changeGroup(int sectionIndex, String newGroupName) {
    if (state == null) return;
    final sections = List<ContentSection>.from(state!.draft.masterSections);
    final currentGroupName = sections[sectionIndex].name;
    int startIndex = sectionIndex;
    while (startIndex > 0 && sections[startIndex - 1].name == currentGroupName) startIndex--;
    int endIndex = sectionIndex;
    while (endIndex < sections.length - 1 && sections[endIndex + 1].name == currentGroupName) endIndex++;
    for (int i = startIndex; i <= endIndex; i++) {
      sections[i] = ContentSection(id: sections[i].id, type: sections[i].type, name: newGroupName, contentRaw: sections[i].contentRaw, sortOrder: sections[i].sortOrder, repeatCount: sections[i].repeatCount);
    }
    _commitMutation(sections, newFocusIndex: sectionIndex, isStructural: true);
  }

  void duplicateSlide(int sectionIndex) {
    if (state == null) return;
    final sections = List<ContentSection>.from(state!.draft.masterSections);
    sections.insert(sectionIndex + 1, ContentSection(id: const Uuid().v4(), type: sections[sectionIndex].type, name: sections[sectionIndex].name, contentRaw: sections[sectionIndex].contentRaw, sortOrder: sections[sectionIndex].sortOrder + 1, repeatCount: sections[sectionIndex].repeatCount));
    _commitMutation(sections, newFocusIndex: sectionIndex + 1, isStructural: true);
  }

  void deleteSlide(int sectionIndex) {
    if (state == null) return;
    final sections = List<ContentSection>.from(state!.draft.masterSections);
    sections.removeAt(sectionIndex);
    _commitMutation(sections, isStructural: true);
  }

  void undo() {
    if (state == null || state!.undoStack.isEmpty) return;
    final newUndo = List<WorshipContent>.from(state!.undoStack);
    final prevDraft = newUndo.removeLast();
    final newRedo = List<WorshipContent>.from(state!.redoStack)..add(state!.draft);
    state = state!.copyWith(draft: prevDraft, undoStack: newUndo, redoStack: newRedo, structureVersion: state!.structureVersion + 1);
  }

  void redo() {
    if (state == null || state!.redoStack.isEmpty) return;
    final newRedo = List<WorshipContent>.from(state!.redoStack);
    final nextDraft = newRedo.removeLast();
    final newUndo = List<WorshipContent>.from(state!.undoStack)..add(state!.draft);
    state = state!.copyWith(draft: nextDraft, undoStack: newUndo, redoStack: newRedo, structureVersion: state!.structureVersion + 1);
  }

  Future<void> save() async {
    if (state == null) return;
    final repo = ref.read(worshipContentRepositoryProvider);
    final finalContent = state!.draft.copyWith(isTransient: false);
    await repo.saveContent(finalContent);

    // 🚨 BUG FIX 1: Push the finalContent back into the state's draft so the UI reads the non-transient version
    state = state!.copyWith(draft: finalContent, isDirty: false);
  }
}

// class ReflowController extends Notifier<ReflowState?> {
//   @override
//   ReflowState? build() => null;
//
//   void initialize(WorshipContent content) {
//     state = ReflowState(draft: content.copyWith(), undoStack: [], redoStack: [], isDirty: false, structureVersion: 0);
//   }
//
//   void _commitMutation(List<ContentSection> newSections, {int? newFocusIndex, bool isStructural = true}) {
//     if (state == null) return;
//     final newUndo = List<WorshipContent>.from(state!.undoStack)..add(state!.draft);
//     if (newUndo.length > 50) newUndo.removeAt(0);
//     final newDraft = state!.draft.copyWith(masterSections: newSections);
//     state = state!.copyWith(draft: newDraft, undoStack: newUndo, redoStack: [], isDirty: true, focusedSectionIndex: newFocusIndex, structureVersion: isStructural ? state!.structureVersion + 1 : state!.structureVersion);
//   }
//
//   void updateText(int sectionIndex, String newText) {
//     if (state == null) return;
//     final sections = List<ContentSection>.from(state!.draft.masterSections);
//     if (sections[sectionIndex].contentRaw == newText) return;
//     sections[sectionIndex] = ContentSection(id: sections[sectionIndex].id, type: sections[sectionIndex].type, name: sections[sectionIndex].name, contentRaw: newText, sortOrder: sections[sectionIndex].sortOrder, repeatCount: sections[sectionIndex].repeatCount);
//     _commitMutation(sections, newFocusIndex: sectionIndex, isStructural: false); // isStructural false preserves typing
//   }
//
//   void splitSlide(int sectionIndex, int cursorPosition) {
//     if (state == null) return;
//     final sections = List<ContentSection>.from(state!.draft.masterSections);
//     final sec = sections[sectionIndex];
//     final text = sec.contentRaw;
//     final safeCursor = cursorPosition.clamp(0, text.length);
//     sections[sectionIndex] = ContentSection(id: sec.id, type: sec.type, name: sec.name, contentRaw: text.substring(0, safeCursor).trim(), sortOrder: sec.sortOrder, repeatCount: sec.repeatCount);
//     sections.insert(sectionIndex + 1, ContentSection(id: const Uuid().v4(), type: sec.type, name: sec.name, contentRaw: text.substring(safeCursor).trim(), sortOrder: sec.sortOrder + 1, repeatCount: sec.repeatCount));
//     _commitMutation(sections, newFocusIndex: sectionIndex + 1, isStructural: true);
//   }
//
//   void mergeWithPrevious(int sectionIndex) {
//     if (state == null || sectionIndex <= 0) return;
//     final sections = List<ContentSection>.from(state!.draft.masterSections);
//     final prev = sections[sectionIndex - 1];
//     final curr = sections[sectionIndex];
//     sections[sectionIndex - 1] = ContentSection(id: prev.id, type: prev.type, name: prev.name, contentRaw: '${prev.contentRaw}\n${curr.contentRaw}'.trim(), sortOrder: prev.sortOrder, repeatCount: prev.repeatCount);
//     sections.removeAt(sectionIndex);
//     _commitMutation(sections, newFocusIndex: sectionIndex - 1, isStructural: true);
//   }
//
//   void changeGroup(int sectionIndex, String newGroupName) {
//     if (state == null) return;
//     final sections = List<ContentSection>.from(state!.draft.masterSections);
//     final currentGroupName = sections[sectionIndex].name;
//     int startIndex = sectionIndex;
//     while (startIndex > 0 && sections[startIndex - 1].name == currentGroupName) startIndex--;
//     int endIndex = sectionIndex;
//     while (endIndex < sections.length - 1 && sections[endIndex + 1].name == currentGroupName) endIndex++;
//     for (int i = startIndex; i <= endIndex; i++) {
//       sections[i] = ContentSection(id: sections[i].id, type: sections[i].type, name: newGroupName, contentRaw: sections[i].contentRaw, sortOrder: sections[i].sortOrder, repeatCount: sections[i].repeatCount);
//     }
//     _commitMutation(sections, newFocusIndex: sectionIndex, isStructural: true);
//   }
//
//   void duplicateSlide(int sectionIndex) {
//     if (state == null) return;
//     final sections = List<ContentSection>.from(state!.draft.masterSections);
//     sections.insert(sectionIndex + 1, ContentSection(id: const Uuid().v4(), type: sections[sectionIndex].type, name: sections[sectionIndex].name, contentRaw: sections[sectionIndex].contentRaw, sortOrder: sections[sectionIndex].sortOrder + 1, repeatCount: sections[sectionIndex].repeatCount));
//     _commitMutation(sections, newFocusIndex: sectionIndex + 1, isStructural: true);
//   }
//
//   void deleteSlide(int sectionIndex) {
//     if (state == null) return;
//     final sections = List<ContentSection>.from(state!.draft.masterSections);
//     sections.removeAt(sectionIndex);
//     _commitMutation(sections, isStructural: true);
//   }
//
//   void undo() {
//     if (state == null || state!.undoStack.isEmpty) return;
//     final newUndo = List<WorshipContent>.from(state!.undoStack);
//     final prevDraft = newUndo.removeLast();
//     final newRedo = List<WorshipContent>.from(state!.redoStack)..add(state!.draft);
//     state = state!.copyWith(draft: prevDraft, undoStack: newUndo, redoStack: newRedo, structureVersion: state!.structureVersion + 1);
//   }
//
//   void redo() {
//     if (state == null || state!.redoStack.isEmpty) return;
//     final newRedo = List<WorshipContent>.from(state!.redoStack);
//     final nextDraft = newRedo.removeLast();
//     final newUndo = List<WorshipContent>.from(state!.undoStack)..add(state!.draft);
//     state = state!.copyWith(draft: nextDraft, undoStack: newUndo, redoStack: newRedo, structureVersion: state!.structureVersion + 1);
//   }
//
//   Future<void> save() async {
//     if (state == null) return;
//     final repo = ref.read(worshipContentRepositoryProvider);
//     final finalContent = state!.draft.copyWith(isTransient: false);
//     await repo.saveContent(finalContent);
//     state = state!.copyWith(isDirty: false);
//   }
// }

final reflowControllerProvider = NotifierProvider<ReflowController, ReflowState?>(ReflowController.new);

// Exact ProPresenter Semantic Colors
Color _getGlobalSectionColor(String sectionName) {
  final lower = sectionName.toLowerCase();
  if (lower.contains('verse') || lower.contains('v') && lower.contains(RegExp(r'\d'))) return const Color(0xFF2079D6);
  if (lower.contains('chorus')) return const Color(0xFFC72844);
  if (lower.contains('bridge')) return const Color(0xFFD67B20);
  if (lower.contains('pre')) return const Color(0xFFD67B20);
  if (lower.contains('tag') || lower.contains('end')) return const Color(0xFF16A34A);
  if (lower.contains('intro') || lower.contains('outro') || lower.contains('ending')) return const Color(0xFFA4A62A);
  if (lower.contains('interlude') || lower.contains('vamp') || lower.contains('turnaround')) return const Color(0xFF22B455);
  if (lower.contains('blank')) return const Color(0xFF000000);
  return const Color(0xFF606060);
}

// =============================================================================
// MAIN WORKSPACE SCREEN
// =============================================================================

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

  // Reflow Resizer State
  double _reflowLeftPanelWidth = 500.0;
  double _reflowTextScale = 1.0;
  double _reflowGridDensity = 0.5;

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
        // Auto-init reflow for imports
        ref.read(reflowControllerProvider.notifier).initialize(transientContent);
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
                  Expanded(child: _buildActionCanvas()), // 🚨 INLINE REFLOW NOW LIVES HERE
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
                    ? Column(
                  children: [
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 🚨 REFLOW TEXT PANEL
                          SizedBox(width: _reflowLeftPanelWidth, child: _ReflowTextPanel(textScale: _reflowTextScale)),
                          MouseRegion(
                            cursor: SystemMouseCursors.resizeLeftRight,
                            child: GestureDetector(
                              onHorizontalDragUpdate: (d) => setState(() => _reflowLeftPanelWidth = (_reflowLeftPanelWidth + d.delta.dx).clamp(300.0, 1000.0)),
                              child: Container(width: 8, color: Colors.black, child: Center(child: Container(width: 2, color: Colors.white12))),
                            ),
                          ),
                          // 🚨 REFLOW GRID PANEL
                          Expanded(child: _ReflowGridPanel(gridDensity: _reflowGridDensity)),
                        ],
                      ),
                    ),
                    _buildReflowToolbar(),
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

  Widget _buildReflowToolbar() {
    final state = ref.watch(reflowControllerProvider);
    return Container(
      height: 48, padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(color: Color(0xFF1E1E1E), border: Border(top: BorderSide(color: Colors.white10))),
      child: Row(
        children: [
          IconButton(icon: const Icon(Icons.undo_rounded, color: Colors.white54, size: 18), onPressed: state?.undoStack.isNotEmpty == true ? () => ref.read(reflowControllerProvider.notifier).undo() : null, tooltip: 'Undo'),
          IconButton(icon: const Icon(Icons.redo_rounded, color: Colors.white54, size: 18), onPressed: state?.redoStack.isNotEmpty == true ? () => ref.read(reflowControllerProvider.notifier).redo() : null, tooltip: 'Redo'),
          const SizedBox(width: 16),
          const Icon(Icons.text_fields_rounded, color: Colors.white38, size: 16), const SizedBox(width: 8),
          SizedBox(width: 120, child: SliderTheme(data: SliderThemeData(thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5), trackHeight: 2, activeTrackColor: Colors.white54, thumbColor: Colors.white), child: Slider(value: _reflowTextScale, min: 0.5, max: 2.0, onChanged: (v) => setState(() => _reflowTextScale = v)))),
          const SizedBox(width: 16),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.white10, foregroundColor: Colors.white, minimumSize: const Size(0, 28), padding: const EdgeInsets.symmetric(horizontal: 12)),
            onPressed: () {
              if (state != null) ref.read(reflowControllerProvider.notifier).splitSlide(state.focusedSectionIndex ?? state.draft.masterSections.length - 1, state.draft.masterSections.last.contentRaw.length);
            },
            icon: const Icon(Icons.keyboard_return_rounded, size: 14), label: const Text('Insert Slide Break (Alt+Enter)', style: TextStyle(fontSize: 11)),
          ),
          const Spacer(),
          const Icon(Icons.grid_view_rounded, color: Colors.white38, size: 16), const SizedBox(width: 8),
          SizedBox(width: 120, child: SliderTheme(data: SliderThemeData(thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5), trackHeight: 2, activeTrackColor: Colors.white54, thumbColor: Colors.white), child: Slider(value: _reflowGridDensity, min: 0.2, max: 1.0, onChanged: (v) => setState(() => _reflowGridDensity = v)))),
        ],
      ),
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
                    _actionIconButton(Icons.undo_rounded, '', Colors.white, onTap: () => ref.read(reflowControllerProvider.notifier).undo()),
                    const SizedBox(width: 8),
                    _actionIconButton(Icons.save_rounded, 'Save Edits', LumenColors.success, isFilled: true, onTap: () async {
                      await ref.read(reflowControllerProvider.notifier).save();
                      final finalContent = ref.read(reflowControllerProvider)!.draft;
                      ref.read(selectedWorshipContentProvider.notifier).state = finalContent;
                      ref.invalidate(activeWorshipContentProvider);
                      ref.invalidate(generatedSlidesProvider);
                      setState(() => _isReflowMode = false);
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Song saved.', style: TextStyle(color: Colors.white)), backgroundColor: LumenColors.success));
                    }),
                    const SizedBox(width: 8),
                  ] else if (content.isTransient) ...[
                    _actionIconButton(
                        Icons.save_rounded,
                        'Save to Database',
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
                        if (_isReflowMode) {
                          _isInspectorOpen = false;
                          ref.read(reflowControllerProvider.notifier).initialize(content);
                        }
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
        child: Row(children: [Icon(icon, color: color, size: 14), if (label.isNotEmpty) ...[const SizedBox(width: 6), Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold))]]),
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

// =============================================================================
// REFLOW TEXT PANEL
// =============================================================================

class _ReflowTextPanel extends ConsumerStatefulWidget {
  final double textScale;
  const _ReflowTextPanel({required this.textScale});

  @override
  ConsumerState<_ReflowTextPanel> createState() => _ReflowTextPanelState();
}

class _ReflowTextPanelState extends ConsumerState<_ReflowTextPanel> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, TextEditingController> _controllers = {};
  final Map<int, FocusNode> _focusNodes = {};
  int _lastStructureVersion = -1;

  @override
  void dispose() {
    _scrollController.dispose();
    for (var c in _controllers.values) { c.dispose(); }
    for (var f in _focusNodes.values) { f.dispose(); }
    super.dispose();
  }

  void _handleKeyPress(KeyEvent event, int index, String text) {
    if (event is! KeyDownEvent) return;
    final ctrl = ref.read(reflowControllerProvider.notifier);

    if (event.logicalKey == LogicalKeyboardKey.enter && HardwareKeyboard.instance.isAltPressed) {
      final cursor = _controllers[index]?.selection.baseOffset ?? text.length;
      ctrl.splitSlide(index, cursor);
      return;
    }

    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      final cursor = _controllers[index]?.selection.baseOffset ?? -1;
      if (cursor == 0 && index > 0) {
        ctrl.mergeWithPrevious(index);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(reflowControllerProvider);
    if (state == null) return const SizedBox.shrink();

    final sections = state.draft.masterSections;

    final forceSync = state.structureVersion != _lastStructureVersion;
    if (forceSync) _lastStructureVersion = state.structureVersion;

    return Container(
      color: const Color(0xFF1F1F1F),
      child: ListView.builder(
        controller: _scrollController,
        itemCount: sections.length,
        itemBuilder: (context, index) {
          final sec = sections[index];
          final color = _getGlobalSectionColor(sec.name);
          bool isFirstInGroup = index == 0 || sections[index - 1].name != sec.name;
          final rowBgColor = index % 2 == 0 ? const Color(0xFF2A2A2A) : const Color(0xFF222222);

          _controllers.putIfAbsent(index, () => TextEditingController());
          _focusNodes.putIfAbsent(index, () => FocusNode());

          if (forceSync) {
            final oldSelection = _controllers[index]!.selection;
            _controllers[index]!.text = sec.contentRaw;
            if (oldSelection.isValid && oldSelection.baseOffset <= sec.contentRaw.length) {
              _controllers[index]!.selection = oldSelection;
            }
          }

          if (state.focusedSectionIndex == index && !_focusNodes[index]!.hasFocus) {
            _focusNodes[index]!.requestFocus();
          }

          return Container(
            color: rowBgColor,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 24,
                    child: Stack(
                      children: [
                        Positioned(right: 0, top: 0, bottom: 0, child: Container(width: 4, color: color)),
                        if (isFirstInGroup)
                          Positioned(
                            right: 4, top: 0,
                            child: Container(
                              decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.only(topLeft: Radius.circular(4), bottomLeft: Radius.circular(4))),
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                              child: RotatedBox(quarterTurns: 3, child: Text(sec.name, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1.0))),
                            ),
                          ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(width: 30, padding: const EdgeInsets.only(top: 14), alignment: Alignment.topCenter, child: Text('${index + 1}.', style: const TextStyle(color: Colors.white38, fontSize: 13, fontWeight: FontWeight.bold))),
                        Expanded(
                          child: Focus(
                            onKeyEvent: (node, event) {
                              _handleKeyPress(event, index, sec.contentRaw);
                              return KeyEventResult.ignored;
                            },
                            child: TextField(
                              controller: _controllers[index],
                              focusNode: _focusNodes[index],
                              maxLines: null,
                              style: TextStyle(color: Colors.white, fontSize: 16 * widget.textScale, height: 1.5),
                              decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.fromLTRB(0, 14, 16, 14)),
                              onChanged: (val) => ref.read(reflowControllerProvider.notifier).updateText(index, val),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// =============================================================================
// REFLOW GRID PANEL
// =============================================================================

class _ReflowGridPanel extends ConsumerWidget {
  final double gridDensity;
  const _ReflowGridPanel({required this.gridDensity});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(reflowControllerProvider);
    if (state == null) return const SizedBox.shrink();

    final sections = state.draft.masterSections;

    return Container(
      color: const Color(0xFF141414),
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 180.0 + (gridDensity * 250.0),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 16 / 10,
        ),
        itemCount: sections.length,
        itemBuilder: (context, index) {
          final sec = sections[index];
          final color = _getGlobalSectionColor(sec.name);
          final isFocused = state.focusedSectionIndex == index;

          bool isFirstInGroup = index == 0 || sections[index - 1].name != sec.name;
          String hotkey = sec.name.substring(0, 1).toUpperCase();
          if (sec.name.contains(RegExp(r'[0-9]'))) {
            hotkey += sec.name.replaceAll(RegExp(r'[^0-9]'), '');
          }

          return GestureDetector(
            onSecondaryTapUp: (d) => _ReflowContextMenu.showForSlide(context, ref, index, d.globalPosition, sec.name),
            onTap: () {
              ref.read(reflowControllerProvider.notifier)._commitMutation(sections, newFocusIndex: index, isStructural: false);
            },
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                border: Border.all(color: isFocused ? Colors.blueAccent : Colors.transparent, width: isFocused ? 2 : 0),
              ),
              child: Column(
                children: [
                  if (isFirstInGroup)
                    Container(
                      height: 24, color: color, padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(2)),
                            child: Text(hotkey, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text('${index + 1} ${sec.name}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
                        ],
                      ),
                    )
                  else
                    Container(
                      height: 24, padding: const EdgeInsets.symmetric(horizontal: 8), alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(color: const Color(0xFF1E1E1E), border: Border(top: BorderSide(color: color, width: 3))),
                      child: Text('${index + 1}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                    ),

                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(child: CustomPaint(painter: _CheckerboardPainter())),
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 12.0),
                            child: Text(
                                sec.contentRaw, textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold, height: 1.4),
                                maxLines: 5, overflow: TextOverflow.ellipsis
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CheckerboardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const double sq = 10.0;
    final Paint pL = Paint()..color = const Color(0xFF2A2A2A);
    final Paint pD = Paint()..color = const Color(0xFF222222);

    for (double y = 0; y < size.height; y += sq) {
      for (double x = 0; x < size.width; x += sq) {
        canvas.drawRect(Rect.fromLTWH(x, y, sq, sq), ((x / sq).floor() + (y / sq).floor()) % 2 == 0 ? pL : pD);
      }
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// =============================================================================
// REFLOW CONTEXT MENU (macOS Flyout Clone)
// =============================================================================

class _ReflowContextMenu {
  static void showForSlide(BuildContext context, WidgetRef ref, int index, Offset position, String currentGroupName) {
    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      builder: (ctx) => Stack(
        children: [
          Positioned(
            left: position.dx,
            top: position.dy,
            child: _ProContextMenuWidget(
              index: index,
              currentGroupName: currentGroupName,
              onAction: (action) {
                Navigator.pop(ctx);
                if (action == 'duplicate') ref.read(reflowControllerProvider.notifier).duplicateSlide(index);
                if (action == 'delete') ref.read(reflowControllerProvider.notifier).deleteSlide(index);
              },
              onGroupChanged: (groupName) {
                Navigator.pop(ctx);
                ref.read(reflowControllerProvider.notifier).changeGroup(index, groupName);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProContextMenuWidget extends StatefulWidget {
  final int index;
  final String currentGroupName;
  final ValueChanged<String> onAction;
  final ValueChanged<String> onGroupChanged;

  const _ProContextMenuWidget({required this.index, required this.currentGroupName, required this.onAction, required this.onGroupChanged});

  @override
  State<_ProContextMenuWidget> createState() => _ProContextMenuWidgetState();
}

class _ProContextMenuWidgetState extends State<_ProContextMenuWidget> {
  bool _isGroupHovered = false;

  final List<String> _groupTypes = [
    'Verse', 'Verse 1', 'Verse 2', 'Verse 3', 'Verse 4', 'Verse 5', 'Verse 6',
    'Chorus', 'Chorus 1', 'Chorus 2', 'Chorus 3', 'Chorus 4',
    'Bridge', 'Bridge 1', 'Bridge 2', 'Bridge 3',
    'PreChorus', 'Tag', 'Intro', 'Ending', 'Outro', 'Interlude', 'Vamp', 'Turnaround', 'Blank'
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Main Menu
          Container(
            width: 220,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF282828), // macOS Dark Menu Color
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.black54),
              boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 15, spreadRadius: 2)],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _menuItem('Edit Slide'),
                _menuItem('Disable', color: Colors.white54),
                const Divider(color: Colors.white12, height: 12),
                _menuItem('Themes', isFlyout: true),
                _menuItem('Transitions...', isFlyout: true),
                _menuItem('Hot Key...'),
                _menuItem('Go to Next Timer...'),
                const Divider(color: Colors.white12, height: 12),
                _menuItem('Add Action', isFlyout: true),
                _menuItem('Add Media Action...', isFlyout: true),

                // Group Flyout Trigger
                MouseRegion(
                  onEnter: (_) => setState(() => _isGroupHovered = true),
                  onExit: (_) {},
                  child: Container(
                    color: _isGroupHovered ? const Color(0xFF0058D1) : Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Row(
                      children: [
                        const Expanded(child: Text('Group', style: TextStyle(color: Colors.white, fontSize: 13))),
                        const Icon(Icons.arrow_right_rounded, color: Colors.white, size: 16),
                      ],
                    ),
                  ),
                ),

                _menuItem('Label', isFlyout: true),
                const Divider(color: Colors.white12, height: 12),
                _menuItem('Copy Text Style'),
                _menuItem('Paste Text Style', color: Colors.white38),
                const Divider(color: Colors.white12, height: 12),
                _menuItem('Cut', icon: Icons.cut_rounded),
                _menuItem('Copy', icon: Icons.copy_rounded),
                _menuItem('Paste', icon: Icons.paste_rounded),
                _menuItem('Duplicate', icon: Icons.control_point_duplicate_rounded, onTap: () => widget.onAction('duplicate')),
                _menuItem('Delete', icon: Icons.delete_rounded, color: const Color(0xFFFF453A), onTap: () => widget.onAction('delete')),
              ],
            ),
          ),

          // Flyout Submenu
          if (_isGroupHovered)
            Container(
              width: 180,
              margin: const EdgeInsets.only(left: 4, top: 180),
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF282828),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.black54),
                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 15, spreadRadius: 2)],
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _menuItem('Edit...'),
                    _menuItem('Ungroup'),
                    const Divider(color: Colors.white12, height: 12),
                    ..._groupTypes.map((type) => InkWell(
                      onTap: () => widget.onGroupChanged(type),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: Row(
                          children: [
                            Container(width: 14, height: 14, color: _getGlobalSectionColor(type)),
                            const SizedBox(width: 12),
                            Text(type, style: const TextStyle(color: Colors.white, fontSize: 13)),
                            const Spacer(),
                            if (widget.currentGroupName == type) const Icon(Icons.check, color: Colors.white, size: 14),
                          ],
                        ),
                      ),
                    )),
                    const Divider(color: Colors.white12, height: 12),
                    _menuItem('Settings'),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _menuItem(String title, {IconData? icon, Color color = Colors.white, bool isFlyout = false, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 8)],
            Expanded(child: Text(title, style: TextStyle(color: color, fontSize: 13))),
            if (isFlyout) Icon(Icons.arrow_right_rounded, size: 16, color: color),
          ],
        ),
      ),
    );
  }
}