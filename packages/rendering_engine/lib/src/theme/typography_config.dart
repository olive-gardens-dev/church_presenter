// packages/presentation_engine/lib/src/theme/typography_config.dart

class TypographyConfig {
  final String fontFamily;
  final String fontWeight; // e.g., 'w400', 'w700', 'w900'
  final double maxSize;
  final double minSize;
  final int fontColor; // Hex value
  final double lineHeight;
  final double letterSpacing;

  // Advanced Broadcast FX
  final bool hasShadow;
  final int shadowColor;
  final double shadowBlur;
  final double shadowOffset;
  final bool hasStroke;
  final int strokeColor;
  final double strokeWidth;

  const TypographyConfig({
    this.fontFamily = 'Roboto',
    this.fontWeight = 'w700',
    this.maxSize = 120.0,
    this.minSize = 30.0,
    this.fontColor = 0xFFFFFFFF,
    this.lineHeight = 1.3,
    this.letterSpacing = 0.0,
    this.hasShadow = true,
    this.shadowColor = 0xAA000000,
    this.shadowBlur = 10.0,
    this.shadowOffset = 4.0,
    this.hasStroke = false,
    this.strokeColor = 0xFF000000,
    this.strokeWidth = 2.0,
  });

  Map<String, dynamic> toMap() {
    return {
      'fontFamily': fontFamily, 'fontWeight': fontWeight,
      'maxSize': maxSize, 'minSize': minSize, 'fontColor': fontColor,
      'lineHeight': lineHeight, 'letterSpacing': letterSpacing,
      'hasShadow': hasShadow, 'shadowColor': shadowColor, 'shadowBlur': shadowBlur, 'shadowOffset': shadowOffset,
      'hasStroke': hasStroke, 'strokeColor': strokeColor, 'strokeWidth': strokeWidth,
    };
  }

  factory TypographyConfig.fromMap(Map<String, dynamic> map) {
    return TypographyConfig(
      fontFamily: map['fontFamily'] ?? 'Roboto',
      fontWeight: map['fontWeight'] ?? 'w700',
      maxSize: (map['maxSize'] ?? 120.0).toDouble(),
      minSize: (map['minSize'] ?? 30.0).toDouble(),
      fontColor: map['fontColor'] ?? 0xFFFFFFFF,
      lineHeight: (map['lineHeight'] ?? 1.3).toDouble(),
      letterSpacing: (map['letterSpacing'] ?? 0.0).toDouble(),
      hasShadow: map['hasShadow'] ?? true,
      shadowColor: map['shadowColor'] ?? 0xAA000000,
      shadowBlur: (map['shadowBlur'] ?? 10.0).toDouble(),
      shadowOffset: (map['shadowOffset'] ?? 4.0).toDouble(),
      hasStroke: map['hasStroke'] ?? false,
      strokeColor: map['strokeColor'] ?? 0xFF000000,
      strokeWidth: (map['strokeWidth'] ?? 2.0).toDouble(),
    );
  }
}