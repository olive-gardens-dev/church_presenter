import '../domain/models.dart';
import 'analysis_text_normalizer.dart';

class FingerprintGenerator {
  final AnalysisTextNormalizer _normalizer;
  FingerprintGenerator(this._normalizer);

  AnalyzedSlide process(OriginalSongSlide slide) {
    final text = slide.rawContent;
    return AnalyzedSlide(
      original: slide,
      analysisText: text,
      exactFingerprint: _normalizer.normalizeForExactComparison(text),
      punctuationFreeFingerprint: _normalizer.normalizeForPunctuationFreeComparison(text),
      wordSignature: _normalizer.createWordSignature(text),
    );
  }
}