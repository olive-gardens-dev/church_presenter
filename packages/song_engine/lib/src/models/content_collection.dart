import 'package:meta/meta.dart';

enum CollectionType { permanent, playlist, favorites }

@immutable
class ContentCollection {
  final String id;
  final String name;
  final CollectionType type;
  final DateTime createdAt;

  const ContentCollection({
    required this.id,
    required this.name,
    required this.type,
    required this.createdAt,
  });

  ContentCollection copyWith({
    String? id,
    String? name,
    CollectionType? type,
    DateTime? createdAt,
  }) {
    return ContentCollection(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'collection_type': type.name, // e.g., 'permanent', 'playlist'
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ContentCollection.fromMap(Map<String, dynamic> map) {
    return ContentCollection(
      id: map['id'] as String,
      name: map['name'] as String,
      type: CollectionType.values.firstWhere(
            (e) => e.name == map['collection_type'],
        orElse: () => CollectionType.permanent,
      ),
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}