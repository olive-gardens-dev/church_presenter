import 'package:sqflite_common/sqlite_api.dart';
import '../database/database_provider.dart';
import '../models/content_media.dart';

abstract class MediaRepository {
  Future<void> attachMedia(ContentMedia media);
  Future<void> removeMedia(String mediaId);
  Future<List<ContentMedia>> getMediaForContent(String contentId);
  Future<ContentMedia?> getBackgroundForContent(String contentId);
}

class SqliteMediaRepository implements MediaRepository {
  final DatabaseProvider _dbProvider;

  SqliteMediaRepository(this._dbProvider);

  @override
  Future<void> attachMedia(ContentMedia media) async {
    final db = await _dbProvider.database;
    await db.insert(
      'content_media',
      media.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> removeMedia(String mediaId) async {
    final db = await _dbProvider.database;
    await db.delete('content_media', where: 'id = ?', whereArgs: [mediaId]);
  }

  @override
  Future<List<ContentMedia>> getMediaForContent(String contentId) async {
    final db = await _dbProvider.database;
    final maps = await db.query(
      'content_media',
      where: 'content_id = ?',
      whereArgs: [contentId],
      orderBy: 'created_at ASC',
    );
    return maps.map((m) => ContentMedia.fromMap(m)).toList();
  }

  @override
  Future<ContentMedia?> getBackgroundForContent(String contentId) async {
    final db = await _dbProvider.database;
    final maps = await db.query(
      'content_media',
      where: 'content_id = ? AND is_background = 1',
      whereArgs: [contentId],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return ContentMedia.fromMap(maps.first);
  }
}