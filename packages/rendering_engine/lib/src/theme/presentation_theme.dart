// packages/presentation_engine/lib/src/theme/presentation_theme.dart

import 'package:rendering_engine/src/theme/theme_layer.dart';

class PresentationTheme {
  final String id;
  final String name;
  final String category; // 'worship', 'bible', 'sermon'
  final List<ThemeLayer> layers;
  final int canvasBackgroundColor; // The absolute base color

  // Animation settings for how this theme enters/exits
  final String transitionType; // 'fade', 'push', 'cut'
  final int transitionDurationMs;

  const PresentationTheme({
    required this.id,
    required this.name,
    required this.category,
    required this.layers,
    this.canvasBackgroundColor = 0xFF000000,
    this.transitionType = 'fade',
    this.transitionDurationMs = 300,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id, 'name': name, 'category': category,
      'canvasBackgroundColor': canvasBackgroundColor,
      'transitionType': transitionType, 'transitionDurationMs': transitionDurationMs,
      'layers': layers.map((x) => x.toMap()).toList(),
    };
  }

  factory PresentationTheme.fromMap(Map<String, dynamic> map) {
    return PresentationTheme(
      id: map['id'] ?? '',
      name: map['name'] ?? 'Untitled Theme',
      category: map['category'] ?? 'general',
      canvasBackgroundColor: map['canvasBackgroundColor'] ?? 0xFF000000,
      transitionType: map['transitionType'] ?? 'fade',
      transitionDurationMs: map['transitionDurationMs'] ?? 300,
      layers: map['layers'] != null
          ? List<ThemeLayer>.from(map['layers'].map((x) => ThemeLayer.fromMap(x)))
          : [],
    );
  }
}