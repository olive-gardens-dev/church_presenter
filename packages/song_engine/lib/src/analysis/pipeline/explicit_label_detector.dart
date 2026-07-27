import '../domain/enums.dart';
import '../domain/models.dart';

class ExplicitLabelDetector {
  List<ExplicitLabelDetection> detect(List<AnalyzedSlide> slides) {
    List<ExplicitLabelDetection> detections = [];
    final regex = RegExp(r'^\[?(verse|v|chorus|c|bridge|b|pre-chorus|pc|tag|outro)\]?\s*(\d+)?[:\]]?', caseSensitive: false);

    for (var slide in slides) {
      final firstLine = slide.analysisText.replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').split('\n').first.trim();
      final match = regex.firstMatch(firstLine);

      if (match != null) {
        final label = match.group(1)!.toLowerCase();
        final numberStr = match.group(2);
        final number = numberStr != null ? int.tryParse(numberStr) : null;

        SongSectionType type = SongSectionType.unknown;
        if (label.startsWith('v')) type = SongSectionType.verse;
        if (label.startsWith('c')) type = SongSectionType.chorus;
        if (label.startsWith('b')) type = SongSectionType.bridge;
        if (label.startsWith('p')) type = SongSectionType.preChorus;
        if (label == 'tag') type = SongSectionType.tag;
        if (label == 'outro') type = SongSectionType.outro;

        if (type != SongSectionType.unknown) {
          detections.add(ExplicitLabelDetection(
            type: type, sectionNumber: number, slideIndex: slide.original.slideIndex,
            matchedText: match.group(0)!, confidence: 100.0,
          ));
        }
      }
    }
    return detections;
  }
}