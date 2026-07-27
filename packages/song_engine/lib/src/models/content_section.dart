import 'package:meta/meta.dart';

@immutable
class ContentSection {
  final String id;
  final String type; // e.g., 'Verse', 'Chorus', 'Bridge'
  final String name; // e.g., 'Verse 1'
  final String contentRaw;
  final int sortOrder;
  final int repeatCount;

  const ContentSection({
    required this.id,
    required this.type,
    required this.name,
    required this.contentRaw,
    required this.sortOrder,
    this.repeatCount = 1,
  });

  ContentSection copyWith({
    String? id,
    String? type,
    String? name,
    String? contentRaw,
    int? sortOrder,
    int? repeatCount,
  }) {
    return ContentSection(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      contentRaw: contentRaw ?? this.contentRaw,
      sortOrder: sortOrder ?? this.sortOrder,
      repeatCount: repeatCount ?? this.repeatCount,
    );
  }

  Map<String, dynamic> toMap(String contentId) {
    return {
      'id': id,
      'content_id': contentId,
      'section_type': type,
      'name': name,
      'content_raw': contentRaw,
      'sort_order': sortOrder,
      'repeat_count': repeatCount,
    };
  }

  factory ContentSection.fromMap(Map<String, dynamic> map) {
    return ContentSection(
      id: map['id'] as String,
      type: map['section_type'] as String,
      name: map['name'] as String,
      contentRaw: map['content_raw'] as String,
      sortOrder: map['sort_order'] as int,
      repeatCount: map['repeat_count'] as int? ?? 1,
    );
  }
}