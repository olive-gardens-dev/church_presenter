import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bible_engine/bible_engine.dart';

class ActiveTranslationNotifier extends Notifier<String> {
  @override
  String build() => 'ENG_KJV';

  void setTranslation(String translationId) {
    state = translationId;
  }
}

final activeTranslationProvider = NotifierProvider<ActiveTranslationNotifier, String>(
  ActiveTranslationNotifier.new,
);

class BibleSearchState {
  final String query;
  final List<Scripture> results;
  final bool isLoading;
  final bool hasMore;
  final int offset;
  final String? error;
  final bool isInvalidSyntax;

  const BibleSearchState({
    this.query = '',
    this.results = const [],
    this.isLoading = false,
    this.hasMore = true,
    this.offset = 0,
    this.error,
    this.isInvalidSyntax = false,
  });

  BibleSearchState copyWith({
    String? query,
    List<Scripture>? results,
    bool? isLoading,
    bool? hasMore,
    int? offset,
    String? error,
    bool? isInvalidSyntax,
  }) {
    return BibleSearchState(
      query: query ?? this.query,
      results: results ?? this.results,
      isLoading: isLoading ?? this.isLoading,
      hasMore: hasMore ?? this.hasMore,
      offset: offset ?? this.offset,
      error: error,
      isInvalidSyntax: isInvalidSyntax ?? this.isInvalidSyntax,
    );
  }
}

class BibleSearchController extends AutoDisposeNotifier<BibleSearchState> {
  Timer? _debounceTimer;
  static const int _pageSize = 50;

  @override
  BibleSearchState build() {
    ref.onDispose(() {
      _debounceTimer?.cancel();
    });
    return const BibleSearchState();
  }

  Future<void> updateQuery(String newQuery) async {
    if (state.query == newQuery) return;

    final repository = ref.read(bibleRepositoryProvider);
    final translationId = ref.read(activeTranslationProvider);

    bool syntaxInvalid = false;
    if (newQuery.trim().isNotEmpty) {
      try {
        final metadata = await repository.getTranslationMetadata(translationId);
        final parsedRef = ReferenceParser.parse(newQuery, metadata);
        syntaxInvalid = parsedRef == null;
      } catch (_) {
        syntaxInvalid = true;
      }
    }

    state = state.copyWith(
      query: newQuery,
      isLoading: true,
      results: [],
      offset: 0,
      hasMore: true,
      error: null,
      isInvalidSyntax: syntaxInvalid,
    );

    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (newQuery.trim().isEmpty) {
        state = const BibleSearchState();
        return;
      }
      _performSearch();
    });
  }

  Future<void> _performSearch() async {
    if (!state.hasMore) return;

    final repository = ref.read(bibleRepositoryProvider);
    final translationId = ref.read(activeTranslationProvider);

    try {
      final newResults = await repository.search(
        translationId: translationId,
        query: state.query,
        limit: _pageSize,
        offset: state.offset,
      );

      state = state.copyWith(
        results: [...state.results, ...newResults],
        isLoading: false,
        offset: state.offset + newResults.length,
        hasMore: newResults.length == _pageSize,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || !state.hasMore || state.query.isEmpty) return;

    state = state.copyWith(isLoading: true);
    await _performSearch();
  }
}

final bibleSearchControllerProvider = AutoDisposeNotifierProvider<BibleSearchController, BibleSearchState>(
  BibleSearchController.new,
);

// 🚨 NEW: Presentation Routing Toggles for Bible Verses
final scriptureRoutingProvider = StateProvider<Map<String, bool>>((ref) {
  return {
    'audience': true,
    'stage': true,
    'musicians': true,
  };
});