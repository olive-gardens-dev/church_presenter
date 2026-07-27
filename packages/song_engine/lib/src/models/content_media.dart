import 'package:meta/meta.dart';

enum MediaType { video, audio, image, pdf, other }

@immutable
class ContentMedia {
  final String id;
  final String contentId;
  final MediaType mediaType;
  final String filePath; // Local absolute or relative path
  final bool isBackground;
  final DateTime createdAt;

  const ContentMedia({
    required this.id,
    required this.contentId,
    required this.mediaType,
    required this.filePath,
    this.isBackground = false,
    required this.createdAt,
  });

  ContentMedia copyWith({
    String? id,
    String? contentId,
    MediaType? mediaType,
    String? filePath,
    bool? isBackground,
    DateTime? createdAt,
  }) {
    return ContentMedia(
      id: id ?? this.id,
      contentId: contentId ?? this.contentId,
      mediaType: mediaType ?? this.mediaType,
      filePath: filePath ?? this.filePath,
      isBackground: isBackground ?? this.isBackground,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'content_id': contentId,
      'media_type': mediaType.name,
      'file_path': filePath,
      'is_background': isBackground ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ContentMedia.fromMap(Map<String, dynamic> map) {
    return ContentMedia(
      id: map['id'] as String,
      contentId: map['content_id'] as String,
      mediaType: MediaType.values.firstWhere(
            (e) => e.name == map['media_type'],
        orElse: () => MediaType.other,
      ),
      filePath: map['file_path'] as String,
      isBackground: (map['is_background'] as int) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}