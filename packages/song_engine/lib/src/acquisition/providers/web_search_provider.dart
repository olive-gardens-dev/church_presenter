import 'package:html/parser.dart' as html_parser;
import 'package:html/dom.dart' as dom;
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import '../content_provider.dart';
import '../../analysis/song_structure_analyzer.dart';
import '../../analysis/domain/models.dart';
import '../../analysis/domain/enums.dart';
import '../../models/content_section.dart';
import '../../models/worship_content.dart';
import '../../models/presentation_slide.dart';

class WebSearchProvider implements ContentProvider {
  @override
  String get providerId => 'provider_web_search';

  @override
  String get displayName => 'Online Search';

  @override
  ProviderSourceType get sourceType => ProviderSourceType.webSearch;

  final SongStructureAnalyzer _analyzer = SongStructureAnalyzer();
  final Uuid _uuid = const Uuid();

  @override
  Future<List<AcquisitionResult>> search(AcquisitionQuery query) async {
    final searchUrl = 'https://html.duckduckgo.com/html/?q=${Uri.encodeComponent(query.rawQuery + " lyrics")}';

    try {
      final response = await http.get(Uri.parse(searchUrl), headers: {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36'
      });

      final document = html_parser.parse(response.body);
      final results = document.querySelectorAll('a.result__url');

      if (results.isEmpty) return [];

      String targetUrl = results.first.attributes['href'] ?? '';

      if (targetUrl.startsWith('//')) {
        targetUrl = 'https:$targetUrl';
      } else if (targetUrl.startsWith('/')) {
        targetUrl = 'https://html.duckduckgo.com$targetUrl';
      }

      final parsedUri = Uri.tryParse(targetUrl);
      if (parsedUri != null && parsedUri.queryParameters.containsKey('uddg')) {
        targetUrl = parsedUri.queryParameters['uddg']!;
      }

      if (targetUrl.isEmpty || targetUrl.contains('youtube.com')) return [];

      final lyricsResponse = await http.get(Uri.parse(targetUrl), headers: {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'
      });

      final rawLyrics = _extractHeuristicLyrics(lyricsResponse.body);
      final inferredLang = _inferLanguage(rawLyrics);

      return [
        AcquisitionResult(
          id: _uuid.v4(),
          title: query.rawQuery,
          sourceName: Uri.parse(targetUrl).host,
          sourceType: sourceType,
          rawLyrics: rawLyrics,
          language: inferredLang,
        )
      ];
    } catch (e) {
      throw Exception('Web Scraper Pipeline Failure: $e');
    }
  }

  String _extractHeuristicLyrics(String htmlStr) {
    final document = html_parser.parse(htmlStr);

    final selectorsToRemove = [
      'script', 'style', 'nav', 'header', 'footer', 'aside', 'iframe',
      '.ad', '.advertisement', '.menu', '.sidebar', '.widget', '.comments',
      '.post-meta', '.entry-meta', '.sharedaddy', '.tags', '.categories',
      '#secondary', '#sidebar', '#masthead', '#colophon'
    ];

    for (var selector in selectorsToRemove) {
      document.querySelectorAll(selector).forEach((e) => e.remove());
    }

    final candidates = document.querySelectorAll('.lyrics, .song-text, .entry-content, [id*="lyric"], [class*="lyric"]');
    dom.Element? bestContainer;

    if (candidates.isNotEmpty) {
      bestContainer = candidates.first;
    } else {
      var allDivs = document.querySelectorAll('div');
      if (allDivs.isNotEmpty) {
        bestContainer = allDivs.first;
        int maxBrs = 0;
        for (var div in allDivs) {
          int brCount = div.querySelectorAll('br').length;
          if (brCount > maxBrs) {
            maxBrs = brCount;
            bestContainer = div;
          }
        }
      } else {
        bestContainer = document.body;
      }
    }

    if (bestContainer == null) return '';

    String html = bestContainer.innerHtml;
    html = html.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    html = html.replaceAll(RegExp(r'<p[^>]*>', caseSensitive: false), '\n\n');
    html = html.replaceAll(RegExp(r'<[^>]*>'), '');

    html = html.replaceAll('&nbsp;', ' ')
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n');

    return html.trim();
  }

  String _inferLanguage(String text) {
    if (RegExp(r'[\u0C00-\u0C7F]').hasMatch(text)) return 'Telugu';
    if (RegExp(r'[\u0900-\u097F]').hasMatch(text)) return 'Hindi';
    if (RegExp(r'[\u0D00-\u0D7F]').hasMatch(text)) return 'Malayalam';
    if (RegExp(r'[\u0B80-\u0BFF]').hasMatch(text)) return 'Tamil';
    if (RegExp(r'[\u0C80-\u0CFF]').hasMatch(text)) return 'Kannada';
    return 'English';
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
    return [];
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