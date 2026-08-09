import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:songs_engine/song_engine.dart';
import 'package:uuid/uuid.dart';
import 'package:presentation_engine/presentation_engine.dart';
import 'package:output_engine/output_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';
// 🚨 PHASE 3: Import the new broadcast engine
import 'package:broadcast_engine/broadcast_engine.dart';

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
    results = await repo.searchContent(query);
  } else {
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

final selectedWorshipContentProvider = StateProvider<WorshipContent?>((ref) => null);

// 🚨 UPDATED: Handles transient RAM bypassing & Auto-renaming "Verse 1" bugs
final activeWorshipContentProvider = FutureProvider.autoDispose<WorshipContent?>((ref) async {
  final shallowContent = ref.watch(selectedWorshipContentProvider);
  if (shallowContent == null) return null;

  // 🚨 PHASE 1 BRIDGING: If item is marked transient (RAM-only), bypass SQLite query entirely
  if (shallowContent.isTransient || shallowContent.masterSections.isNotEmpty) {
    return shallowContent;
  }

  WorshipContent? content = shallowContent;
  final repo = ref.watch(worshipContentRepositoryProvider);
  content = await repo.getContentById(shallowContent.id);

  if (content == null) return null;

  // Auto-correct legacy database section names where everything is "Verse 1"
  bool needsRename = content.masterSections.length > 1 &&
      content.masterSections.every((s) => s.name.toLowerCase().trim() == 'verse 1' || s.name.toLowerCase().trim() == 'verse');

  if (needsRename) {
    final fixedSections = <ContentSection>[];
    for (int i = 0; i < content.masterSections.length; i++) {
      final sec = content.masterSections[i];
      fixedSections.add(ContentSection(
        id: sec.id,
        type: sec.type,
        name: 'Verse ${i + 1}',
        contentRaw: sec.contentRaw,
        sortOrder: sec.sortOrder,
        repeatCount: sec.repeatCount,
      ));
    }

    content = WorshipContent(
      id: content.id,
      parentId: content.parentId,
      title: content.title,
      type: content.type,
      language: content.language,
      createdAt: content.createdAt,
      modifiedAt: content.modifiedAt,
      metadata: content.metadata,
      masterSections: fixedSections,
      arrangements: content.arrangements,
      isTransient: content.isTransient,
    );
  }

  return content;
});

final activeArrangementIdProvider = StateProvider<String?>((ref) => null);

final generatedSlidesProvider = Provider.autoDispose<List<PresentationSlide>>((ref) {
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
    config: const SplitConfiguration(linesPerSlide: 2), // 🚨 FIX: Strict 2 lines per slide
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
    config: const SplitConfiguration(linesPerSlide: 2), // 🚨 FIX: Strict 2 lines per slide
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

final liveContentMediaProvider = FutureProvider.autoDispose<List<ContentMedia>>((ref) async {
  final content = ref.watch(livePresentationProvider.select((state) => state.content));
  if (content == null) return [];

  final repo = ref.watch(mediaRepositoryProvider);
  final specificMedia = await repo.getMediaForContent(content.id);

  if (specificMedia.isNotEmpty) return specificMedia;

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

final presentationFontProvider = StateProvider<String>((ref) => 'Suravaram');
final presentationFontSizeProvider = StateProvider<double>((ref) => 180.0);
final presentationFontColorProvider = StateProvider<int>((ref) => 0xFFFFFFFF);
final presentationShadowIntensityProvider = StateProvider<double>((ref) => 1.0);

final renderPayloadProvider = Provider.autoDispose<RenderPayload>((ref) {
  final liveState = ref.watch(livePresentationProvider);
  final slides = ref.watch(liveGeneratedSlidesProvider);
  final fontName = ref.watch(presentationFontProvider);
  final fontSize = ref.watch(presentationFontSizeProvider);
  final fontColor = ref.watch(presentationFontColorProvider);
  final shadowIntensity = ref.watch(presentationShadowIntensityProvider);
  final mediaListAsync = ref.watch(liveContentMediaProvider);

  String text = '';
  String? referenceText;

  // Plumb the reference locally too
  if (liveState.content?.type == 'bible') {
    referenceText = liveState.content?.title;
  }

  if (liveState.content != null && slides.isNotEmpty && liveState.slideIndex >= 0 && liveState.slideIndex < slides.length) {
    text = slides[liveState.slideIndex].content.replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').trim();
    // 🚨 PHASE 5: Strip chords from the localized RenderPayload provider used in Inspectors
    text = text.replaceAll(RegExp(r'\[.*?\]'), '').replaceAll('  ', ' ').trim();
  }

  String? mediaPath;
  final bgMedia = mediaListAsync.valueOrNull?.where((m) => m.isBackground).firstOrNull;
  mediaPath = bgMedia?.filePath;

  return RenderPayload(
    contentText: text,
    referenceText: referenceText,
    mediaPath: mediaPath,
    fontName: fontName,
    isBlack: liveState.isBlack,
    fontSize: fontSize,
    fontColorValue: fontColor,
    shadowIntensity: shadowIntensity,
  );
});

// -----------------------------------------------------------------------------
// 🚨 PHASE 3: OBS BROADCAST SERVER PROVIDERS
// -----------------------------------------------------------------------------

/// Manages the lifecycle of the actual HTTP/WebSocket server engine.
final broadcastServerProvider = Provider<BroadcastServer>((ref) {
  final server = BroadcastServer(port: 8080);

  // Safely kill the server port if the app is closed or hot-reloaded
  ref.onDispose(() {
    server.stop();
  });

  return server;
});

/// Tracks the UI state (whether the user has toggled the stream ON or OFF)
final isBroadcastActiveProvider = StateProvider<bool>((ref) => false);