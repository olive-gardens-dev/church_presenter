class AnalysisTextNormalizer {
  String normalizeForExactComparison(String input) {
    return input.toLowerCase().replaceAll(RegExp(r'<br>', caseSensitive: false), ' ').trim();
  }

  String normalizeForPunctuationFreeComparison(String input) {
    final base = normalizeForExactComparison(input);
    return base.replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), '').replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String createWordSignature(String input) {
    final words = normalizeForPunctuationFreeComparison(input).split(' ').where((w) => w.length > 2).toList();
    words.sort();
    return words.join('');
  }
}