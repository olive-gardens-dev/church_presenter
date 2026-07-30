import 'package:uuid/uuid.dart';
import '../../song_engine.dart';
import '../models/worship_content.dart';

class LegacyDatabaseSanitizer {
  static final Uuid _uuid = const Uuid();

  /// Intercepts dirty SQLite rows, destroys ghost slides, and zips bilingual tracks.
  static WorshipContent parseAndSanitize(Map<String, dynamic> row) {
    final String rawSlide1 = (row['slide_raw'] ?? row['slide'] ?? '').toString();
    final String rawSlide2 = (row['slide2_raw'] ?? row['slide2'] ?? '').toString();

    // 1. Split by the legacy <slide> delimiters
    List<String> track1 = rawSlide1.split(RegExp(r'<slide>', caseSensitive: false)).map((e) => e.trim()).toList();
    List<String> track2 = rawSlide2.split(RegExp(r'<slide>', caseSensitive: false)).map((e) => e.trim()).toList();

    // 2. Clean trailing empty splits caused by a final <slide> tag
    if (track1.isNotEmpty && track1.last.isEmpty) track1.removeLast();
    if (track2.isNotEmpty && track2.last.isEmpty) track2.removeLast();

    // 3. Detect if Track 2 is just empty placeholder garbage
    bool hasValidTrack2 = track2.any((s) => s.replaceAll(RegExp(r'<[^>]*>'), '').trim().isNotEmpty);

    List<ContentSection> masterSections = [];
    int maxSlides = track1.length > track2.length ? track1.length : track2.length;

    int validSlideCount = 1;

    // 4. Zip the tracks together into UNIFIED sections
    for (int i = 0; i < maxSlides; i++) {
      String s1 = i < track1.length ? track1[i] : '';
      String s2 = (hasValidTrack2 && i < track2.length) ? track2[i] : '';

      // 🚨 KILL GHOST SLIDES: If both tracks are empty, skip entirely
      if (s1.isEmpty && s2.isEmpty) continue;

      String combinedContent = s1;
      if (s1.isNotEmpty && s2.isNotEmpty) {
        // Zip bilingual tracks into one slide separated by a line break
        combinedContent += '\n<br>\n' + s2;
      } else if (s1.isEmpty && s2.isNotEmpty) {
        combinedContent = s2;
      }

      // We assign clean, sequential names, ignoring the database's broken numbering
      masterSections.add(ContentSection(
        id: _uuid.v4(),
        type: 'verse',
        name: 'Slide $validSlideCount',
        contentRaw: combinedContent,
        sortOrder: validSlideCount,
        repeatCount: 1,
      ));

      validSlideCount++;
    }

    // 5. Return the perfectly sanitized Worship Content
    return WorshipContent(
      id: row['id'].toString(),
      parentId: null,
      title: row['name']?.toString() ?? 'Unknown Title',
      type: 'song',
      language: hasValidTrack2 ? 'Bilingual' : 'Telugu',
      createdAt: DateTime.now(),
      modifiedAt: DateTime.now(),
      metadata: ContentMetadata(
        defaultKey: row['key_raw']?.toString() ?? '',
        defaultBpm: 0,
        themes: [],
      ),
      masterSections: masterSections,
      arrangements: [], // Master(Auto) will automatically take over the clean sequence
    );
  }
}