import 'package:meta/meta.dart';

@immutable
class SynonymService {
  // A localized, offline dictionary of worship and theological terms.
  // In a production environment, this could be expanded via JSON/remote updates,
  // but keeping it in memory guarantees 0ms latency.
  final Map<String, List<String>> _dictionary = const {
    'forgiveness': ['grace', 'mercy', 'pardon', 'absolve'],
    'grace': ['forgiveness', 'mercy', 'unmerited favor'],
    'blood': ['cross', 'sacrifice', 'calvary', 'lamb', 'atonement'],
    'christmas': ['advent', 'birth', 'jesus', 'manger', 'noel', 'nativity'],
    'easter': ['resurrection', 'cross', 'empty tomb', 'arise', 'risen'],
    'communion': ['bread', 'wine', 'body', 'remembrance', 'supper', 'table'],
    'healing': ['restore', 'health', 'cure', 'physician', 'touch'],
    'faith': ['trust', 'believe', 'hope', 'confidence'],
    'praise': ['worship', 'exalt', 'magnify', 'adore', 'glorify'],
  };

  /// Parses a raw user query into an optimized SQLite FTS5 MATCH string.
  /// Example: user types "grace blood" ->
  /// Returns: "(grace OR forgiveness OR mercy) AND (blood OR cross OR sacrifice)"
  String buildFtsQuery(String rawQuery) {
    final tokens = rawQuery.trim().split(RegExp(r'\s+'));
    if (tokens.isEmpty || tokens.first.isEmpty) return '';

    List<String> matchGroups = [];

    for (var token in tokens) {
      // Clean token to prevent SQL syntax errors in FTS MATCH
      final cleanToken = token.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (cleanToken.isEmpty) continue;

      List<String> relatedTerms = [cleanToken];

      // Inject synonyms if the token matches a dictionary key
      if (_dictionary.containsKey(cleanToken)) {
        relatedTerms.addAll(_dictionary[cleanToken]!);
      }

      // Format for FTS5 (e.g., term1 OR term2)
      if (relatedTerms.length > 1) {
        // Wrap exact terms in quotes to handle multi-word synonyms safely
        final formattedTerms = relatedTerms.map((t) => '"$t"').join(' OR ');
        matchGroups.add('($formattedTerms)');
      } else {
        // Append a wildcard to the base word for auto-completion matching (e.g., "amaz*")
        matchGroups.add('"$cleanToken"*');
      }
    }

    // Require all matched groups/tokens to be present in the document
    return matchGroups.join(' AND ');
  }
}