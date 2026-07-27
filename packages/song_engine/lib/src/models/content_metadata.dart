import 'dart:convert';
import 'package:meta/meta.dart';

@immutable
class ContentMetadata {
  final String copyright;
  final String ccli;
  final String defaultKey;
  final int defaultBpm;
  final String preferredFont;
  final String notes;
  final List<String> tags;
  final List<String> themes;

  const ContentMetadata({
    this.copyright = '',
    this.ccli = '',
    this.defaultKey = '',
    this.defaultBpm = 0,
    this.preferredFont = '',
    this.notes = '',
    this.tags = const [],
    this.themes = const [],
  });

  ContentMetadata copyWith({
    String? copyright,
    String? ccli,
    String? defaultKey,
    int? defaultBpm,
    String? preferredFont,
    String? notes,
    List<String>? tags,
    List<String>? themes,
  }) {
    return ContentMetadata(
      copyright: copyright ?? this.copyright,
      ccli: ccli ?? this.ccli,
      defaultKey: defaultKey ?? this.defaultKey,
      defaultBpm: defaultBpm ?? this.defaultBpm,
      preferredFont: preferredFont ?? this.preferredFont,
      notes: notes ?? this.notes,
      tags: tags ?? this.tags,
      themes: themes ?? this.themes,
    );
  }

  Map<String, dynamic> toMap(String contentId) {
    return {
      'content_id': contentId,
      'copyright': copyright,
      'ccli': ccli,
      'default_key': defaultKey,
      'default_bpm': defaultBpm,
      'preferred_font': preferredFont,
      'notes': notes,
      'tags_raw': jsonEncode(tags),
      'themes_raw': jsonEncode(themes),
    };
  }

  factory ContentMetadata.fromMap(Map<String, dynamic> map) {
    List<String> parseJsonList(String? raw) {
      if (raw == null || raw.isEmpty) return [];
      try {
        return List<String>.from(jsonDecode(raw));
      } catch (_) {
        return [];
      }
    }

    return ContentMetadata(
      copyright: map['copyright'] as String? ?? '',
      ccli: map['ccli'] as String? ?? '',
      defaultKey: map['default_key'] as String? ?? '',
      defaultBpm: map['default_bpm'] as int? ?? 0,
      preferredFont: map['preferred_font'] as String? ?? '',
      notes: map['notes'] as String? ?? '',
      tags: parseJsonList(map['tags_raw'] as String?),
      themes: parseJsonList(map['themes_raw'] as String?),
    );
  }
}