import '../database/database_provider.dart';
import '../models/content_insights.dart';

class ServiceIntelligenceService {
  final DatabaseProvider _dbProvider;

  ServiceIntelligenceService(this._dbProvider);

  /// Generates the complete intelligence payload for a specific piece of content.
  Future<ContentInsights> getInsightsForContent(String contentId) async {
    final db = await _dbProvider.database;
    final oneYearAgo = DateTime.now().subtract(const Duration(days: 365)).toIso8601String();

    // 1. Calculate Last Used Date & Total Usage in the last 365 days
    final usageStats = await db.rawQuery('''
      SELECT 
        MAX(presented_at) as last_used,
        COUNT(id) as total_usage
      FROM history
      WHERE content_id = ? AND presented_at >= ?
    ''', [contentId, oneYearAgo]);

    DateTime? lastUsed;
    int usageCount = 0;

    if (usageStats.isNotEmpty && usageStats.first['total_usage'] != 0) {
      final lastUsedStr = usageStats.first['last_used'] as String?;
      if (lastUsedStr != null) lastUsed = DateTime.parse(lastUsedStr);
      usageCount = usageStats.first['total_usage'] as int;
    }

    // 2. Determine Frequent Contexts (e.g., "Usually sung during Communion")
    final contextStats = await db.rawQuery('''
      SELECT context_type, COUNT(id) as ctx_count
      FROM history
      WHERE content_id = ? AND context_type IS NOT NULL
      GROUP BY context_type
      ORDER BY ctx_count DESC
      LIMIT 3
    ''', [contentId]);

    final frequentContexts = contextStats
        .map((row) => row['context_type'] as String)
        .toList();

    // 3. Determine "Often Paired With"
    // Magic SQL: Find dates this song was sung, then find *other* songs sung on those exact same dates.
    final pairedStats = await db.rawQuery('''
      SELECT h2.content_id, COUNT(*) as pair_count
      FROM history h1
      JOIN history h2 ON date(h1.presented_at) = date(h2.presented_at)
      WHERE h1.content_id = ? AND h2.content_id != ?
      GROUP BY h2.content_id
      ORDER BY pair_count DESC
      LIMIT 5
    ''', [contentId, contentId]);

    final commonlyPairedIds = pairedStats
        .map((row) => row['content_id'] as String)
        .toList();

    return ContentInsights(
      lastUsed: lastUsed,
      usageCountLastYear: usageCount,
      frequentContexts: frequentContexts,
      commonlyPairedContentIds: commonlyPairedIds,
    );
  }
}