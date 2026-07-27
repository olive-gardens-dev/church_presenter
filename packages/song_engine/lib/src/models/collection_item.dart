import 'package:meta/meta.dart';
import 'worship_content.dart';

@immutable
class CollectionItem {
  final String id;
  final String collectionId;
  final String contentId;
  final int sortOrder;

  // This is optionally hydrated when querying the database,
  // allowing the UI to display the actual song data instantly.
  final WorshipContent? hydratedContent;

  const CollectionItem({
    required this.id,
    required this.collectionId,
    required this.contentId,
    required this.sortOrder,
    this.hydratedContent,
  });

  CollectionItem copyWith({
    String? id,
    String? collectionId,
    String? contentId,
    int? sortOrder,
    WorshipContent? hydratedContent,
  }) {
    return CollectionItem(
      id: id ?? this.id,
      collectionId: collectionId ?? this.collectionId,
      contentId: contentId ?? this.contentId,
      sortOrder: sortOrder ?? this.sortOrder,
      hydratedContent: hydratedContent ?? this.hydratedContent,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'collection_id': collectionId,
      'content_id': contentId,
      'sort_order': sortOrder,
    };
  }

  factory CollectionItem.fromMap(Map<String, dynamic> map, {WorshipContent? content}) {
    return CollectionItem(
      id: map['id'] as String,
      collectionId: map['collection_id'] as String,
      contentId: map['content_id'] as String,
      sortOrder: map['sort_order'] as int,
      hydratedContent: content,
    );
  }
}