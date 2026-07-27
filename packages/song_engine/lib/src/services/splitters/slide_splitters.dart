import 'package:meta/meta.dart';

/// The configuration object passed to the splitters
@immutable
class SplitConfiguration {
  final int linesPerSlide;
  final String manualDelimiter;
  final int maxCharactersPerSlide; // Used by Smart Split

  const SplitConfiguration({
    this.linesPerSlide = 4,
    this.manualDelimiter = '---',
    this.maxCharactersPerSlide = 120,
  });
}

/// Abstract base class for all split strategies
abstract class SlideSplitter {
  /// Takes raw immutable text and yields a list of formatted slide strings.
  List<String> split(String rawText, SplitConfiguration config);

  /// Helper to normalize legacy VerseVIEW <br> tags into native Dart line breaks
  /// before any splitting logic occurs.
  String normalizeLineBreaks(String text) {
    return text.replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').trim();
  }
}

/// STRATEGY 1: Line Count Splitter
/// Breaks content strictly by a set number of lines (e.g., 2 or 4 lines per slide).
class LineCountSplitter extends SlideSplitter {
  @override
  List<String> split(String rawText, SplitConfiguration config) {
    final normalized = normalizeLineBreaks(rawText);
    final lines = normalized.split('\n');
    final List<String> slides = [];

    StringBuffer currentSlide = StringBuffer();
    int currentLineCount = 0;

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue; // Skip empty lines to keep slides clean

      if (currentLineCount > 0) {
        currentSlide.writeln();
      }
      currentSlide.write(line);
      currentLineCount++;

      if (currentLineCount >= config.linesPerSlide || i == lines.length - 1) {
        slides.add(currentSlide.toString());
        currentSlide.clear();
        currentLineCount = 0;
      }
    }

    return slides.isNotEmpty ? slides : [normalized];
  }
}

/// STRATEGY 2: Manual Splitter
/// Respects explicit markers inserted by the user or double line breaks.
class ManualSplitter extends SlideSplitter {
  @override
  List<String> split(String rawText, SplitConfiguration config) {
    final normalized = normalizeLineBreaks(rawText);

    // First, try splitting by the explicit manual delimiter (e.g., "---")
    if (normalized.contains(config.manualDelimiter)) {
      return normalized
          .split(config.manualDelimiter)
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    // Fallback: Treat double line breaks (\n\n) as intentional slide breaks
    final chunks = normalized.split(RegExp(r'\n\s*\n'));
    return chunks.map((c) => c.trim()).where((c) => c.isNotEmpty).toList();
  }
}

/// STRATEGY 3: Smart Splitter (NLP-Lite)
/// Intelligently splits paragraphs or heavy liturgy by punctuation and natural breathing pauses.
class SmartSplitter extends SlideSplitter {
  @override
  List<String> split(String rawText, SplitConfiguration config) {
    final normalized = normalizeLineBreaks(rawText).replaceAll('\n', ' ');
    final List<String> slides = [];

    // Regex matches end of sentences (. ! ?) or strong pauses (; ,)
    // We prioritize sentence enders, but fall back to commas if a sentence is too long.
    final RegExp sentenceBreak = RegExp(r'(?<=[.!?])\s+');
    final RegExp pauseBreak = RegExp(r'(?<=[;,])\s+');

    final sentences = normalized.split(sentenceBreak);
    StringBuffer currentSlide = StringBuffer();

    for (int i = 0; i < sentences.length; i++) {
      String sentence = sentences[i].trim();
      if (sentence.isEmpty) continue;

      // If a single sentence is incredibly long (e.g., imported liturgy), we must break it further
      if (sentence.length > config.maxCharactersPerSlide) {
        final phrases = sentence.split(pauseBreak);
        for (String phrase in phrases) {
          if ((currentSlide.length + phrase.length) > config.maxCharactersPerSlide && currentSlide.isNotEmpty) {
            slides.add(currentSlide.toString().trim());
            currentSlide.clear();
          }
          currentSlide.write('$phrase ');
        }
      } else {
        // Normal sentence processing
        if ((currentSlide.length + sentence.length) > config.maxCharactersPerSlide && currentSlide.isNotEmpty) {
          slides.add(currentSlide.toString().trim());
          currentSlide.clear();
        }
        currentSlide.write('$sentence ');
      }
    }

    if (currentSlide.isNotEmpty) {
      slides.add(currentSlide.toString().trim());
    }

    return slides.isNotEmpty ? slides : [normalized];
  }
}