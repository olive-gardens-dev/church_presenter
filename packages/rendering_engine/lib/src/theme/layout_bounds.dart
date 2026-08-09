// packages/presentation_engine/lib/src/theme/layout_bounds.dart

class LayoutBounds {
  final double x;      // 0.0 (left) to 1.0 (right)
  final double y;      // 0.0 (top) to 1.0 (bottom)
  final double width;  // 0.0 to 1.0 (100% width)
  final double height; // 0.0 to 1.0 (100% height)

  const LayoutBounds({
    this.x = 0.0,
    this.y = 0.0,
    this.width = 1.0,
    this.height = 1.0,
  });

  /// Factory for a classic Lower Third (bottom 25% of the screen)
  factory LayoutBounds.lowerThird() {
    return const LayoutBounds(x: 0.05, y: 0.75, width: 0.9, height: 0.2);
  }

  /// Factory for a classic Full Screen Safe Area
  factory LayoutBounds.safeAreaFull() {
    return const LayoutBounds(x: 0.05, y: 0.05, width: 0.9, height: 0.9);
  }

  Map<String, dynamic> toMap() => {'x': x, 'y': y, 'width': width, 'height': height};

  factory LayoutBounds.fromMap(Map<String, dynamic> map) {
    return LayoutBounds(
      x: (map['x'] ?? 0.0).toDouble(),
      y: (map['y'] ?? 0.0).toDouble(),
      width: (map['width'] ?? 1.0).toDouble(),
      height: (map['height'] ?? 1.0).toDouble(),
    );
  }
}