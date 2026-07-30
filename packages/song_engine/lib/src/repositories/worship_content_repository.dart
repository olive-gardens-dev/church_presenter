import 'dart:convert';
import 'package:sqflite_common/sqlite_api.dart';
import '../database/database_provider.dart';
import '../models/worship_content.dart';
import '../models/content_metadata.dart';
import '../models/content_section.dart';
import '../models/content_arrangement.dart';
import '../services/synonym_service.dart';

abstract class WorshipContentRepository {
  Future<WorshipContent?> getContentById(String id);
  Future<void> saveContent(WorshipContent content);
  Future<void> saveAllContent(List<WorshipContent> contents);
  Future<List<WorshipContent>> searchContent(String rawQuery, {int limit = 10000});
  // 🚨 NEW: Shallow Fetch signature
  Future<List<WorshipContent>> getShallowContentList({String? categoryId});
}

class SqliteWorshipContentRepository implements WorshipContentRepository {
  final DatabaseProvider _dbProvider;
  final SynonymService _synonymService;

  SqliteWorshipContentRepository(this._dbProvider, this._synonymService);

  @override
  Future<WorshipContent?> getContentById(String id) async {
    final results = await _getContentsByIds([id]);
    return results.isNotEmpty ? results.first : null;
  }

  // 🚨 NEW: Shallow Fetch Implementation
  // Bypasses fetching sections, arrangements, and media for lightning-fast UI lists.
  @override
  Future<List<WorshipContent>> getShallowContentList({String? categoryId}) async {
    final db = await _dbProvider.database;

    final whereClause = categoryId != null ? 'category_id = ?' : null;
    final whereArgs = categoryId != null ? [categoryId] : null;

    final maps = await db.query(
      'content',
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: 'title ASC',
    );

    // Also pull metadata for tags/categories to display in the list UI
    final metaMaps = await db.query('content_metadata');
    final metaByContent = { for (var m in metaMaps) m['content_id'] as String: ContentMetadata.fromMap(m) };

    return maps.map((map) {
      final id = map['id'] as String;
      return WorshipContent(
        id: id,
        parentId: map['parent_id'] as String?,
        title: map['title'] as String,
        type: map['type'] as String,
        language: map['language'] as String,
        createdAt: DateTime.parse(map['created_at'] as String),
        modifiedAt: DateTime.parse(map['modified_at'] as String),
        metadata: metaByContent[id] ?? const ContentMetadata(),
        masterSections: const [], // Ignored to save memory
        arrangements: const [],   // Ignored to save memory
      );
    }).toList();
  }

  Future<List<WorshipContent>> _getContentsByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final db = await _dbProvider.database;

    List<WorshipContent> results = [];

    for (var i = 0; i < ids.length; i += 900) {
      final chunk = ids.sublist(i, i + 900 > ids.length ? ids.length : i + 900);
      final placeholders = List.filled(chunk.length, '?').join(',');

      final contentMaps = await db.query('content', where: 'id IN ($placeholders)', whereArgs: chunk);
      final metaMaps = await db.query('content_metadata', where: 'content_id IN ($placeholders)', whereArgs: chunk);
      final sectionMaps = await db.query('content_sections', where: 'content_id IN ($placeholders)', whereArgs: chunk, orderBy: 'sort_order ASC');

      final arrMaps = await db.query('content_arrangements', where: 'content_id IN ($placeholders)', whereArgs: chunk);
      final arrIds = arrMaps.map((e) => e['id'] as String).toList();

      List<Map<String, dynamic>> arrSecMaps = [];
      if (arrIds.isNotEmpty) {
        final arrPlaceholders = List.filled(arrIds.length, '?').join(',');
        arrSecMaps = await db.query('arrangement_sections', where: 'arrangement_id IN ($arrPlaceholders)', whereArgs: arrIds, orderBy: 'sort_order ASC');
      }

      final metaByContent = { for (var m in metaMaps) m['content_id'] as String: ContentMetadata.fromMap(m) };

      // ----------------------------------------------------------------------
      // 🚨 SAFE AUTO-HEALER: Destroy Ghost Slides, BUT NEVER MERGE TEXT
      // ----------------------------------------------------------------------
      final masterSectionsByContent = <String, List<ContentSection>>{};

      final rawSectionsByContent = <String, List<Map<String, dynamic>>>{};
      for (var s in sectionMaps) {
        rawSectionsByContent.putIfAbsent(s['content_id'] as String, () => []).add(s);
      }

      rawSectionsByContent.forEach((contentId, rawSecs) {
        rawSecs.sort((a, b) => (a['sort_order'] as int).compareTo(b['sort_order'] as int));

        final List<ContentSection> healedSections = [];
        int actualSortOrder = 0;

        for (var sMap in rawSecs) {
          final sec = ContentSection.fromMap(sMap);

          // A. Identify Ghost Slides (Empty or just <br> / spaces)
          final stripped = sec.contentRaw.replaceAll(RegExp(r'<br>|\n|\r|<[^>]*>', caseSensitive: false), '').trim();

          // B. If it contains actual text, keep it strictly isolated. NO MERGING.
          if (stripped.isNotEmpty) {
            healedSections.add(ContentSection(
              id: sec.id,
              type: sec.type,
              name: sec.name,
              contentRaw: sec.contentRaw,
              sortOrder: actualSortOrder++,
              repeatCount: sec.repeatCount,
            ));
          }
        }

        masterSectionsByContent[contentId] = healedSections;
      });

      // ----------------------------------------------------------------------
      // 3. Heal the Arrangements (Clean sequence flow)
      // ----------------------------------------------------------------------
      final arrangementsByContent = <String, List<ContentArrangement>>{};
      for (var aMap in arrMaps) {
        final cId = aMap['content_id'] as String;
        final aId = aMap['id'] as String;

        final relevantArrSecs = arrSecMaps.where((as) => as['arrangement_id'] == aId).toList();
        relevantArrSecs.sort((a, b) => (a['sort_order'] as int).compareTo(b['sort_order'] as int));

        List<ContentSection> orderedSecs = [];
        final healedSections = masterSectionsByContent[cId] ?? [];

        for (var asMap in relevantArrSecs) {
          String sId = asMap['section_id'] as String;

          final healedSec = healedSections.where((s) => s.id == sId).firstOrNull;
          if (healedSec != null) {
            orderedSecs.add(healedSec);
          }
        }

        arrangementsByContent.putIfAbsent(cId, () => []).add(ContentArrangement.fromMap(aMap, orderedSecs));
      }

      results.addAll(contentMaps.map((cMap) {
        final id = cMap['id'] as String;
        return WorshipContent.fromMap(
          cMap,
          metadata: metaByContent[id] ?? const ContentMetadata(),
          masterSections: masterSectionsByContent[id] ?? [],
          arrangements: arrangementsByContent[id] ?? [],
        );
      }));
    }

    final contentMap = {for (var c in results) c.id: c};
    return ids.map((id) => contentMap[id]).whereType<WorshipContent>().toList();
  }

  @override
  Future<void> saveContent(WorshipContent content) async {
    await saveAllContent([content]);
  }

  @override
  Future<void> saveAllContent(List<WorshipContent> contents) async {
    final db = await _dbProvider.database;
    final batch = db.batch();

    for (final content in contents) {
      final cMap = content.toMap();
      batch.insert('content', cMap, conflictAlgorithm: ConflictAlgorithm.ignore);
      batch.update('content', cMap, where: 'id = ?', whereArgs: [content.id]);

      final mMap = content.metadata.toMap(content.id);
      batch.insert('content_metadata', mMap, conflictAlgorithm: ConflictAlgorithm.ignore);
      batch.update('content_metadata', mMap, where: 'content_id = ?', whereArgs: [content.id]);

      batch.delete('content_sections', where: 'content_id = ?', whereArgs: [content.id]);
      batch.delete('content_arrangements', where: 'content_id = ?', whereArgs: [content.id]);

      final buffer = StringBuffer();

      for (final section in content.masterSections) {
        batch.insert('content_sections', section.toMap(content.id));
        buffer.writeln(section.contentRaw);
      }

      for (final arr in content.arrangements) {
        batch.insert('content_arrangements', arr.toMap());
        for (int i = 0; i < arr.orderedSections.length; i++) {
          final sec = arr.orderedSections[i];
          batch.insert('arrangement_sections', {
            'id': '${arr.id}_$i',
            'arrangement_id': arr.id,
            'section_id': sec.id,
            'sort_order': i,
          });
        }
      }

      batch.execute('DELETE FROM content_search WHERE content_id = ?', [content.id]);
      batch.execute('''
        INSERT INTO content_search (content_id, title, type, language, lyrics_derived, tags, themes)
        VALUES (?, ?, ?, ?, ?, ?, ?)
      ''', [
        content.id, content.title, content.type, content.language,
        buffer.toString(), jsonEncode(content.metadata.tags), jsonEncode(content.metadata.themes),
      ]);
    }

    await batch.commit(noResult: true);
  }

  @override
  Future<List<WorshipContent>> searchContent(String rawQuery, {int limit = 10000}) async {
    final db = await _dbProvider.database;
    List<String> matchedIds = [];

    if (rawQuery.trim().isEmpty) {
      final maps = await db.query('content', columns: ['id'], orderBy: 'title ASC', limit: limit);
      matchedIds = maps.map((m) => m['id'] as String).toList();
    } else {
      final ftsQuery = _synonymService.buildFtsQuery(rawQuery);
      if (ftsQuery.isEmpty) return [];

      final searchResults = await db.rawQuery('''
        SELECT content_id FROM content_search WHERE content_search MATCH ? ORDER BY rank LIMIT ?
      ''', [ftsQuery, limit]);
      matchedIds = searchResults.map((row) => row['content_id'] as String).toList();
    }
    return await _getContentsByIds(matchedIds);
  }
}