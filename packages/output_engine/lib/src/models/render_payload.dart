import 'dart:convert';

class RenderPayload {
  final String contentText;
  final String? nextContentText;
  final String? referenceText; // 🚨 Added for future-proofing dedicated reference layers
  final String? mediaPath;
  final bool isBlack;

  final Map<String, dynamic> theme;

  final String fontName;
  final double fontSize;
  final int fontColorValue;
  final double shadowIntensity;

  RenderPayload({
    required this.contentText,
    this.nextContentText,
    this.referenceText,
    this.mediaPath,
    required this.isBlack,
    this.theme = const {},
    this.fontName = 'Roboto',
    this.fontSize = 96.0,
    this.fontColorValue = 0xFFFFFFFF,
    this.shadowIntensity = 1.0,
  });

  Map<String, dynamic> toMap() {
    return {
      'contentText': contentText,
      'nextContentText': nextContentText,
      'referenceText': referenceText,
      'mediaPath': mediaPath,
      'isBlack': isBlack,
      'theme': theme,
      'fontName': fontName,
      'fontSize': fontSize,
      'fontColorValue': fontColorValue,
      'shadowIntensity': shadowIntensity,
    };
  }

  factory RenderPayload.fromMap(Map<String, dynamic> map) {
    return RenderPayload(
      contentText: map['contentText'] ?? '',
      nextContentText: map['nextContentText'],
      referenceText: map['referenceText'],
      mediaPath: map['mediaPath'],
      isBlack: map['isBlack'] ?? false,
      theme: map['theme'] ?? {},
      fontName: map['fontName'] ?? 'Roboto',
      fontSize: map['fontSize']?.toDouble() ?? 96.0,
      fontColorValue: map['fontColorValue']?.toInt() ?? 0xFFFFFFFF,
      shadowIntensity: map['shadowIntensity']?.toDouble() ?? 1.0,
    );
  }

  String toJson() => json.encode(toMap());
  factory RenderPayload.fromJson(String source) => RenderPayload.fromMap(json.decode(source));
}