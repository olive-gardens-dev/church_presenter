import '../domain/enums.dart';
import '../domain/models.dart';

class ConflictResolver {
  List<SongSection> resolve(List<ExplicitLabelDetection> labels, List<CandidateBlock> blocks, int totalSlides) {
    List<SongSection> finalSections = [];
    int currentSectionStart = 0;
    SongSectionType currentType = SongSectionType.verse;
    int currentNumber = 1;

    for (int i = 0; i < totalSlides; i++) {
      final labelMatch = labels.where((l) => l.slideIndex == i).firstOrNull;
      if (labelMatch != null) {
        if (i > currentSectionStart) {
          finalSections.add(SongSection(
            type: currentType, sectionNumber: currentType == SongSectionType.verse ? currentNumber : null,
            startSlideIndex: currentSectionStart, endSlideIndex: i - 1,
            confidenceScore: 100.0, confidenceLevel: ConfidenceLevel.certain, detectionMethod: DetectionMethod.explicitLabel,
          ));
          if (currentType == SongSectionType.verse) currentNumber++;
        }
        currentSectionStart = i;
        currentType = labelMatch.type;
        if (labelMatch.sectionNumber != null) currentNumber = labelMatch.sectionNumber!;
      }
    }

    if (currentSectionStart < totalSlides) {
      finalSections.add(SongSection(
        type: currentType, sectionNumber: currentType == SongSectionType.verse ? currentNumber : null,
        startSlideIndex: currentSectionStart, endSlideIndex: totalSlides - 1,
        confidenceScore: 100.0, confidenceLevel: ConfidenceLevel.certain, detectionMethod: DetectionMethod.explicitLabel,
      ));
    }

    return finalSections;
  }
}