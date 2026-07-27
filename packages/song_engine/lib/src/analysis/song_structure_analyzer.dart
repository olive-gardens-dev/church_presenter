import 'domain/models.dart';
import 'pipeline/analysis_text_normalizer.dart';
import 'pipeline/fingerprint_generator.dart';
import 'pipeline/explicit_label_detector.dart';
import 'pipeline/conflict_resolver.dart';

class SongStructureAnalyzer {
  final FingerprintGenerator _fingerprintGen = FingerprintGenerator(AnalysisTextNormalizer());
  final ExplicitLabelDetector _labelDetector = ExplicitLabelDetector();
  final ConflictResolver _resolver = ConflictResolver();

  SongStructure analyze({required String songId, required List<OriginalSongSlide> rawSlides}) {
    if (rawSlides.isEmpty) return SongStructure(songId: songId, sections: [], analysisVersion: '1.0.0');

    final analyzedSlides = rawSlides.map((s) => _fingerprintGen.process(s)).toList();
    final explicitLabels = _labelDetector.detect(analyzedSlides);

    // Core Engine Logic Execution
    final resolvedSections = _resolver.resolve(explicitLabels, [], rawSlides.length);

    return SongStructure(
      songId: songId,
      sections: resolvedSections,
      analysisVersion: '1.0.0',
    );
  }
}