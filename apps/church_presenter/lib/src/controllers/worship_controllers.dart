import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:songs_engine/song_engine.dart';
import 'package:uuid/uuid.dart';
import 'package:presentation_engine/presentation_engine.dart';
import 'package:output_engine/output_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

final databaseSeederProvider = Provider<DatabaseSeederService>((ref) {
  final repo = ref.watch(worshipContentRepositoryProvider);
  final dbProv = ref.watch(databaseProvider);
  return DatabaseSeederService(repo, dbProv);
});

final worshipSearchQueryProvider = StateProvider<String>((ref) => '');
final worshipLanguageFilterProvider = StateProvider<String>((ref) => 'All');
final worshipCategoryFilterProvider = StateProvider<String>((ref) => 'All');
final worshipTagFilterProvider = StateProvider<String>((ref) => 'All');

final worshipFilterDataProvider = FutureProvider.autoDispose<Map<String, List<String>>>((ref) async {
  final repo = ref.watch(worshipContentRepositoryProvider);
  // 🚨 UI OPTIMIZATION: Switched to Shallow Fetch for building the dropdowns instantly
  final allContent = await repo.getShallowContentList();

  final Set<String> languages = {'All'};
  final Set<String> categories = {'All'};
  final Set<String> tags = {'All'};

  for (var content in allContent) {
    String lang = content.language;
    if (lang == 'Unknown' || lang.isEmpty) {
      final catLower = content.metadata.tags.isNotEmpty ? content.metadata.tags.first.toLowerCase() : '';
      if (catLower.contains('telugu') || catLower.contains('tel')) lang = 'Telugu';
      else if (catLower.contains('hindi') || catLower.contains('hi-')) lang = 'Hindi';
      else if (catLower.contains('english') || catLower.contains('eng')) lang = 'English';
      else if (catLower.contains('malayalam') || catLower.contains('ml')) lang = 'Malayalam';
      else if (catLower.contains('tamil') || catLower.contains('ta')) lang = 'Tamil';
      else if (catLower.contains('kannada')) lang = 'Kannada';
      else if (catLower.contains('spanish')) lang = 'Spanish';
    }
    if (lang != 'Unknown' && lang.isNotEmpty) languages.add(lang);

    if (content.metadata.tags.isNotEmpty) {
      categories.add(content.metadata.tags.first);
      for (var i = 0; i < content.metadata.tags.length; i++) {
        final rawTagString = content.metadata.tags[i];
        final splitTags = rawTagString.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty);
        tags.addAll(splitTags);
      }
    }
  }

  final langList = languages.toList()..sort();
  final catList = categories.toList()..sort();
  final tagList = tags.toList()..sort();

  langList.remove('All'); langList.insert(0, 'All');
  catList.remove('All'); catList.insert(0, 'All');
  tagList.remove('All'); tagList.insert(0, 'All');

  return {'languages': langList, 'categories': catList, 'tags': tagList};
});

final worshipSearchResultsProvider = FutureProvider.autoDispose<List<WorshipContent>>((ref) async {
  final seeder = ref.watch(databaseSeederProvider);
  await seeder.seedDatabaseIfEmpty();

  final query = ref.watch(worshipSearchQueryProvider);
  final language = ref.watch(worshipLanguageFilterProvider);
  final category = ref.watch(worshipCategoryFilterProvider);
  final tag = ref.watch(worshipTagFilterProvider);
  final repo = ref.watch(worshipContentRepositoryProvider);

  List<WorshipContent> results;

  if (query.isNotEmpty) {
    // Search requires full FTS indexing
    results = await repo.searchContent(query);
  } else {
    // 🚨 UI OPTIMIZATION: If just filtering by category or scrolling, use shallow fetch
    results = await repo.getShallowContentList();
  }

  if (language != 'All') {
    results = results.where((c) {
      final catLower = c.metadata.tags.isNotEmpty ? c.metadata.tags.first.toLowerCase() : '';
      final inferredLang = catLower.contains(language.toLowerCase().substring(0, 3)) ? language : c.language;
      return inferredLang == language;
    }).toList();
  }
  if (category != 'All') {
    results = results.where((c) => c.metadata.tags.isNotEmpty && c.metadata.tags.first == category).toList();
  }
  if (tag != 'All') {
    results = results.where((c) => c.metadata.tags.join(',').split(',').map((e) => e.trim()).contains(tag)).toList();
  }

  return results;
});

// 🚨 DEEP FETCH TRIGGER: When a user clicks a song, fetch the full object with lyrics and arrangements
final selectedWorshipContentProvider = StateProvider<WorshipContent?>((ref) => null);

// We need a middle-man provider to handle the Deep Fetch automatically
final activeWorshipContentProvider = FutureProvider.autoDispose<WorshipContent?>((ref) async {
  final shallowContent = ref.watch(selectedWorshipContentProvider);
  if (shallowContent == null) return null;

  // If it already has arrangements, it's a deep object (e.g., from History). Return it.
  if (shallowContent.masterSections.isNotEmpty) return shallowContent;

  // Otherwise, run a deep fetch for the selected ID
  final repo = ref.watch(worshipContentRepositoryProvider);
  return await repo.getContentById(shallowContent.id);
});

final activeArrangementIdProvider = StateProvider<String?>((ref) => null);

final generatedSlidesProvider = Provider.autoDispose<List<PresentationSlide>>((ref) {
  // 🚨 UI OPTIMIZATION: Wait for the Deep Fetch to complete before generating slides
  final contentAsync = ref.watch(activeWorshipContentProvider);
  final content = contentAsync.valueOrNull;

  final activeArrId = ref.watch(activeArrangementIdProvider);
  final generator = ref.watch(slideGeneratorServiceProvider);

  if (content == null || content.masterSections.isEmpty) return [];

  List<ContentSection> activeSections = content.masterSections;

  if (activeArrId != 'MASTER_AUTO' && content.arrangements.isNotEmpty) {
    ContentArrangement? activeArrangement;
    if (activeArrId != null) {
      activeArrangement = content.arrangements.where((a) => a.id == activeArrId).firstOrNull;
    }
    activeArrangement ??= content.arrangements.firstWhere((a) => a.isMaster, orElse: () => content.arrangements.first);
    activeSections = activeArrangement.orderedSections;
  }

  return generator.generateFromSections(
    activeSections,
    mode: SplitMode.smart,
    config: const SplitConfiguration(linesPerSlide: 4),
  );
});

final liveGeneratedSlidesProvider = Provider.autoDispose<List<PresentationSlide>>((ref) {
  final liveState = ref.watch(livePresentationProvider);
  final generator = ref.watch(slideGeneratorServiceProvider);

  if (liveState.content == null) return [];

  List<ContentSection> activeSections = liveState.content!.masterSections;

  if (liveState.arrangementId != 'MASTER_AUTO' && liveState.arrangementId != null && liveState.content!.arrangements.isNotEmpty) {
    ContentArrangement? activeArrangement = liveState.content!.arrangements.where((a) => a.id == liveState.arrangementId).firstOrNull;
    activeArrangement ??= liveState.content!.arrangements.firstWhere((a) => a.isMaster, orElse: () => liveState.content!.arrangements.first);
    activeSections = activeArrangement.orderedSections;
  }

  return generator.generateFromSections(
    activeSections,
    mode: SplitMode.smart,
    config: const SplitConfiguration(linesPerSlide: 4),
  );
});

final contentInsightsProvider = FutureProvider.autoDispose<ContentInsights?>((ref) async {
  final content = ref.watch(selectedWorshipContentProvider);
  final intelligenceService = ref.watch(serviceIntelligenceServiceProvider);

  if (content == null) return null;
  return await intelligenceService.getInsightsForContent(content.id);
});

final contentMediaProvider = FutureProvider.autoDispose<List<ContentMedia>>((ref) async {
  final content = ref.watch(selectedWorshipContentProvider);
  if (content == null) return [];

  final repo = ref.watch(mediaRepositoryProvider);
  return await repo.getMediaForContent(content.id);
});

class MediaController {
  final Ref ref;
  MediaController(this.ref);

  Future<void> attachMedia(String contentId, MediaType mediaType, String filePath, bool isBackground) async {
    final repo = ref.read(mediaRepositoryProvider);

    final newMedia = ContentMedia(
      id: const Uuid().v4(),
      contentId: contentId,
      mediaType: mediaType,
      filePath: filePath,
      isBackground: isBackground,
      createdAt: DateTime.now(),
    );

    await repo.attachMedia(newMedia);
    ref.invalidate(contentMediaProvider);
    ref.invalidate(liveContentMediaProvider);
  }

  Future<void> removeMedia(String mediaId) async {
    final repo = ref.read(mediaRepositoryProvider);
    await repo.removeMedia(mediaId);
    ref.invalidate(contentMediaProvider);
    ref.invalidate(liveContentMediaProvider);
  }
}

final mediaControllerProvider = Provider<MediaController>((ref) => MediaController(ref));

// 🚨 Persistent Global Background using SharedPreferences
class GlobalBibleBgNotifier extends AsyncNotifier<String?> {
  static const _storageKey = 'global_bible_bg_path';

  @override
  Future<String?> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_storageKey);
  }

  Future<void> setBackground(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, path);
    state = AsyncData(path);
  }

  Future<void> clearBackground() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
    state = const AsyncData(null);
  }
}

final globalBibleBgProvider = AsyncNotifierProvider<GlobalBibleBgNotifier, String?>(
  GlobalBibleBgNotifier.new,
);

// 🚨 The Media Router with Fallback Logic
final liveContentMediaProvider = FutureProvider.autoDispose<List<ContentMedia>>((ref) async {
  final content = ref.watch(livePresentationProvider.select((state) => state.content));
  if (content == null) return [];

  final repo = ref.watch(mediaRepositoryProvider);
  final specificMedia = await repo.getMediaForContent(content.id);

  // 1. If Verse-Specific or Song-Specific media exists, use it instantly.
  if (specificMedia.isNotEmpty) return specificMedia;

  // 2. If it is a Bible verse and has NO specific media, inject the Global Fallback!
  if (content.type == 'bible') {
    final globalBgAsync = ref.watch(globalBibleBgProvider);
    final globalBg = globalBgAsync.valueOrNull;
    if (globalBg != null) {
      return [
        ContentMedia(
          id: 'GLOBAL_BIBLE',
          contentId: content.id,
          mediaType: MediaType.video,
          filePath: globalBg,
          isBackground: true,
          createdAt: DateTime.now(),
        )
      ];
    }
  }

  return [];
});

// --- NEW STYLE PROVIDERS ---
final presentationFontProvider = StateProvider<String>((ref) => 'Suravaram');
final presentationFontSizeProvider = StateProvider<double>((ref) => 180.0);
final presentationFontColorProvider = StateProvider<int>((ref) => 0xFFFFFFFF); // White
final presentationShadowIntensityProvider = StateProvider<double>((ref) => 1.0); // 0.0 to 2.0

// --- UPDATED PAYLOAD PROVIDER ---
final renderPayloadProvider = Provider.autoDispose<RenderPayload>((ref) {
  final liveState = ref.watch(livePresentationProvider);
  final slides = ref.watch(liveGeneratedSlidesProvider);
  final fontName = ref.watch(presentationFontProvider);
  final fontSize = ref.watch(presentationFontSizeProvider);
  final fontColor = ref.watch(presentationFontColorProvider);
  final shadowIntensity = ref.watch(presentationShadowIntensityProvider);
  final mediaListAsync = ref.watch(liveContentMediaProvider);

  String text = '';
  if (liveState.content != null && slides.isNotEmpty && liveState.slideIndex >= 0 && liveState.slideIndex < slides.length) {
    text = slides[liveState.slideIndex].content.replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').trim();
  }

  String? mediaPath;
  final bgMedia = mediaListAsync.valueOrNull?.where((m) => m.isBackground).firstOrNull;
  mediaPath = bgMedia?.filePath;

  return RenderPayload(
    contentText: text,
    mediaPath: mediaPath,
    fontName: fontName,
    isBlack: liveState.isBlack,
    fontSize: fontSize,
    fontColorValue: fontColor,
    shadowIntensity: shadowIntensity,
  );
});