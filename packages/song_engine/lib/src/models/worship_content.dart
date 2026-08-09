import 'content_section.dart';
import 'content_metadata.dart';
import 'content_arrangement.dart';

class WorshipContent {
  final String id;
  final String? parentId;
  final String title;
  final String type;
  final String language;
  final DateTime createdAt;
  final DateTime modifiedAt;
  final ContentMetadata metadata;
  final List<ContentSection> masterSections;
  final List<ContentArrangement> arrangements;

  // RAM-only flag for transient playback
  final bool isTransient;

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
    this.isTransient = false,
  });

  /// Factory for building ephemeral, RAM-only songs for instant Sunday presentation
  factory WorshipContent.transient({
    required String id,
    required String title,
    required String language,
    required List<ContentSection> masterSections,
    ContentMetadata? metadata,
    List<ContentArrangement>? arrangements,
    String type = 'song',
  }) {
    final now = DateTime.now();
    return WorshipContent(
      id: id,
      title: title,
      type: type,
      language: language,
      createdAt: now,
      modifiedAt: now,
      metadata: metadata ?? const ContentMetadata(),
      masterSections: masterSections,
      arrangements: arrangements ?? [],
      isTransient: true,
    );
  }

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
    bool? isTransient,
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
      isTransient: isTransient ?? this.isTransient,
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
      // 🚨 FIX: Removed 'is_transient' from serialization so SQLite doesn't crash
    };
  }

  factory WorshipContent.fromMap(Map<String, dynamic> map, {
    required ContentMetadata metadata,
    required List<ContentSection> masterSections,
    required List<ContentArrangement> arrangements,
  }) {
    return WorshipContent(
      id: map['id'].toString(),
      parentId: map['parent_id']?.toString(),
      title: map['title']?.toString() ?? 'Untitled',
      type: map['type']?.toString() ?? 'song',
      language: map['language']?.toString() ?? 'Unknown',
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now(),
      modifiedAt: DateTime.tryParse(map['modified_at']?.toString() ?? '') ?? DateTime.now(),
      metadata: metadata,
      masterSections: masterSections,
      arrangements: arrangements,
      isTransient: false, // Database items are never transient
    );
  }
}