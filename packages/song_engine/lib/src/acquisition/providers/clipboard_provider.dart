import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../content_provider.dart';
import '../../analysis/song_structure_analyzer.dart';
import '../../analysis/domain/models.dart';
import '../../analysis/domain/enums.dart';
import '../../models/content_section.dart';
import '../../models/worship_content.dart';
import '../../models/presentation_slide.dart';

class ClipboardProvider implements ContentProvider {
  @override
  String get providerId => 'provider_clipboard';

  @override
  String get displayName => 'Clipboard';

  @override
  ProviderSourceType get sourceType => ProviderSourceType.clipboard;

  final SongStructureAnalyzer _analyzer = SongStructureAnalyzer();
  final Uuid _uuid = const Uuid();

  @override
  Future<List<AcquisitionResult>> search(AcquisitionQuery query) async {
    final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
    final text = clipboardData?.text ?? '';

    if (text.trim().isEmpty) {
      return [];
    }

    return [
      AcquisitionResult(
        id: _uuid.v4(),
        title: query.rawQuery.isNotEmpty ? query.rawQuery : 'Pasted Content',
        sourceName: 'System Clipboard',
        sourceType: sourceType,
        rawLyrics: text,
        language: query.targetLanguage,
      )
    ];
  }

  @override
  String normalize(String rawContent) {
    String clean = rawContent.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    clean = clean.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return clean.trim();
  }

  @override
  Future<WorshipContent> analyze(AcquisitionResult result) async {
    final normalizedText = normalize(result.rawLyrics);

    final stanzas = normalizedText.split('\n\n');
    List<OriginalSongSlide> tempSlides = [];
    int slideIndex = 0;

    for (var stanza in stanzas) {
      if (stanza.trim().isEmpty) continue;

      final lines = stanza.trim().split('\n');

      // Enforce the 2-line hard rule during ingestion
      for (int i = 0; i < lines.length; i += 2) {
        String slideText = lines[i];
        if (i + 1 < lines.length) {
          slideText += '\n${lines[i + 1]}';
        }
        tempSlides.add(OriginalSongSlide(
            id: _uuid.v4(),
            slideIndex: slideIndex++,
            rawContent: slideText
        ));
      }
    }

    final structure = _analyzer.analyze(songId: result.id, rawSlides: tempSlides);

    List<ContentSection> generatedSections = [];
    for (var section in structure.sections) {
      String sectionName = _formatSectionName(section.type, section.sectionNumber);

      for (int i = section.startSlideIndex; i <= section.endSlideIndex; i++) {

        // Strip out inline structure labels (e.g., "[Chorus]") so they don't project to the audience
        String cleanContent = tempSlides[i].rawContent;
        cleanContent = cleanContent.replaceAll(RegExp(r'\[?(Verse|Chorus|Bridge) \d*\]?', caseSensitive: false), '').trim();

        if (cleanContent.isNotEmpty) {
          generatedSections.add(ContentSection(
            id: tempSlides[i].id,
            type: 'verse',
            name: sectionName,
            contentRaw: cleanContent,
            sortOrder: tempSlides[i].slideIndex,
            repeatCount: 1,
          ));
        }
      }
    }

    return WorshipContent.transient(
      id: result.id,
      title: result.title,
      language: result.language ?? 'Unknown',
      masterSections: generatedSections,
    );
  }

  @override
  List<PresentationSlide> present(WorshipContent transientContent) {
    return []; // Output handling is natively managed by the slide generator provider
  }

  String _formatSectionName(SongSectionType type, int? number) {
    switch (type) {
      case SongSectionType.verse: return 'Verse ${number ?? 1}';
      case SongSectionType.chorus: return 'Chorus ${number ?? 1}';
      case SongSectionType.bridge: return 'Bridge';
      case SongSectionType.preChorus: return 'Pre-Chorus';
      case SongSectionType.tag: return 'Tag';
      case SongSectionType.outro: return 'Outro';
      default: return 'Verse 1';
    }
  }
}