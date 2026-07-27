import 'package:sqflite_common/sqlite_api.dart';
import '../database/database_provider.dart';
import '../models/content_collection.dart';
import '../models/collection_item.dart';
import 'worship_content_repository.dart';

abstract class CollectionRepository {
  Future<void> saveCollection(ContentCollection collection);
  Future<void> deleteCollection(String id);
  Future<List<ContentCollection>> getCollectionsByType(CollectionType type);

  Future<void> addContentToCollection(CollectionItem item);
  Future<void> removeContentFromCollection(String itemId);
  Future<List<CollectionItem>> getCollectionItems(String collectionId);
}

class SqliteCollectionRepository implements CollectionRepository {
  final DatabaseProvider _dbProvider;
  final WorshipContentRepository _contentRepository;

  SqliteCollectionRepository(this._dbProvider, this._contentRepository);

  @override
  Future<void> saveCollection(ContentCollection collection) async {
    final db = await _dbProvider.database;
    await db.insert(
      'collections',
      collection.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteCollection(String id) async {
    final db = await _dbProvider.database;
    // Foreign keys with CASCADE delete will automatically wipe the collection_items inside it
    await db.delete('collections', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<List<ContentCollection>> getCollectionsByType(CollectionType type) async {
    final db = await _dbProvider.database;
    final maps = await db.query(
      'collections',
      where: 'collection_type = ?',
      whereArgs: [type.name],
      orderBy: 'created_at DESC',
    );
    return maps.map((m) => ContentCollection.fromMap(m)).toList();
  }

  @override
  Future<void> addContentToCollection(CollectionItem item) async {
    final db = await _dbProvider.database;
    await db.insert(
      'collection_items',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> removeContentFromCollection(String itemId) async {
    final db = await _dbProvider.database;
    await db.delete('collection_items', where: 'id = ?', whereArgs: [itemId]);
  }

  @override
  Future<List<CollectionItem>> getCollectionItems(String collectionId) async {
    final db = await _dbProvider.database;
    final maps = await db.query(
      'collection_items',
      where: 'collection_id = ?',
      whereArgs: [collectionId],
      orderBy: 'sort_order ASC',
    );

    List<CollectionItem> items = [];
    for (final map in maps) {
      // Hydrate the content object so the UI has immediate access to the lyrics/titles
      final contentId = map['content_id'] as String;
      final content = await _contentRepository.getContentById(contentId);

      items.add(CollectionItem.fromMap(map, content: content));
    }

    return items;
  }
}