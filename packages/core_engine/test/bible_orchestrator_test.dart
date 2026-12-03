import 'package:bible_engine/bible_engine.dart';
import 'package:core_engine/core_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeBibleRepository implements BibleRepository {
  List<String>? initializedTranslations;

  @override
  Future<void> initialize(List<String> translationIds) async {
    initializedTranslations = List<String>.from(translationIds);
  }

  @override
  Future<List<Scripture>> getChapter({
    required String translationId,
    required int bookNum,
    required int chapterNum,
  }) async =>
      const [];

  @override
  Future<BibleTranslation> getTranslationMetadata(String translationId) async =>
      BibleTranslation(
        id: translationId,
        name: translationId,
        language: 'ENG',
        bookNames: const [],
        fontStack: 'Roboto',
      );

  @override
  Future<Scripture> getVerse({
    required String translationId,
    required int bookNum,
    required int chapterNum,
    required int verseNum,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<List<Scripture>> search({
    required String translationId,
    required String query,
    int limit = 50,
    int offset = 0,
  }) async =>
      const [];
}

void main() {
  test('BibleInitialization initializes ENG_KJV and SPA_RV (not SPA_RVR)', () async {
    final fakeRepo = _FakeBibleRepository();
    final container = ProviderContainer(
      overrides: [
        bibleRepositoryProvider.overrideWithValue(fakeRepo),
      ],
    );
    addTearDown(container.dispose);

    await container.read(bibleInitializationProvider.future);

    expect(fakeRepo.initializedTranslations, equals(['ENG_KJV', 'SPA_RV']));
  });
}
