import '../models/worship_content.dart';
import '../models/presentation_slide.dart';

enum ProviderSourceType {
  localDatabase,
  clipboard,
  localFile,
  webSearch,
  openLyrics,
  customPlugin,
}

class AcquisitionQuery {
  final String rawQuery;
  final String? targetLanguage;
  final Map<String, dynamic> options;

  const AcquisitionQuery({
    required this.rawQuery,
    this.targetLanguage,
    this.options = const {},
  });
}

class AcquisitionResult {
  final String id;
  final String title;
  final String sourceName;
  final ProviderSourceType sourceType;
  final String rawLyrics;
  final String? language;
  final Map<String, dynamic> metadata;
  final double confidenceScore;

  const AcquisitionResult({
    required this.id,
    required this.title,
    required this.sourceName,
    required this.sourceType,
    required this.rawLyrics,
    this.language,
    this.metadata = const {},
    this.confidenceScore = 1.0,
  });
}

abstract class ContentProvider {
  String get providerId;
  String get displayName;
  ProviderSourceType get sourceType;

  /// Searches or extracts raw content matching [query].
  Future<List<AcquisitionResult>> search(AcquisitionQuery query);

  /// Cleans rogue HTML/ads, unifies line breaks, and sanitizes incoming raw text.
  String normalize(String rawContent);

  /// Runs structural analysis and outputs a RAM-only [WorshipContent] object.
  Future<WorshipContent> analyze(AcquisitionResult result);

  /// Converts a transient [WorshipContent] directly into renderable slides.
  List<PresentationSlide> present(WorshipContent transientContent);
}