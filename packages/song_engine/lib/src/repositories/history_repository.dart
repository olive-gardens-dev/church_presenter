import 'package:sqflite_common/sqlite_api.dart';
import '../database/database_provider.dart';
import '../models/history_record.dart';

abstract class HistoryRepository {
  /// Logs a new presentation event into the history table.
  Future<void> logPresentation(String contentId, {String? contextType});

  /// Retrieves the raw history logs for a specific piece of content.
  Future<List<HistoryRecord>> getHistoryForContent(String contentId, {int limit = 50});
}

class SqliteHistoryRepository implements HistoryRepository {
  final DatabaseProvider _dbProvider;

  SqliteHistoryRepository(this._dbProvider);

  @override
  Future<void> logPresentation(String contentId, {String? contextType}) async {
    final db = await _dbProvider.database;
    final now = DateTime.now();

    // Generate a simple unique ID based on timestamp and contentId
    final uniqueId = '${now.millisecondsSinceEpoch}_$contentId';

    final record = HistoryRecord(
      id: uniqueId,
      contentId: contentId,
      presentedAt: now,
      contextType: contextType,
    );

    await db.insert(
      'history',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<HistoryRecord>> getHistoryForContent(String contentId, {int limit = 50}) async {
    final db = await _dbProvider.database;
    final maps = await db.query(
      'history',
      where: 'content_id = ?',
      whereArgs: [contentId],
      orderBy: 'presented_at DESC',
      limit: limit,
    );

    return maps.map((m) => HistoryRecord.fromMap(m)).toList();
  }
}