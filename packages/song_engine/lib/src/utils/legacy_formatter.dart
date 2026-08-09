class LegacyFormatter {
  /// Converts legacy XML/HTML tags into clean, multi-line strings
  /// that the new SlideRenderer understands.
  static List<String> parseLegacySlides(String rawSlideText) {
    if (rawSlideText.isEmpty) return [];

    // 1. Split the raw text by the legacy <slide> tag
    final rawSlides = rawSlideText.split(RegExp(r'<slide>', caseSensitive: false));

    return rawSlides
        .map((slide) {
      // 2. Replace <BR> with actual newlines to enforce the 2-line rule
      return slide
          .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n')
          .replaceAll(RegExp(r'<[^>]*>'), '') // Strip any remaining rogue HTML
          .trim();
    })
        .where((slide) => slide.isNotEmpty)
        .toList();
  }
}