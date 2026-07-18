import '../models/bible_reference.dart';
import '../models/bible_translation.dart';

class ReferenceParser {
  /// Parses standard strings like "John 3:16", "1 John 3", or "Song of Solomon 2:4".
  static BibleReference? parse(String query, BibleTranslation translation) {
    // Regex Breakdown:
    // Group 1: Book Name (handles leading numbers like "1 John" and spaces)
    // Group 2: Chapter Number
    // Group 3: Verse Number (optional)
    final regex = RegExp(r'^(\d?\s*[a-zA-Z\s]+?)\s+(\d+)(?::(\d+))?$');
    final match = regex.firstMatch(query.trim());

    if (match == null) return null;

    final rawBookName = match.group(1)?.trim();
    final chapterStr = match.group(2);
    final verseStr = match.group(3);

    if (rawBookName == null || chapterStr == null) return null;

    final chapterNum = int.tryParse(chapterStr);
    if (chapterNum == null) return null;

    final verseNum = verseStr != null ? int.tryParse(verseStr) : null;

    // Map the string name to the database index
    final bookNum = _resolveBookNumber(rawBookName, translation.bookNames);
    if (bookNum == -1) return null;

    return BibleReference(
      bookNum: bookNum,
      chapterNum: chapterNum,
      verseNum: verseNum,
    );
  }

  /// Normalizes the query and compares it against the translation's book array
  static int _resolveBookNumber(String queryBook, List<String> bookNames) {
    final normalizedQuery = _normalize(queryBook);

    for (int i = 0; i < bookNames.length; i++) {
      if (_normalize(bookNames[i]) == normalizedQuery) {
        return i + 1; // SQLite bookNum is strictly 1-indexed
      }
    }
    return -1;
  }

  /// Strips all spaces and forces lowercase for robust comparison
  static String _normalize(String input) {
    return input.toLowerCase().replaceAll(RegExp(r'\s+'), '');
  }
}