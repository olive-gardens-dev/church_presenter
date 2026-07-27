import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:bible_engine/bible_engine.dart';
import '../controllers/bible_controllers.dart';
import '../providers/translation_metadata_provider.dart';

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

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _jumpDebounce;

  final Set<String> _downloadedFonts = {'Roboto', 'Open Sans'};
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

        // Matches space-delimited structural coordinates: [Book] [Chapter] [Verse (optional)]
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
                          final isSelected = fontName == _selectedFont;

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
                  child: _buildStatefulCanvas(),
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

          InkWell(
            onTap: _showFontPicker,
            borderRadius: BorderRadius.circular(6),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.white10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.font_download_rounded, color: Colors.white54, size: 14),
                  const SizedBox(width: 8),
                  Text(
                      _selectedFont,
                      style: GoogleFonts.getFont(
                          _selectedFont,
                          textStyle: const TextStyle(color: LumenColors.accentBlue, fontSize: 14, fontWeight: FontWeight.w600)
                      )
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white54, size: 18),
                ],
              ),
            ),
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

          IconButton(
            icon: Icon(_isOffline ? Icons.wifi_off : Icons.wifi, color: _isOffline ? LumenColors.error : Colors.white54, size: 18),
            onPressed: () => setState(() => _isOffline = !_isOffline),
            tooltip: 'Toggle Network Simulation',
          ),
          const SizedBox(width: 8),
          const Icon(Icons.format_size_rounded, color: Colors.white54, size: 18),
          const SizedBox(width: 16),
          const Icon(Icons.settings_overscan_rounded, color: Colors.white54, size: 18),
        ],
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
                onTap: () => setState(() => _activeVerseIndex = index),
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
                                  _selectedFont,
                                  textStyle: const TextStyle(color: LumenColors.accentBlue, fontSize: 12, fontWeight: FontWeight.bold)
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              scripture.text,
                              style: GoogleFonts.getFont(
                                  _selectedFont,
                                  textStyle: const TextStyle(
                                    color: Colors.white,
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
                    _selectedFont,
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
                itemCount: verses.length,
                separatorBuilder: (context, index) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final scripture = verses[index];
                  final isLive = index == _activeVerseIndex;

                  return GestureDetector(
                    onTap: () => setState(() => _activeVerseIndex = index),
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
                              style: GoogleFonts.getFont(
                                  _selectedFont,
                                  textStyle: const TextStyle(
                                    color: Colors.white,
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