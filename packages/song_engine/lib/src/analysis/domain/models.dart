import 'enums.dart';

class OriginalSongSlide {
  final String id;
  final int slideIndex;
  final String rawContent;

  const OriginalSongSlide({required this.id, required this.slideIndex, required this.rawContent});
}

class AnalyzedSlide {
  final OriginalSongSlide original;
  final String analysisText;
  final String exactFingerprint;
  final String punctuationFreeFingerprint;
  final String wordSignature;

  const AnalyzedSlide({
    required this.original, required this.analysisText, required this.exactFingerprint,
    required this.punctuationFreeFingerprint, required this.wordSignature,
  });
}

class ExplicitLabelDetection {
  final SongSectionType type;
  final int? sectionNumber;
  final int slideIndex;
  final String matchedText;
  final double confidence;

  const ExplicitLabelDetection({
    required this.type, this.sectionNumber, required this.slideIndex,
    required this.matchedText, required this.confidence,
  });
}

class CandidateBlock {
  final int startSlideIndex;
  final int endSlideIndex;
  final List<AnalyzedSlide> slides;
  final String combinedFingerprint;

  const CandidateBlock({
    required this.startSlideIndex, required this.endSlideIndex,
    required this.slides, required this.combinedFingerprint,
  });
}

class SongSection {
  final SongSectionType type;
  final int? sectionNumber;
  final int startSlideIndex;
  final int endSlideIndex;
  final double confidenceScore;
  final ConfidenceLevel confidenceLevel;
  final DetectionMethod detectionMethod;
  final bool isUserConfirmed;

  const SongSection({
    required this.type, this.sectionNumber, required this.startSlideIndex, required this.endSlideIndex,
    required this.confidenceScore, required this.confidenceLevel, required this.detectionMethod, this.isUserConfirmed = false,
  });
}

class SongStructure {
  final String songId;
  final List<SongSection> sections;
  final String analysisVersion;

  const SongStructure({required this.songId, required this.sections, required this.analysisVersion});
}