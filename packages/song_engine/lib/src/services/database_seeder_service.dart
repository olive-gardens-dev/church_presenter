import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import '../database/database_provider.dart';
import '../models/content_metadata.dart';
import '../models/content_section.dart';
import '../models/content_arrangement.dart';
import '../models/worship_content.dart';
import '../repositories/worship_content_repository.dart';

import '../analysis/domain/models.dart';
import '../analysis/domain/enums.dart';
import '../analysis/song_structure_analyzer.dart';

class DatabaseSeederService {
  final WorshipContentRepository _contentRepo;
  final DatabaseProvider _dbProvider;
  final SongStructureAnalyzer _analyzer = SongStructureAnalyzer();

  DatabaseSeederService(this._contentRepo, this._dbProvider);

  Future<void> seedDatabaseIfEmpty() async {
    final existingContent = await _contentRepo.searchContent('', limit: 1);
    if (existingContent.isNotEmpty) return;

    final tempDir = await getTemporaryDirectory();
    final tempPath = join(tempDir.path, 'legacy_seed.db');
    final file = File(tempPath);

    if (!await file.parent.exists()) await file.parent.create(recursive: true);

    try {
      final byteData = await rootBundle.load('packages/songs_engine/assets/databases/songs.db');
      await file.writeAsBytes(byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes), flush: true);
    } catch (e) {
      throw Exception('Failed to load asset. Error: $e');
    }

    DatabaseFactory factory = databaseFactory;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      factory = databaseFactoryFfi;
    }
    final legacyDb = await factory.openDatabase(tempPath);

    final catMaps = await legacyDb.query('categories');
    final Map<int, String> categoryMap = {for (var c in catMaps) c['id'] as int: c['name'] as String};

    final allSlideMaps = await legacyDb.query('song_slides', orderBy: 'song_id ASC, slide_index ASC');
    final Map<int, List<Map<String, dynamic>>> slidesBySongId = {};
    for (var sl in allSlideMaps) {
      slidesBySongId.putIfAbsent(sl['song_id'] as int, () => []).add(sl);
    }

    final songMaps = await legacyDb.query('songs');
    final uuid = const Uuid();
    final List<WorshipContent> contentsToInsert = [];

    for (var sm in songMaps) {
      final legacyId = sm['id'] as int;
      final newContentId = uuid.v4();

      final slideMaps = slidesBySongId[legacyId] ?? [];

      // 1. Reconstruct Original Slides for the Analyzer
      final originalSlides = slideMaps.map((sl) => OriginalSongSlide(
        id: uuid.v4(),
        slideIndex: (sl['slide_index'] as int?) ?? 0,
        rawContent: (sl['content_raw'] as String?) ?? '',
      )).toList();

      // 2. Execute Structural Analysis Pipeline
      final structure = _analyzer.analyze(songId: newContentId, rawSlides: originalSlides);

      // 3. Map semantic structures back to ContentSections
      List<ContentSection> generatedSections = [];
      for (var section in structure.sections) {
        String sectionName = _formatSectionName(section.type, section.sectionNumber);

        for (int i = section.startSlideIndex; i <= section.endSlideIndex; i++) {
          final original = originalSlides[i];

          // Strip exact labels if detected to keep display clean
          String displayContent = original.rawContent;
          final normalizedFirstLine = displayContent.replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').split('\n').first.toLowerCase();
          if (normalizedFirstLine.contains(RegExp(r'^\[?(verse|v|chorus|c|bridge|b|pre-chorus|pc|tag|outro)\]?\s*(\d+)?[:\]]?'))) {
            final split = displayContent.split(RegExp(r'<br>', caseSensitive: false));
            if (split.length > 1) {
              displayContent = split.sublist(1).join('<br>').trim();
            } else {
              final colonIdx = displayContent.indexOf(':');
              if(colonIdx != -1) displayContent = displayContent.substring(colonIdx + 1).trim();
            }
          }

          generatedSections.add(ContentSection(
            id: original.id,
            type: 'Slide',
            name: sectionName,
            contentRaw: displayContent,
            sortOrder: original.slideIndex,
          ));
        }
      }

      final metadata = ContentMetadata(
        defaultKey: sm['key_raw'] as String? ?? '',
        copyright: sm['copyright'] as String? ?? '',
        notes: sm['notes'] as String? ?? '',
        preferredFont: sm['font'] as String? ?? '',
        tags: [categoryMap[sm['category_id'] as int] ?? 'General'],
      );

      contentsToInsert.add(WorshipContent(
        id: newContentId,
        title: sm['name'] as String? ?? 'Untitled',
        type: 'Song',
        language: 'Unknown',
        createdAt: DateTime.now(),
        modifiedAt: DateTime.now(),
        metadata: metadata,
        masterSections: generatedSections,
        arrangements: [
          ContentArrangement(
            id: uuid.v4(),
            contentId: newContentId,
            name: 'Master',
            isMaster: true,
            orderedSections: generatedSections,
          )
        ],
      ));
    }

    await _contentRepo.saveAllContent(contentsToInsert);
    await legacyDb.close();
    if (await file.exists()) await file.delete();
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