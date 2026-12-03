import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common/sqflite.dart' show databaseFactory;
import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqlite_engine/sqlite_engine.dart';

import '../database/database_provider.dart';
import '../models/worship_content.dart';
import '../repositories/worship_content_repository.dart';
import '../parsers/legacy_database_sanitizer.dart';

class DatabaseSeederService {
  final WorshipContentRepository _contentRepo;
  final DatabaseProvider _dbProvider;

  DatabaseSeederService(this._contentRepo, this._dbProvider);

  Future<void> seedDatabaseIfEmpty() async {
    final existingContent = await _contentRepo.searchContent('', limit: 1);
    if (existingContent.isNotEmpty) return; // DB is already seeded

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

    final factory = SqliteRuntime.ensureInitialized() ?? databaseFactory;
    final legacyDb = await factory.openDatabase(
      tempPath,
      options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
    );

    try {
      // 1. Fetch categories to map them properly
      final catMaps = await legacyDb.query('categories');
      final Map<int, String> categoryMap = {for (var c in catMaps) c['id'] as int: c['name'] as String};

      // 2. Fetch the raw songs DIRECTLY from the songs table, ignoring the corrupted song_slides table
      final songMaps = await legacyDb.query('songs');
      final List<WorshipContent> contentsToInsert = [];

      // 3. Process every song using the strict 2-line Sanitizer
      for (var sm in songMaps) {
        final categoryId = sm['category_id'] as int?;
        final categoryName = categoryId != null ? (categoryMap[categoryId] ?? 'General') : 'General';

        // 🚨 Passes the raw map to the Sanitizer to enforce the 2-line rule and sequence logic
        final newContent = LegacyDatabaseSanitizer.parseAndSanitize(sm, categoryName);
        contentsToInsert.add(newContent);
      }

      // 4. Save to the new format
      await _contentRepo.saveAllContent(contentsToInsert);
    } finally {
      // Cleanup
      await legacyDb.close();
      if (await file.exists()) await file.delete();
    }
  }
}