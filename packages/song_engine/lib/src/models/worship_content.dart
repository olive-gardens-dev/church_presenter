import 'package:meta/meta.dart';
import 'content_metadata.dart';
import 'content_section.dart';
import 'content_arrangement.dart';

@immutable
class WorshipContent {
  final String id;
  final String? parentId;
  final String title;
  final String type; // 'Song', 'Liturgy', 'ResponsiveReading', 'Creed'
  final String language;
  final DateTime createdAt;
  final DateTime modifiedAt;
  final ContentMetadata metadata;

  // The distinct, raw semantic blocks (V1, V2, C, B)
  final List<ContentSection> masterSections;

  // The named playlists of sections (e.g., "Master", "Youth Service")
  final List<ContentArrangement> arrangements;

  const WorshipContent({
    required this.id,
    this.parentId,
    required this.title,
    required this.type,
    required this.language,
    required this.createdAt,
    required this.modifiedAt,
    required this.metadata,
    required this.masterSections,
    required this.arrangements,
  });

  WorshipContent copyWith({
    String? id,
    String? parentId,
    String? title,
    String? type,
    String? language,
    DateTime? createdAt,
    DateTime? modifiedAt,
    ContentMetadata? metadata,
    List<ContentSection>? masterSections,
    List<ContentArrangement>? arrangements,
  }) {
    return WorshipContent(
      id: id ?? this.id,
      parentId: parentId ?? this.parentId,
      title: title ?? this.title,
      type: type ?? this.type,
      language: language ?? this.language,
      createdAt: createdAt ?? this.createdAt,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      metadata: metadata ?? this.metadata,
      masterSections: masterSections ?? this.masterSections,
      arrangements: arrangements ?? this.arrangements,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'parent_id': parentId,
      'title': title,
      'type': type,
      'language': language,
      'created_at': createdAt.toIso8601String(),
      'modified_at': modifiedAt.toIso8601String(),
    };
  }

  /// Maps the core content record.
  /// Note: [metadata], [masterSections], and [arrangements] must be injected from their respective table queries.
  factory WorshipContent.fromMap(
      Map<String, dynamic> map, {
        required ContentMetadata metadata,
        required List<ContentSection> masterSections,
        required List<ContentArrangement> arrangements,
      }) {
    return WorshipContent(
      id: map['id'] as String,
      parentId: map['parent_id'] as String?,
      title: map['title'] as String,
      type: map['type'] as String,
      language: map['language'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      modifiedAt: DateTime.parse(map['modified_at'] as String),
      metadata: metadata,
      masterSections: masterSections,
      arrangements: arrangements,
    );
  }
}