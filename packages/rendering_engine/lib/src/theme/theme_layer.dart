// packages/presentation_engine/lib/src/theme/theme_layer.dart
import 'layout_bounds.dart';
import 'typography_config.dart';

enum LayerType { background, shape, text, media, camera }

class ThemeLayer {
  final String id;
  final String name;
  final LayerType type;
  final LayoutBounds bounds;
  final int zIndex; // Determines drawing order (0 is back, 100 is front)

  // Content binding (e.g., 'lyrics_current', 'scripture_reference', 'static_text')
  final String contentBinding;

  // Specific configurations based on type
  final int? backgroundColor;
  final TypographyConfig? typography;
  final double opacity;
  final double cornerRadius;

  const ThemeLayer({
    required this.id,
    required this.name,
    required this.type,
    required this.bounds,
    required this.zIndex,
    this.contentBinding = 'none',
    this.backgroundColor,
    this.typography,
    this.opacity = 1.0,
    this.cornerRadius = 0.0,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id, 'name': name, 'type': type.name,
      'bounds': bounds.toMap(), 'zIndex': zIndex, 'contentBinding': contentBinding,
      'backgroundColor': backgroundColor, 'opacity': opacity, 'cornerRadius': cornerRadius,
      'typography': typography?.toMap(),
    };
  }

  factory ThemeLayer.fromMap(Map<String, dynamic> map) {
    return ThemeLayer(
      id: map['id'] ?? '',
      name: map['name'] ?? 'Layer',
      type: LayerType.values.firstWhere((e) => e.name == map['type'], orElse: () => LayerType.shape),
      bounds: map['bounds'] != null ? LayoutBounds.fromMap(map['bounds']) : const LayoutBounds(),
      zIndex: map['zIndex'] ?? 0,
      contentBinding: map['contentBinding'] ?? 'none',
      backgroundColor: map['backgroundColor'],
      opacity: (map['opacity'] ?? 1.0).toDouble(),
      cornerRadius: (map['cornerRadius'] ?? 0.0).toDouble(),
      typography: map['typography'] != null ? TypographyConfig.fromMap(map['typography']) : null,
    );
  }
}