import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:bible_engine/bible_engine.dart';
import 'package:presentation_engine/presentation_engine.dart';
import 'package:songs_engine/song_engine.dart';
import 'package:file_picker/file_picker.dart';
import '../controllers/bible_controllers.dart';
import '../controllers/worship_controllers.dart';
import '../providers/translation_metadata_provider.dart';

// --- Local Provider to check Verse-Specific Media in the Inspector ---
final verseSpecificMediaProvider = FutureProvider.family.autoDispose<ContentMedia?, String>((ref, contentId) async {
  final repo = ref.watch(mediaRepositoryProvider);
  final media = await repo.getMediaForContent(contentId);
  return media.where((m) => m.isBackground).firstOrNull;
});

class ChapterRequest {
  final String translationId;
  final int bookNum;
  final int chapterNum;

  const ChapterRequest({
    required this.translationId,
    required this.bookNum,
    required this.chapterNum,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is ChapterRequest &&
              other.translationId == translationId &&
              other.bookNum == bookNum &&
              other.chapterNum == chapterNum;

  @override
  int get hashCode => translationId.hashCode ^ bookNum.hashCode ^ chapterNum.hashCode;
}

final bibleChapterProvider = FutureProvider.autoDispose.family<List<Scripture>, ChapterRequest>((ref, request) async {
  final repository = ref.read(bibleRepositoryProvider);
  return await repository.getChapter(
    translationId: request.translationId,
    bookNum: request.bookNum,
    chapterNum: request.chapterNum,
  );
});

final navigationLanguageProvider = StateProvider<String>((ref) => 'ENG_KJV');

class BibleWorkspaceScreen extends ConsumerStatefulWidget {
  const BibleWorkspaceScreen({super.key});

  @override
  ConsumerState<BibleWorkspaceScreen> createState() => _BibleWorkspaceScreenState();
}

class _BibleWorkspaceScreenState extends ConsumerState<BibleWorkspaceScreen> {
  int _activeVerseIndex = 0;
  int _selectedBookNum = 1;
  int _selectedChapter = 1;
  String _selectedFont = 'Roboto';
  bool _isOffline = false;
  bool _isInspectorOpen = false;

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _jumpDebounce;

  final Map<int, GlobalKey> _verseKeys = {};

  final Set<String> _downloadedFonts = {'Roboto', 'Open Sans', 'Noto Sans Telugu'};
  late final List<String> _allAvailableFonts;

  final List<int> _chapterCounts = [
    50, 40, 27, 36, 34, 24, 21, 4, 31, 24, 22, 25, 29, 36, 10, 13, 10, 42, 150, 31, 12, 8, 66, 52, 5, 48, 12, 14, 3, 9, 1, 4, 7, 3, 3, 3, 2, 14, 4, // OT
    28, 16, 24, 21, 28, 16, 16, 13, 6, 6, 4, 4, 5, 3, 6, 4, 3, 1, 13, 5, 5, 3, 5, 1, 1, 1, 22 // NT
  ];

  final Map<String, String> _translationDisplayMap = {
    'ENG_KJV': 'English (KJV)',
    'TEL_BSI': 'Telugu (BSI)',
    'MAL_BSI': 'Malayalam (BSI)',
    'HIN_BSI': 'Hindi (BSI)',
    'TAM_BSI': 'Tamil (BSI)',
    'SPA_RV': 'Spanish (Reina Valera)'
  };

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _allAvailableFonts = GoogleFonts.asMap().keys.toList();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    _jumpDebounce?.cancel();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      ref.read(bibleSearchControllerProvider.notifier).loadMore();
    }
  }

  // ---------------------------------------------------------------------------
  // 🚨 THE FIX: Bi-Directional Recursive Search-and-Scroll Engine
  // ---------------------------------------------------------------------------
  Future<void> _scrollToActiveVerse() async {
    if (!_scrollController.hasClients) return;

    // Step 1: Find the closest verse we currently have in the tree to determine direction
    int closestBuiltIndex = 0;
    int smallestDiff = 9999;

    for (var index in _verseKeys.keys) {
      if (_verseKeys[index]?.currentContext != null) {
        int diff = (index - _activeVerseIndex).abs();
        if (diff < smallestDiff) {
          smallestDiff = diff;
          closestBuiltIndex = index;
        }
      }
    }

    // Determine direction: are we searching up or down?
    bool searchDown = _activeVerseIndex > closestBuiltIndex;

    await _scrollUntilFound(_activeVerseIndex, 0, searchDown);
  }

  Future<void> _scrollUntilFound(int targetIndex, int attempts, bool searchDown) async {
    // Failsafe to prevent infinite loops
    if (attempts > 50) return;

    final key = _verseKeys[targetIndex];

    // If the widget is finally in the tree, snap to it!
    if (key != null && key.currentContext != null) {
      await Scrollable.ensureVisible(
        key.currentContext!,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        alignment: 0.1, // Small top padding
      );
      return;
    }

    // If the widget is NOT in the tree yet, scroll in the correct direction to force it to build
    final double maxScroll = _scrollController.position.maxScrollExtent;
    final double currentScroll = _scrollController.offset;

    // We reached a boundary and couldn't find it
    if (searchDown && currentScroll >= maxScroll) return;
    if (!searchDown && currentScroll <= 0) return;

    // Jump by ~800 pixels (roughly 8-10 verses) in the required direction
    double nextScroll;
    if (searchDown) {
      nextScroll = math.min(currentScroll + 800, maxScroll);
    } else {
      nextScroll = math.max(currentScroll - 800, 0.0);
    }

    _scrollController.jumpTo(nextScroll);

    // Wait one exact frame for the ListView to render the newly exposed widgets
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _scrollUntilFound(targetIndex, attempts + 1, searchDown);
    });
  }

  // ---------------------------------------------------------------------------
  // THE PRESENTATION ADAPTER
  // ---------------------------------------------------------------------------
  String _generateVerseId(Scripture scripture, String translationId) {
    return 'BIBLE_${translationId}_${scripture.bookNum}_${scripture.chapterNum}_${scripture.verseNum}';
  }

  void _fireVerseToProjectors(Scripture scripture, String translationId) {
    final uniqueId = _generateVerseId(scripture, translationId);

    final sanitizedText = scripture.text
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll(RegExp(r'[\r\n]+'), ' ')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();

    final content = WorshipContent(
      id: uniqueId,
      parentId: null,
      title: '${scripture.bookName} ${scripture.chapterNum}:${scripture.verseNum}',
      type: 'bible',
      language: translationId,
      createdAt: DateTime.now(),
      modifiedAt: DateTime.now(),
      metadata: const ContentMetadata(),
      masterSections: [
        ContentSection(
          id: uniqueId,
          type: 'verse',
          name: '${scripture.bookName} ${scripture.chapterNum}:${scripture.verseNum}',
          contentRaw: sanitizedText,
          sortOrder: 0,
          repeatCount: 1,
        )
      ],
      arrangements: [],
    );

    ref.read(livePresentationProvider.notifier).goLive(content, 0, null);
  }

  // void _fireVerseToProjectors(Scripture scripture, String translationId) {
  //   final uniqueId = _generateVerseId(scripture, translationId);
  //
  //   final content = WorshipContent(
  //     id: uniqueId,
  //     parentId: null,
  //     title: '${scripture.bookName} ${scripture.chapterNum}:${scripture.verseNum}',
  //     type: 'bible',
  //     language: translationId,
  //     createdAt: DateTime.now(),
  //     modifiedAt: DateTime.now(),
  //     metadata: const ContentMetadata(),
  //     masterSections: [
  //       ContentSection(
  //         id: uniqueId,
  //         type: 'verse',
  //         name: '${scripture.bookName} ${scripture.chapterNum}:${scripture.verseNum}',
  //         contentRaw: scripture.text,
  //         sortOrder: 0,
  //         repeatCount: 1,
  //       )
  //     ],
  //     arrangements: [],
  //   );
  //
  //   ref.read(livePresentationProvider.notifier).goLive(content, 0, null);
  // }

  void _onSearchInputChanged(String value) {
    if (_jumpDebounce?.isActive ?? false) _jumpDebounce!.cancel();

    _jumpDebounce = Timer(const Duration(milliseconds: 400), () async {
      if (value.trim().isEmpty) {
        ref.read(bibleSearchControllerProvider.notifier).updateQuery('');
        return;
      }

      final navLanguage = ref.read(navigationLanguageProvider);
      final repository = ref.read(bibleRepositoryProvider);

      try {
        final navMetadata = await repository.getTranslationMetadata(navLanguage);
        final bookNames = navMetadata.bookNames;
        String query = value.trim();

        final regex = RegExp(r'^(\d?\s*[a-zA-Z\s]+?)\s+(\d+)(?:[\s:]+(\d+))?$');
        final match = regex.firstMatch(query);

        if (match != null) {
          String rawBook = match.group(1)!.trim();
          int chapter = int.parse(match.group(2)!);
          int verse = match.group(3) != null ? int.parse(match.group(3)!) : 1;

          String normalizedQueryBook = rawBook.toLowerCase().replaceAll(RegExp(r'\s+'), '');

          if (normalizedQueryBook.length >= 3) {
            int foundBookNum = -1;
            for (int i = 0; i < bookNames.length; i++) {
              String normalizedDbBook = bookNames[i].toLowerCase().replaceAll(RegExp(r'\s+'), '');
              if (normalizedDbBook.startsWith(normalizedQueryBook)) {
                foundBookNum = i + 1;
                break;
              }
            }

            if (foundBookNum != -1) {
              setState(() {
                _selectedBookNum = foundBookNum;
                _selectedChapter = chapter;
                _activeVerseIndex = verse - 1 < 0 ? 0 : verse - 1;
              });

              // Kick off the auto-scroll engine
              Future.delayed(const Duration(milliseconds: 100), () {
                _scrollToActiveVerse();
              });

              ref.read(bibleSearchControllerProvider.notifier).updateQuery('');
              return;
            }
          }
        }

        ref.read(bibleSearchControllerProvider.notifier).updateQuery(value);
      } catch (_) {
        ref.read(bibleSearchControllerProvider.notifier).updateQuery(value);
      }
    });
  }

  void _showFontPicker() {
    showDialog(
      context: context,
      builder: (context) {
        String searchQuery = '';

        return StatefulBuilder(
          builder: (context, setDialogState) {
            List<String> displayedFonts = _allAvailableFonts.where((font) {
              final matchesSearch = font.toLowerCase().contains(searchQuery.toLowerCase());
              final matchesNetwork = !_isOffline || _downloadedFonts.contains(font);
              return matchesSearch && matchesNetwork;
            }).toList();

            return Dialog(
              backgroundColor: LumenColors.surfaceElevatedDark,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              child: Container(
                width: 300,
                height: 400,
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextField(
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Search fonts...',
                        hintStyle: const TextStyle(color: Colors.white38),
                        prefixIcon: const Icon(Icons.search, color: Colors.white54, size: 18),
                        filled: true,
                        fillColor: Colors.black26,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: BorderSide.none,
                        ),
                        isDense: true,
                      ),
                      onChanged: (val) => setDialogState(() => searchQuery = val),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: displayedFonts.isEmpty
                          ? const Center(
                        child: Text('No fonts found.', style: TextStyle(color: Colors.white54)),
                      )
                          : ListView.builder(
                        itemCount: displayedFonts.length,
                        itemBuilder: (context, index) {
                          final fontName = displayedFonts[index];
                          final isDownloaded = _downloadedFonts.contains(fontName);
                          final isSelected = fontName == ref.watch(presentationFontProvider);

                          return ListTile(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                            tileColor: isSelected ? Colors.white.withOpacity(0.05) : Colors.transparent,
                            title: Text(
                              fontName,
                              style: GoogleFonts.getFont(
                                fontName,
                                textStyle: TextStyle(
                                  color: isSelected ? LumenColors.accentBlue : Colors.white,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            trailing: isDownloaded
                                ? const Icon(Icons.check_circle, color: Colors.white24, size: 18)
                                : const Icon(Icons.cloud_download_outlined, color: LumenColors.accentAmber, size: 18),
                            onTap: () {
                              ref.read(presentationFontProvider.notifier).state = fontName;
                              setState(() {
                                _selectedFont = fontName;
                                _downloadedFonts.add(fontName);
                              });
                              Navigator.of(context).pop();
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

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _buildRapidNavigator(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                _buildOmniHeader(),
                const SizedBox(height: 16),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(child: _buildStatefulCanvas()),
                      if (_isInspectorOpen) _buildInspectorPane(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOmniHeader() {
    final activeTranslation = ref.watch(activeTranslationProvider);
    final searchState = ref.watch(bibleSearchControllerProvider);
    final navLanguage = ref.watch(navigationLanguageProvider);

    final currentFont = ref.watch(presentationFontProvider);
    final fontSize = ref.watch(presentationFontSizeProvider);

    // We still read the font color to paint the palette icon below
    final fontColor = Color(ref.watch(presentationFontColorProvider));

    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: LumenColors.surfaceElevatedDark,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Container(
            width: 220,
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.black45,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.white24),
            ),
            child: Row(
              children: [
                const Icon(Icons.flash_on_rounded, color: LumenColors.accentAmber, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Quick Jump...',
                      hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(
                          color: searchState.isInvalidSyntax ? LumenColors.error : Colors.transparent,
                          width: 1,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(
                          color: searchState.isInvalidSyntax ? LumenColors.error : LumenColors.accentBlue,
                          width: 1,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    onChanged: _onSearchInputChanged,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 24),
          Container(width: 1, height: 24, color: Colors.white24),
          const SizedBox(width: 24),

          _buildCustomDropdown(
            icon: Icons.menu_book_rounded,
            value: activeTranslation,
            items: _translationDisplayMap.keys.toList(),
            displayMap: _translationDisplayMap,
            onChanged: (String? newValue) {
              if (newValue != null) {
                ref.read(activeTranslationProvider.notifier).setTranslation(newValue);
                if (_searchController.text.isNotEmpty) {
                  ref.read(bibleSearchControllerProvider.notifier).updateQuery(_searchController.text);
                }
              }
            },
          ),
          const SizedBox(width: 16),

          _buildCustomDropdown(
            icon: Icons.list_alt_rounded,
            value: navLanguage,
            items: _translationDisplayMap.keys.toList(),
            displayMap: _translationDisplayMap,
            onChanged: (String? newValue) {
              if (newValue != null) {
                ref.read(navigationLanguageProvider.notifier).state = newValue;
              }
            },
          ),

          const Spacer(),

          _buildFilterButton(Icons.font_download_rounded, currentFont, _showFontPicker, isHighlight: true),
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
          const SizedBox(width: 16),

          InkWell(
            onTap: () => setState(() => _isInspectorOpen = !_isInspectorOpen),
            child: Container(
              height: 36, width: 36,
              decoration: BoxDecoration(color: _isInspectorOpen ? LumenColors.accentBlue.withOpacity(0.2) : Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(6), border: Border.all(color: _isInspectorOpen ? LumenColors.accentBlue : Colors.white10)),
              child: Icon(_isInspectorOpen ? Icons.info_rounded : Icons.info_outline_rounded, color: _isInspectorOpen ? LumenColors.accentBlue : Colors.white54, size: 18),
            ),
          ),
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

  Widget _buildCustomDropdown({
    required IconData icon,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    Map<String, String>? displayMap,
  }) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white10),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          dropdownColor: LumenColors.surfaceDark,
          icon: const Padding(
            padding: EdgeInsets.only(left: 8.0),
            child: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white54, size: 18),
          ),
          style: const TextStyle(
            color: LumenColors.accentBlue,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          onChanged: onChanged,
          items: items.map<DropdownMenuItem<String>>((String item) {
            final displayText = displayMap != null ? displayMap[item] ?? item : item;
            return DropdownMenuItem<String>(
              value: item,
              child: Row(
                children: [
                  Icon(icon, color: Colors.white54, size: 14),
                  const SizedBox(width: 8),
                  Text(displayText, style: const TextStyle(color: Colors.white)),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildInspectorPane() {
    final globalBgAsync = ref.watch(globalBibleBgProvider);
    final globalBg = globalBgAsync.valueOrNull;

    final activeTranslation = ref.watch(activeTranslationProvider);
    final routing = ref.watch(scriptureRoutingProvider);

    final request = ChapterRequest(translationId: activeTranslation, bookNum: _selectedBookNum, chapterNum: _selectedChapter);
    final chapterAsync = ref.watch(bibleChapterProvider(request));

    Scripture? activeScripture;
    String? uniqueVerseId;
    if (chapterAsync.hasValue && chapterAsync.value!.isNotEmpty) {
      if (_activeVerseIndex >= 0 && _activeVerseIndex < chapterAsync.value!.length) {
        activeScripture = chapterAsync.value![_activeVerseIndex];
        uniqueVerseId = _generateVerseId(activeScripture, activeTranslation);
      }
    }

    return Container(
      width: 280,
      margin: const EdgeInsets.only(left: 16),
      decoration: BoxDecoration(
        color: LumenColors.surfaceElevatedDark,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white10),
      ),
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
                const Text('GLOBAL FALLBACK', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                const SizedBox(height: 8),
                const Text('Applies to all Bible verses unless a specific override is set.', style: TextStyle(color: Colors.white38, fontSize: 11)),
                const SizedBox(height: 12),
                _buildMediaSlot(
                  icon: Icons.language_rounded,
                  label: 'Global Bible Loop',
                  value: globalBg != null ? globalBg.split('/').last : 'None (Black Screen)',
                  isActive: globalBg != null,
                  onTap: () async {
                    FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.media);
                    if (result != null && result.files.single.path != null) {
                      ref.read(globalBibleBgProvider.notifier).setBackground(result.files.single.path!);
                    }
                  },
                  onClear: globalBg != null ? () => ref.read(globalBibleBgProvider.notifier).clearBackground() : null,
                ),

                const Divider(color: Colors.white10, height: 32),

                const Text('VERSE OVERRIDE', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                const SizedBox(height: 8),

                if (uniqueVerseId == null)
                  const Text('Select a verse to apply an override.', style: TextStyle(color: Colors.white38, fontSize: 11))
                else ...[
                  Text('Active: ${activeScripture?.bookName} ${activeScripture?.chapterNum}:${activeScripture?.verseNum}', style: const TextStyle(color: LumenColors.accentAmber, fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 12),

                  Consumer(
                      builder: (context, ref, child) {
                        final specificMediaAsync = ref.watch(verseSpecificMediaProvider(uniqueVerseId!));

                        return specificMediaAsync.when(
                          data: (media) => _buildMediaSlot(
                            icon: Icons.wallpaper_rounded,
                            label: 'Specific Verse Loop',
                            value: media != null ? media.filePath.split('/').last : 'Using Global Fallback',
                            isActive: media != null,
                            onTap: () async {
                              FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.media);
                              if (result != null && result.files.single.path != null) {
                                await ref.read(mediaControllerProvider).attachMedia(uniqueVerseId!, MediaType.video, result.files.single.path!, true);
                                ref.invalidate(verseSpecificMediaProvider(uniqueVerseId!));
                              }
                            },
                            onClear: media != null ? () async {
                              await ref.read(mediaControllerProvider).removeMedia(media.id);
                              ref.invalidate(verseSpecificMediaProvider(uniqueVerseId!));
                            } : null,
                          ),
                          loading: () => const CircularProgressIndicator(),
                          error: (_, __) => const Text('Error loading media'),
                        );
                      }
                  )
                ],

                const Divider(color: Colors.white10, height: 32),

                const Text('DISPLAY ROUTING', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                const SizedBox(height: 12),
                SwitchListTile(
                  title: const Text('Audience Screen', style: TextStyle(fontSize: 13, color: Colors.white)),
                  value: routing['audience'] ?? true,
                  activeColor: LumenColors.accentBlue,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  onChanged: (bool value) => ref.read(scriptureRoutingProvider.notifier).state = {...routing, 'audience': value},
                ),
                SwitchListTile(
                  title: const Text('Stage Display', style: TextStyle(fontSize: 13, color: Colors.white)),
                  value: routing['stage'] ?? true,
                  activeColor: LumenColors.accentBlue,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  onChanged: (bool value) => ref.read(scriptureRoutingProvider.notifier).state = {...routing, 'stage': value},
                ),
                SwitchListTile(
                  title: const Text('Musicians Foldback', style: TextStyle(fontSize: 13, color: Colors.white)),
                  value: routing['musicians'] ?? true,
                  activeColor: LumenColors.accentBlue,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  onChanged: (bool value) => ref.read(scriptureRoutingProvider.notifier).state = {...routing, 'musicians': value},
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Widget _buildInspectorPane() {
  //   final globalBg = ref.watch(globalBibleBgProvider);
  //   final activeTranslation = ref.watch(activeTranslationProvider);
  //
  //   final request = ChapterRequest(translationId: activeTranslation, bookNum: _selectedBookNum, chapterNum: _selectedChapter);
  //   final chapterAsync = ref.watch(bibleChapterProvider(request));
  //
  //   Scripture? activeScripture;
  //   String? uniqueVerseId;
  //   if (chapterAsync.hasValue && chapterAsync.value!.isNotEmpty) {
  //     if (_activeVerseIndex >= 0 && _activeVerseIndex < chapterAsync.value!.length) {
  //       activeScripture = chapterAsync.value![_activeVerseIndex];
  //       uniqueVerseId = _generateVerseId(activeScripture, activeTranslation);
  //     }
  //   }
  //
  //   return Container(
  //     width: 280,
  //     margin: const EdgeInsets.only(left: 16),
  //     decoration: BoxDecoration(
  //       color: LumenColors.surfaceElevatedDark,
  //       borderRadius: BorderRadius.circular(8),
  //       border: Border.all(color: Colors.white10),
  //     ),
  //     child: Column(
  //       children: [
  //         Container(
  //           padding: const EdgeInsets.all(12), decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white10))),
  //           child: Row(
  //             children: [
  //               const Icon(Icons.info_outline_rounded, color: Colors.white54, size: 16), const SizedBox(width: 8),
  //               const Text('Media Inspector', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
  //               const Spacer(),
  //               InkWell(onTap: () => setState(() => _isInspectorOpen = false), child: const Icon(Icons.close_rounded, color: Colors.white54, size: 16)),
  //             ],
  //           ),
  //         ),
  //         Expanded(
  //           child: ListView(
  //             padding: const EdgeInsets.all(16),
  //             children: [
  //               const Text('GLOBAL FALLBACK', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
  //               const SizedBox(height: 8),
  //               const Text('Applies to all Bible verses unless a specific override is set.', style: TextStyle(color: Colors.white38, fontSize: 11)),
  //               const SizedBox(height: 12),
  //               _buildMediaSlot(
  //                 icon: Icons.language_rounded,
  //                 label: 'Global Bible Loop',
  //                 value: globalBg != null ? globalBg.split('/').last : 'None (Black Screen)',
  //                 isActive: globalBg != null,
  //                 onTap: () async {
  //                   FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.media);
  //                   if (result != null && result.files.single.path != null) {
  //                     ref.read(globalBibleBgProvider.notifier).state = result.files.single.path;
  //                   }
  //                 },
  //                 onClear: globalBg != null ? () => ref.read(globalBibleBgProvider.notifier).state = null : null,
  //               ),
  //
  //               const Divider(color: Colors.white10, height: 32),
  //
  //               const Text('VERSE OVERRIDE', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
  //               const SizedBox(height: 8),
  //
  //               if (uniqueVerseId == null)
  //                 const Text('Select a verse to apply an override.', style: TextStyle(color: Colors.white38, fontSize: 11))
  //               else ...[
  //                 Text('Active: ${activeScripture?.bookName} ${activeScripture?.chapterNum}:${activeScripture?.verseNum}', style: const TextStyle(color: LumenColors.accentAmber, fontSize: 12, fontWeight: FontWeight.w600)),
  //                 const SizedBox(height: 12),
  //
  //                 Consumer(
  //                     builder: (context, ref, child) {
  //                       final specificMediaAsync = ref.watch(verseSpecificMediaProvider(uniqueVerseId!));
  //
  //                       return specificMediaAsync.when(
  //                         data: (media) => _buildMediaSlot(
  //                           icon: Icons.wallpaper_rounded,
  //                           label: 'Specific Verse Loop',
  //                           value: media != null ? media.filePath.split('/').last : 'Using Global Fallback',
  //                           isActive: media != null,
  //                           onTap: () async {
  //                             FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.media);
  //                             if (result != null && result.files.single.path != null) {
  //                               await ref.read(mediaControllerProvider).attachMedia(uniqueVerseId!, MediaType.video, result.files.single.path!, true);
  //                               ref.invalidate(verseSpecificMediaProvider(uniqueVerseId!));
  //                             }
  //                           },
  //                           onClear: media != null ? () async {
  //                             await ref.read(mediaControllerProvider).removeMedia(media.id);
  //                             ref.invalidate(verseSpecificMediaProvider(uniqueVerseId!));
  //                           } : null,
  //                         ),
  //                         loading: () => const CircularProgressIndicator(),
  //                         error: (_, __) => const Text('Error loading media'),
  //                       );
  //                     }
  //                 )
  //               ],
  //             ],
  //           ),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  Widget _buildMediaSlot({required IconData icon, required String label, required String value, required bool isActive, required VoidCallback onTap, VoidCallback? onClear}) {
    return Material(
      color: isActive ? LumenColors.accentBlue.withOpacity(0.1) : Colors.black26,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap, borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), border: Border.all(color: isActive ? LumenColors.accentBlue : Colors.white10)),
          child: Row(
              children: [
                Icon(icon, color: isActive ? LumenColors.accentBlue : Colors.white54, size: 20), const SizedBox(width: 12),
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
                  IconButton(icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 16), onPressed: onClear, padding: EdgeInsets.zero, constraints: const BoxConstraints(), splashRadius: 16),
              ]
          ),
        ),
      ),
    );
  }

  Widget _buildRapidNavigator() {
    final navLang = ref.watch(navigationLanguageProvider);
    final metadataAsync = ref.watch(translationMetadataProvider(navLang));

    final currentBookMaxChapters = (_selectedBookNum > 0 && _selectedBookNum <= _chapterCounts.length)
        ? _chapterCounts[_selectedBookNum - 1]
        : 150;

    return Container(
      width: 260,
      decoration: const BoxDecoration(
        color: LumenColors.backgroundDark,
        border: Border(right: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: const [
                  Icon(Icons.search_rounded, color: Colors.white38, size: 14),
                  SizedBox(width: 8),
                  Text('Filter Books...', style: TextStyle(color: Colors.white38, fontSize: 13)),
                ],
              ),
            ),
          ),
          Expanded(
            child: metadataAsync.when(
              data: (metadata) {
                final books = metadata.bookNames;
                if (books.isEmpty) {
                  return const Center(child: Text('No books configured.', style: TextStyle(color: Colors.white54)));
                }
                return ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: books.length,
                  itemBuilder: (context, index) {
                    final book = books[index];
                    final bookIndex = index + 1;
                    final isSelected = bookIndex == _selectedBookNum;

                    return InkWell(
                      onTap: () {
                        setState(() {
                          _selectedBookNum = bookIndex;
                          _selectedChapter = 1;
                          _activeVerseIndex = 0;
                          _searchController.clear();
                          ref.read(bibleSearchControllerProvider.notifier).updateQuery('');
                        });
                      },
                      child: Container(
                        color: isSelected ? Colors.white.withOpacity(0.03) : Colors.transparent,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                book,
                                style: GoogleFonts.getFont(
                                    _selectedFont,
                                    textStyle: TextStyle(
                                      color: isSelected ? Colors.white : Colors.white70,
                                      fontSize: 14,
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                    )
                                ),
                                softWrap: true,
                                overflow: TextOverflow.visible,
                              ),
                            ),
                            if (isSelected)
                              const Padding(
                                padding: EdgeInsets.only(left: 8.0),
                                child: Icon(Icons.arrow_forward_ios_rounded, color: LumenColors.accentBlue, size: 14),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator(color: LumenColors.primary)),
              error: (error, stack) => const Center(child: Text('Failed to load books.', style: TextStyle(color: LumenColors.error))),
            ),
          ),
          Container(
            height: 220,
            decoration: const BoxDecoration(
              color: Color(0xFF141414),
              border: Border(top: BorderSide(color: Colors.white10, width: 1)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'CHAPTER',
                  style: TextStyle(
                      color: Colors.white38,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: GridView.builder(
                    padding: EdgeInsets.zero,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 5,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemCount: currentBookMaxChapters,
                    itemBuilder: (context, index) {
                      final chap = index + 1;
                      final isChapSelected = chap == _selectedChapter;
                      return InkWell(
                        onTap: () {
                          setState(() {
                            _selectedChapter = chap;
                            _activeVerseIndex = 0;
                            _searchController.clear();
                            ref.read(bibleSearchControllerProvider.notifier).updateQuery('');
                          });
                        },
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isChapSelected ? LumenColors.accentBlue : Colors.white.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '$chap',
                            style: TextStyle(
                              color: isChapSelected ? Colors.white : Colors.white70,
                              fontSize: 13,
                              fontWeight: isChapSelected ? FontWeight.bold : FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatefulCanvas() {
    final searchState = ref.watch(bibleSearchControllerProvider);

    if (searchState.query.isNotEmpty) {
      return _buildSearchResults(searchState);
    }

    return _buildVerseCanvas();
  }

  Widget _buildSearchResults(BibleSearchState state) {
    if (state.isLoading && state.results.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: LumenColors.primary));
    }

    if (state.error != null) {
      return Center(child: Text('Error: ${state.error}', style: const TextStyle(color: LumenColors.error)));
    }

    if (state.results.isEmpty) {
      return const Center(child: Text('No results found.', style: TextStyle(color: Colors.white54)));
    }

    final activeTranslation = ref.watch(activeTranslationProvider);
    final fontName = ref.watch(presentationFontProvider);

    // 🚨 FIX: Decoupled UI from physical projection color.
    // The workspace will ALWAYS use standard white UI text so it never becomes invisible.
    const fontColor = Colors.white;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: Text(
            'Search Results: "${state.query}"',
            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w300),
          ),
        ),
        Expanded(
          child: ListView.separated(
            controller: _scrollController,
            itemCount: state.results.length + (state.hasMore ? 1 : 0),
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (index == state.results.length) {
                return const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Center(child: CircularProgressIndicator(color: LumenColors.primary)),
                );
              }

              final scripture = state.results[index];
              final isLive = index == _activeVerseIndex;

              return GestureDetector(
                onTap: () {
                  setState(() => _activeVerseIndex = index);
                  _fireVerseToProjectors(scripture, activeTranslation);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  decoration: BoxDecoration(
                    color: isLive ? LumenColors.accentBlue.withOpacity(0.15) : LumenColors.surfaceElevatedDark,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isLive ? LumenColors.accentBlue : Colors.white10,
                      width: isLive ? 2 : 1,
                    ),
                    boxShadow: isLive ? [
                      BoxShadow(
                        color: LumenColors.accentBlue.withOpacity(0.3),
                        blurRadius: 12,
                        spreadRadius: 1,
                      )
                    ] : [],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isLive ? LumenColors.accentBlue : Colors.black45,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${scripture.chapterNum}\n${scripture.verseNum}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isLive ? Colors.white : Colors.white70,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              scripture.bookName,
                              style: GoogleFonts.getFont(
                                  fontName,
                                  textStyle: const TextStyle(color: LumenColors.accentBlue, fontSize: 12, fontWeight: FontWeight.bold)
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              scripture.text,
                              softWrap: true,
                              style: GoogleFonts.getFont(
                                  fontName,
                                  textStyle: const TextStyle( // 🚨 FIX applied here
                                    color: fontColor,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w500,
                                    height: 1.4,
                                  )
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isLive)
                        const Padding(
                          padding: EdgeInsets.only(left: 16.0),
                          child: Icon(Icons.sensors_rounded, color: LumenColors.accentBlue, size: 24),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildVerseCanvas() {
    final activeTranslation = ref.watch(activeTranslationProvider);
    final metadataAsync = ref.watch(translationMetadataProvider(activeTranslation));
    final fontName = ref.watch(presentationFontProvider);

    // 🚨 FIX: Decoupled UI from physical projection color.
    const fontColor = Colors.white;

    final request = ChapterRequest(
      translationId: activeTranslation,
      bookNum: _selectedBookNum,
      chapterNum: _selectedChapter,
    );

    final chapterAsync = ref.watch(bibleChapterProvider(request));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: metadataAsync.when(
            data: (metadata) {
              final bookName = (_selectedBookNum > 0 && _selectedBookNum <= metadata.bookNames.length)
                  ? metadata.bookNames[_selectedBookNum - 1]
                  : 'Book $_selectedBookNum';
              return Text(
                '$bookName $_selectedChapter',
                style: GoogleFonts.getFont(
                    fontName,
                    textStyle: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w300)
                ),
              );
            },
            loading: () => const Text('Loading...', style: TextStyle(color: Colors.white54, fontSize: 24)),
            error: (_, __) => Text('Book $_selectedBookNum', style: const TextStyle(color: Colors.white, fontSize: 24)),
          ),
        ),
        Expanded(
          child: chapterAsync.when(
            data: (verses) {
              if (verses.isEmpty) {
                return const Center(
                    child: Text(
                        'No verses exist for this chapter.',

                        style: TextStyle(color: Colors.white54)
                    )
                );
              }

              return ListView.separated(
                controller: _scrollController,
                itemCount: verses.length,
                separatorBuilder: (context, index) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final scripture = verses[index];
                  final isLive = index == _activeVerseIndex;

                  final key = _verseKeys.putIfAbsent(index, () => GlobalKey());

                  return GestureDetector(
                    key: key,
                    onTap: () {
                      setState(() => _activeVerseIndex = index);
                      _fireVerseToProjectors(scripture, activeTranslation);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      decoration: BoxDecoration(
                        color: isLive ? LumenColors.accentBlue.withOpacity(0.15) : LumenColors.surfaceElevatedDark,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isLive ? LumenColors.accentBlue : Colors.white10,
                          width: isLive ? 2 : 1,
                        ),
                        boxShadow: isLive ? [
                          BoxShadow(
                            color: LumenColors.accentBlue.withOpacity(0.3),
                            blurRadius: 12,
                            spreadRadius: 1,
                          )
                        ] : [],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isLive ? LumenColors.accentBlue : Colors.black45,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${scripture.verseNum}',
                              style: TextStyle(
                                color: isLive ? Colors.white : Colors.white70,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              scripture.text,
                              softWrap: true,
                              style: GoogleFonts.getFont(
                                  fontName,
                                  textStyle: const TextStyle( // 🚨 FIX applied here
                                    color: fontColor,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w500,
                                    height: 1.4,
                                  )
                              ),
                            ),
                          ),
                          if (isLive)
                            const Padding(
                              padding: EdgeInsets.only(left: 16.0),
                              child: Icon(Icons.sensors_rounded, color: LumenColors.accentBlue, size: 24),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator(color: LumenColors.primary)),
            error: (error, stack) => Center(
                child: Text(
                    'Query Failure: $error',
                    style: const TextStyle(color: LumenColors.error)
                )
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------------------
// PROFESSIONAL ADVANCED COLOR PICKER
// -----------------------------------------------------------------------------------------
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