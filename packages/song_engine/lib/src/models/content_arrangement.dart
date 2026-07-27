import 'package:meta/meta.dart';
import 'content_section.dart';

@immutable
class ContentArrangement {
  final String id;
  final String contentId;
  final String name; // e.g., 'Master', 'Youth Service', 'Radio Edit'
  final bool isMaster;

  // This is the flattened, ordered list of sections ready for the Slide Generator.
  // It may contain duplicates (e.g., [Verse 1, Chorus, Verse 2, Chorus])
  final List<ContentSection> orderedSections;

  const ContentArrangement({
    required this.id,
    required this.contentId,
    required this.name,
    this.isMaster = false,
    required this.orderedSections,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'content_id': contentId,
      'name': name,
      'is_master': isMaster ? 1 : 0,
    };
  }

  factory ContentArrangement.fromMap(Map<String, dynamic> map, List<ContentSection> sections) {
    return ContentArrangement(
      id: map['id'] as String,
      contentId: map['content_id'] as String,
      name: map['name'] as String,
      isMaster: (map['is_master'] as int) == 1,
      orderedSections: sections,
    );
  }
}