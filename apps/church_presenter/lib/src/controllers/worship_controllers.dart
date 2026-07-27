import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:songs_engine/song_engine.dart';
import 'package:uuid/uuid.dart';
import 'package:presentation_engine/presentation_engine.dart';
import 'package:output_engine/output_engine.dart';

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
  final allContent = await repo.searchContent('');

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

  List<WorshipContent> results = await repo.searchContent(query);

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
final activeArrangementIdProvider = StateProvider<String?>((ref) => null);

final generatedSlidesProvider = Provider.autoDispose<List<PresentationSlide>>((ref) {
  final content = ref.watch(selectedWorshipContentProvider);
  final activeArrId = ref.watch(activeArrangementIdProvider);
  final generator = ref.watch(slideGeneratorServiceProvider);

  if (content == null) return [];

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

final presentationFontProvider = StateProvider<String>((ref) => 'Roboto');

// BUG 2 FIX: Select ONLY the content.id so slides changing don't trigger a video reload!
final liveContentMediaProvider = FutureProvider.autoDispose<List<ContentMedia>>((ref) async {
  final contentId = ref.watch(livePresentationProvider.select((state) => state.content?.id));
  if (contentId == null) return [];

  final repo = ref.watch(mediaRepositoryProvider);
  return await repo.getMediaForContent(contentId);
});

// // REVERTED FIX: Watch the whole state to ensure the provider stays alive
// final liveContentMediaProvider = FutureProvider.autoDispose<List<ContentMedia>>((ref) async {
//   final liveState = ref.watch(livePresentationProvider);
//   if (liveState.content == null) return [];
//
//   final repo = ref.watch(mediaRepositoryProvider);
//   return await repo.getMediaForContent(liveState.content!.id);
// });

// BULLETPROOF PAYLOAD: Safe array bounds checking, guarantees no null-reference crashes on fast song switches
final renderPayloadProvider = Provider.autoDispose<RenderPayload>((ref) {
  final liveState = ref.watch(livePresentationProvider);
  final slides = ref.watch(liveGeneratedSlidesProvider);
  final fontName = ref.watch(presentationFontProvider);
  final mediaListAsync = ref.watch(liveContentMediaProvider);

  String text = '';
  // The Strict Safety Bounds Check
  if (liveState.content != null && slides.isNotEmpty && liveState.slideIndex >= 0 && liveState.slideIndex < slides.length) {
    text = slides[liveState.slideIndex].content.replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').trim();
  }

  String? mediaPath;
  mediaListAsync.whenData((mediaList) {
    final bgMedia = mediaList.where((m) => m.isBackground).firstOrNull;
    mediaPath = bgMedia?.filePath;
  });

  return RenderPayload(
    contentText: text,
    mediaPath: mediaPath,
    fontName: fontName,
    isBlack: liveState.isBlack,
  );
});
//
// // BUG 3 FIX: Safe payload generation that handles mismatched indices during rapid song switching
// final renderPayloadProvider = Provider.autoDispose<RenderPayload>((ref) {
//   final liveState = ref.watch(livePresentationProvider);
//   final slides = ref.watch(liveGeneratedSlidesProvider);
//   final fontName = ref.watch(presentationFontProvider);
//   final mediaListAsync = ref.watch(liveContentMediaProvider);
//
//   String text = '';
//   if (liveState.content != null && slides.isNotEmpty && liveState.slideIndex >= 0 && liveState.slideIndex < slides.length) {
//     text = slides[liveState.slideIndex].content.replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').trim();
//   }
//
//   String? mediaPath;
//   // Use valueOrNull to persist the old mediaPath while the new one is loading
//   final bgMedia = mediaListAsync.valueOrNull?.where((m) => m.isBackground).firstOrNull;
//   mediaPath = bgMedia?.filePath;
//
//   return RenderPayload(
//     contentText: text,
//     mediaPath: mediaPath,
//     fontName: fontName,
//     isBlack: liveState.isBlack,
//   );
// });