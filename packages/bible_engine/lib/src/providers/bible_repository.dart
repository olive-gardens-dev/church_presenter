import '../models/bible_translation.dart';
import '../models/scripture.dart';

abstract class BibleRepository {
  /// Initializes the underlying storage mechanism and ensures databases are mounted.
  Future<void> initialize(List<String> translationIds);

  /// Retrieves the configuration metadata for a specific translation.
  Future<BibleTranslation> getTranslationMetadata(String translationId);

  /// Retrieves a single verse based on exact coordinates.
  Future<Scripture> getVerse({
    required String translationId,
    required int bookNum,
    required int chapterNum,
    required int verseNum,
  });

  /// Retrieves an entire chapter of scripture.
  Future<List<Scripture>> getChapter({
    required String translationId,
    required int bookNum,
    required int chapterNum,
  });

  /// Performs a text-based search across a specific translation.
  Future<List<Scripture>> search({
    required String translationId,
    required String query,
    int limit = 50,
    int offset = 0,
  });
}