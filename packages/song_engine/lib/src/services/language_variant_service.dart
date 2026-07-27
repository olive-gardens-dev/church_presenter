import 'package:sqflite_common/sqlite_api.dart';
import '../database/database_provider.dart';
import '../models/language_variant.dart';

class LanguageVariantService {
  final DatabaseProvider _dbProvider;

  LanguageVariantService(this._dbProvider);

  /// Retrieves all language variants linked to the provided content ID.
  /// This includes the parent item, siblings, and child variants.
  Future<List<LanguageVariant>> getVariantsForContent(String contentId) async {
    final db = await _dbProvider.database;

    // This query finds the entire "family tree" of a song.
    // Logic: Find the requested song, its parent (if it has one), and all siblings sharing that parent.
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT id, IFNULL(parent_id, id) as parent_id, language, title
      FROM content
      WHERE id = ? 
         OR parent_id = ? 
         OR id = (SELECT parent_id FROM content WHERE id = ?)
         OR parent_id = (SELECT parent_id FROM content WHERE id = ? AND parent_id IS NOT NULL)
    ''', [contentId, contentId, contentId, contentId]);

    // Deduplicate the list just in case of query overlap, and map to LanguageVariant models
    final Set<String> seenIds = {};
    final List<LanguageVariant> variants = [];

    for (final map in maps) {
      final id = map['id'] as String;
      if (!seenIds.contains(id)) {
        seenIds.add(id);
        variants.add(LanguageVariant.fromMap(map));
      }
    }

    return variants;
  }
}