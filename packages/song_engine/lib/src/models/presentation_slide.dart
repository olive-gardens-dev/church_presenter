import 'package:meta/meta.dart';
import 'content_section.dart';

@immutable
class PresentationSlide {
  final String id; // A unique hash or UUID for this specific generated slide
  final String sectionId; // References the parent ContentSection
  final String sectionName; // e.g., "Verse 1" (Useful for UI labels)
  final int slideIndex; // e.g., 0, 1, 2
  final String content; // The formatted, split text ready for display

  const PresentationSlide({
    required this.id,
    required this.sectionId,
    required this.sectionName,
    required this.slideIndex,
    required this.content,
  });

  PresentationSlide copyWith({
    String? id,
    String? sectionId,
    String? sectionName,
    int? slideIndex,
    String? content,
  }) {
    return PresentationSlide(
      id: id ?? this.id,
      sectionId: sectionId ?? this.sectionId,
      sectionName: sectionName ?? this.sectionName,
      slideIndex: slideIndex ?? this.slideIndex,
      content: content ?? this.content,
    );
  }
}