import 'dart:ui';
import 'package:flutter/material.dart';

/// The core container for the "Liquid Glass" aesthetic.
///
/// Uses [BackdropFilter] to blur the background beneath it, creating
/// a frosted glass effect. It automatically adapts to Lumen Dark and Lumen Light.
class LumenGlassCard extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry padding;
  final double blurSigma;
  final double surfaceOpacity;

  const LumenGlassCard({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.padding = const EdgeInsets.all(24.0),
    this.blurSigma = 12.0, // High blur for premium depth
    this.surfaceOpacity = 0.65, // Translucent enough to see the background
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return ClipRRect(
      // Strictly enforces the 14px radius from our UI guidelines
      borderRadius: BorderRadius.circular(14.0),
      child: BackdropFilter(
        // The frosted glass blur engine
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          width: width,
          height: height,
          padding: padding,
          decoration: BoxDecoration(
            // Fetches the exact surface color from our Theme Engine, but makes it translucent
            color: theme.colorScheme.surface.withOpacity(surfaceOpacity),
            borderRadius: BorderRadius.circular(14.0),
            // The subtle edge highlight (white for dark mode, dark for light mode)
            border: Border.all(
              color: isDark
                  ? Colors.white.withOpacity(0.08)
                  : Colors.black.withOpacity(0.05),
              width: 1.0,
            ),
            // Soft shadow for depth layering
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20.0,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}