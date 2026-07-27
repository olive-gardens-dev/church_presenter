import 'package:meta/meta.dart';

@immutable
class LanguageVariant {
  final String contentId;
  final String parentId;
  final String language;
  final String title;

  const LanguageVariant({
    required this.contentId,
    required this.parentId,
    required this.language,
    required this.title,
  });

  factory LanguageVariant.fromMap(Map<String, dynamic> map) {
    return LanguageVariant(
      contentId: map['id'] as String,
      parentId: map['parent_id'] as String,
      language: map['language'] as String,
      title: map['title'] as String,
    );
  }
}