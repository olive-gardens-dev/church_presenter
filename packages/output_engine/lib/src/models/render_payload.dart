import 'dart:convert';

class RenderPayload {
  final String contentText;
  final String? mediaPath;
  final String fontName;
  final bool isBlack;
  final double fontSize;
  final int fontColorValue;
  final double shadowIntensity;

  RenderPayload({
    required this.contentText,
    this.mediaPath,
    required this.fontName,
    required this.isBlack,
    this.fontSize = 96.0,
    this.fontColorValue = 0xFFFFFFFF, // Default White
    this.shadowIntensity = 1.0,
  });

  Map<String, dynamic> toMap() {
    return {
      'contentText': contentText,
      'mediaPath': mediaPath,
      'fontName': fontName,
      'isBlack': isBlack,
      'fontSize': fontSize,
      'fontColorValue': fontColorValue,
      'shadowIntensity': shadowIntensity,
    };
  }

  factory RenderPayload.fromMap(Map<String, dynamic> map) {
    return RenderPayload(
      contentText: map['contentText'] ?? '',
      mediaPath: map['mediaPath'],
      fontName: map['fontName'] ?? 'Roboto',
      isBlack: map['isBlack'] ?? false,
      fontSize: map['fontSize']?.toDouble() ?? 96.0,
      fontColorValue: map['fontColorValue']?.toInt() ?? 0xFFFFFFFF,
      shadowIntensity: map['shadowIntensity']?.toDouble() ?? 1.0,
    );
  }

  String toJson() => json.encode(toMap());
  factory RenderPayload.fromJson(String source) => RenderPayload.fromMap(json.decode(source));
}