import 'dart:math';

class DuplicateMatch {
  final String existingContentId;
  final String existingTitle;
  final double similarityScore; // 0.0 to 1.0 (1.0 = identical)

  DuplicateMatch({
    required this.existingContentId,
    required this.existingTitle,
    required this.similarityScore,
  });
}

class DeduplicationService {
  /// Compares a new title against a list of existing titles and returns high-probability matches.
  /// A similarity threshold of 0.85 means the strings are 85% identical.
  List<DuplicateMatch> findPotentialDuplicates({
    required String newTitle,
    required Map<String, String> existingContentDictionary, // { contentId : title }
    double threshold = 0.85,
  }) {
    List<DuplicateMatch> matches = [];
    final normalizedNewTitle = _normalizeString(newTitle);

    for (var entry in existingContentDictionary.entries) {
      final normalizedExistingTitle = _normalizeString(entry.value);
      final score = _calculateSimilarity(normalizedNewTitle, normalizedExistingTitle);

      if (score >= threshold) {
        matches.add(DuplicateMatch(
          existingContentId: entry.key,
          existingTitle: entry.value,
          similarityScore: score,
        ));
      }
    }

    // Sort highest similarity first
    matches.sort((a, b) => b.similarityScore.compareTo(a.similarityScore));
    return matches;
  }

  /// Normalizes strings for comparison by lowering case and removing punctuation/extra spaces.
  String _normalizeString(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s]'), '') // Remove punctuation
        .replaceAll(RegExp(r'\s+'), ' ')    // Condense spaces
        .trim();
  }

  /// Calculates the Levenshtein distance between two strings and converts it to a percentage (0.0 to 1.0).
  double _calculateSimilarity(String a, String b) {
    if (a == b) return 1.0;
    if (a.isEmpty || b.isEmpty) return 0.0;

    final maxLength = max(a.length, b.length);
    final distance = _levenshteinDistance(a, b);
    return 1.0 - (distance / maxLength);
  }

  int _levenshteinDistance(String a, String b) {
    List<List<int>> matrix = List.generate(
        a.length + 1, (i) => List.filled(b.length + 1, 0, growable: false),
        growable: false);

    for (int i = 0; i <= a.length; i++) {
      matrix[i][0] = i;
    }
    for (int j = 0; j <= b.length; j++) {
      matrix[0][j] = j;
    }

    for (int i = 1; i <= a.length; i++) {
      for (int j = 1; j <= b.length; j++) {
        final cost = (a[i - 1] == b[j - 1]) ? 0 : 1;
        matrix[i][j] = [
          matrix[i - 1][j] + 1,       // Deletion
          matrix[i][j - 1] + 1,       // Insertion
          matrix[i - 1][j - 1] + cost // Substitution
        ].reduce(min);
      }
    }
    return matrix[a.length][b.length];
  }
}