import '../models/content_section.dart';
import '../models/presentation_slide.dart';
import 'splitters/slide_splitters.dart';

enum SplitMode {
  manual,
  lineCount,
  smart
}

class SlideGeneratorService {
  /// Generates a list of presentation-ready slides from an immutable ContentSection.
  ///
  /// [section]: The domain model containing the raw text.
  /// [mode]: The desired split strategy.
  /// [config]: Configures limits like lines-per-slide or explicit delimiters.
  List<PresentationSlide> generateFromSection(
      ContentSection section, {
        SplitMode mode = SplitMode.lineCount,
        SplitConfiguration config = const SplitConfiguration(),
      }) {
    // 1. Select the appropriate Strategy
    SlideSplitter splitter;
    switch (mode) {
      case SplitMode.manual:
        splitter = ManualSplitter();
        break;
      case SplitMode.smart:
        splitter = SmartSplitter();
        break;
      case SplitMode.lineCount:
      default:
        splitter = LineCountSplitter();
        break;
    }

    // 2. Execute the split logic on the raw, immutable text
    final List<String> textChunks = splitter.split(section.contentRaw, config);

    // 3. Map the raw string chunks into structured PresentationSlide objects
    final List<PresentationSlide> slides = [];
    for (int i = 0; i < textChunks.length; i++) {
      slides.add(
        PresentationSlide(
          // Generate a deterministic ID based on the section and index
          // (Useful if the UI needs stable keys for animations/transitions)
          id: '${section.id}_slide_$i',
          sectionId: section.id,
          sectionName: section.name,
          slideIndex: i,
          content: textChunks[i],
        ),
      );
    }

    return slides;
  }

  /// Convenience method to generate slides for an entire list of sections
  /// (e.g., an entire WorshipContent object) in order.
  List<PresentationSlide> generateFromSections(
      List<ContentSection> sections, {
        SplitMode mode = SplitMode.lineCount,
        SplitConfiguration config = const SplitConfiguration(),
      }) {
    final List<PresentationSlide> allSlides = [];

    // Sort sections just in case they were retrieved out of order
    final sortedSections = List<ContentSection>.from(sections)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    for (final section in sortedSections) {
      // Handle repeat counts (e.g., playing a Chorus 2 times in a row)
      for (int r = 0; r < section.repeatCount; r++) {
        final generated = generateFromSection(section, mode: mode, config: config);
        allSlides.addAll(generated);
      }
    }

    return allSlides;
  }
}