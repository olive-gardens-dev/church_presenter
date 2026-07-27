import 'dart:convert';

class RenderPayload {
  final String contentText;
  final String? mediaPath;
  final String fontName;
  final bool isBlack;

  RenderPayload({
    required this.contentText,
    this.mediaPath,
    required this.fontName,
    required this.isBlack,
  });

  Map<String, dynamic> toMap() {
    return {
      'contentText': contentText,
      'mediaPath': mediaPath,
      'fontName': fontName,
      'isBlack': isBlack,
    };
  }

  factory RenderPayload.fromMap(Map<String, dynamic> map) {
    return RenderPayload(
      contentText: map['contentText'] ?? '',
      mediaPath: map['mediaPath'],
      fontName: map['fontName'] ?? 'Roboto',
      isBlack: map['isBlack'] ?? false,
    );
  }

  String toJson() => json.encode(toMap());
  factory RenderPayload.fromJson(String source) => RenderPayload.fromMap(json.decode(source));
}