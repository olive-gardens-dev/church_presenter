import 'package:uuid/uuid.dart';
import '../../song_engine.dart';

class LegacyDatabaseSanitizer {
  static final Uuid _uuid = const Uuid();

  /// Processes a single language track, enforcing the 2-lines per slide hard rule.
  static List<String> _processTrack(String rawXml) {
    if (rawXml.isEmpty || rawXml == 'null') return [];

    // 1. Split by the legacy <slide> delimiters
    final slides = rawXml.split(RegExp(r'<slide>', caseSensitive: false));
    List<String> finalChunks = [];

    for (var slide in slides) {
      // 2. Convert <br> to \n and strip out all rogue HTML tags
      String clean = slide
          .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n')
          .replaceAll(RegExp(r'<[^>]*>'), '')
          .trim();

      if (clean.isEmpty) continue;

      // 3. 🚨 THE HARD RULE: Force 2 lines per slide maximum.
      final lines = clean.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

      for (int i = 0; i < lines.length; i += 2) {
        if (i + 1 < lines.length) {
          finalChunks.add('${lines[i]}\n${lines[i + 1]}'); // Exactly 2 lines
        } else {
          finalChunks.add(lines[i]); // 1 line leftover
        }
      }
    }
    return finalChunks;
  }

  /// 🚨 THE FIX: Dynamically infers the correct language from the category name
  static String _inferLanguage(String categoryName) {
    final catLower = categoryName.toLowerCase();
    if (catLower.contains('hindi') || catLower.contains('hi-')) return 'Hindi';
    if (catLower.contains('english') || catLower.contains('eng')) return 'English';
    if (catLower.contains('malayalam') || catLower.contains('ml')) return 'Malayalam';
    if (catLower.contains('tamil') || catLower.contains('ta')) return 'Tamil';
    if (catLower.contains('kannada')) return 'Kannada';
    if (catLower.contains('spanish')) return 'Spanish';
    if (catLower.contains('nyishi')) return 'Nyishi';
    if (catLower.contains('telugu') || catLower.contains('tel')) return 'Telugu';

    // If it is completely unknown (e.g. "Sunday School"), tag it as Unknown
    // so the Riverpod provider can handle it dynamically.
    return 'Unknown';
  }

  /// Intercepts dirty SQLite rows, applies the 2-line rule, and zips bilingual tracks.
  static WorshipContent parseAndSanitize(Map<String, dynamic> row, String categoryName) {
    final String rawSlide1 = (row['slide_raw'] ?? row['slide'] ?? '').toString();
    final String rawSlide2 = (row['slide2_raw'] ?? row['slide2'] ?? '').toString();

    // Aggressively format both tracks to strictly adhere to the 2-line rule
    List<String> track1 = _processTrack(rawSlide1);
    List<String> track2 = _processTrack(rawSlide2);

    bool hasValidTrack2 = track2.isNotEmpty;
    List<ContentSection> masterSections = [];

    int maxSlides = track1.length > track2.length ? track1.length : track2.length;
    int verseCounter = 1;

    // Zip the tracks together into UNIFIED sections
    for (int i = 0; i < maxSlides; i++) {
      String s1 = i < track1.length ? track1[i] : '';
      String s2 = (hasValidTrack2 && i < track2.length) ? track2[i] : '';

      // Skip ghost slides
      if (s1.isEmpty && s2.isEmpty) continue;

      String combinedContent = s1;
      if (s1.isNotEmpty && s2.isNotEmpty) {
        // Zip bilingual tracks into one slide separated by a double line break for readability
        combinedContent += '\n\n$s2';
      } else if (s1.isEmpty && s2.isNotEmpty) {
        combinedContent = s2;
      }

      // Incrementally name them "Verse 1", "Verse 2" so the UI builds correctly
      masterSections.add(ContentSection(
        id: _uuid.v4(),
        type: 'verse',
        name: 'Verse $verseCounter',
        contentRaw: combinedContent,
        sortOrder: verseCounter,
        repeatCount: 1,
      ));

      verseCounter++;
    }

    final String contentId = _uuid.v4();

    final masterArrangement = ContentArrangement(
      id: _uuid.v4(),
      contentId: contentId,
      name: 'Master',
      isMaster: true,
      orderedSections: masterSections,
    );

    // 🚨 THE FIX: Assign the actual inferred language instead of 'Telugu'
    final String resolvedLanguage = hasValidTrack2 ? 'Bilingual' : _inferLanguage(categoryName);

    // Return the perfectly sanitized Worship Content
    return WorshipContent(
      id: contentId,
      parentId: null,
      title: row['name']?.toString() ?? 'Unknown Title',
      type: 'song',
      language: resolvedLanguage, // 🚨 Now properly handles 10+ languages
      createdAt: DateTime.now(),
      modifiedAt: DateTime.now(),
      metadata: ContentMetadata(
        defaultKey: row['key_raw']?.toString() ?? '',
        preferredFont: row['font']?.toString() ?? 'Suravaram',
        copyright: row['copyright']?.toString() ?? '',
        notes: row['notes']?.toString() ?? '',
        defaultBpm: 0,
        themes: [],
        tags: [categoryName],
      ),
      masterSections: masterSections,
      arrangements: [masterArrangement],
    );
  }
}