import 'dart:io';
import 'package:uuid/uuid.dart';
import 'package:xml/xml.dart';
import '../models/worship_content.dart';
import '../models/content_metadata.dart';
import '../models/content_section.dart';
import '../models/content_arrangement.dart';
import '../repositories/worship_content_repository.dart';
import 'deduplication_service.dart';

class ImportResult {
  final List<WorshipContent> readyToImport;
  final Map<WorshipContent, List<DuplicateMatch>> flaggedDuplicates;
  final int totalProcessed;

  ImportResult({
    required this.readyToImport,
    required this.flaggedDuplicates,
    required this.totalProcessed,
  });
}

class ImportManagerService {
  final WorshipContentRepository _contentRepo;
  final DeduplicationService _dedupeService;
  final Uuid _uuid = const Uuid();

  ImportManagerService(this._contentRepo, this._dedupeService);

  Future<ImportResult> analyzeVerseViewXml(File xmlFile) async {
    final document = XmlDocument.parse(await xmlFile.readAsString());
    final songNodes = document.findAllElements('song').toList();

    final existingData = await _contentRepo.searchContent('');
    final Map<String, String> existingDictionary = {
      for (var content in existingData) content.id: content.title
    };

    List<WorshipContent> safeImports = [];
    Map<WorshipContent, List<DuplicateMatch>> flagged = {};

    for (var node in songNodes) {
      final parsedContent = _parseVerseViewNode(node);
      if (parsedContent == null) continue;

      final matches = _dedupeService.findPotentialDuplicates(
        newTitle: parsedContent.title,
        existingContentDictionary: existingDictionary,
        threshold: 0.85,
      );

      if (matches.isNotEmpty) {
        flagged[parsedContent] = matches;
      } else {
        safeImports.add(parsedContent);
      }
    }

    return ImportResult(readyToImport: safeImports, flaggedDuplicates: flagged, totalProcessed: songNodes.length);
  }

  Future<void> commitImport(List<WorshipContent> approvedContent) async {
    await _contentRepo.saveAllContent(approvedContent);
  }

  WorshipContent? _parseVerseViewNode(XmlElement node) {
    final title = _extract(node, 'name');
    if (title == null || title.isEmpty) return null;

    final contentId = _uuid.v4();
    final arrangementId = _uuid.v4();
    final now = DateTime.now();

    final metadata = ContentMetadata(
      defaultKey: _extract(node, 'key') ?? '',
      notes: _extract(node, 'notes') ?? '',
      tags: _extract(node, 'category') != null ? [_extract(node, 'category')!] : [],
    );

    final rawSlides = _extract(node, 'slide') ?? '';
    final slideSegments = rawSlides.split('<slide>');

    List<ContentSection> sections = [];
    for (int i = 0; i < slideSegments.length; i++) {
      if (slideSegments[i].trim().isEmpty) continue;
      sections.add(ContentSection(
        id: _uuid.v4(),
        type: 'Slide',
        name: 'Slide ${i + 1}',
        contentRaw: slideSegments[i],
        sortOrder: i,
      ));
    }

    return WorshipContent(
      id: contentId,
      title: title,
      type: 'Song',
      language: 'Unknown',
      createdAt: now,
      modifiedAt: now,
      metadata: metadata,
      masterSections: sections, // FIX: Set master sections
      arrangements: [           // FIX: Set master arrangement
        ContentArrangement(
          id: arrangementId,
          contentId: contentId,
          name: 'Master',
          isMaster: true,
          orderedSections: sections,
        )
      ],
    );
  }

  String? _extract(XmlElement node, String tag) {
    final elements = node.findElements(tag);
    return elements.isNotEmpty ? elements.first.innerText : null;
  }
}