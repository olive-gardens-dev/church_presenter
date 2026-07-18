import 'package:flutter/material.dart';
import '../tokens/lumen_colors.dart';
import '../tokens/lumen_typography.dart';

/// The core Theme Engine for the Lumen Design System.
///
/// Generates strict Material 3 ThemeData objects for our four core environments:
/// - Lumen Dark (Default everyday operation)
/// - Lumen Light (Preparation and office use)
/// - Ultra Dim (Night-vision preserved for A/V booths)
/// - Service Mode (Live worship operation)
class LumenTheme {
  LumenTheme._();

  // ==========================================
  // SHARED TYPOGRAPHY
  // ==========================================

  static TextTheme get _textTheme => TextTheme(
    displayLarge: LumenTypography.display,
    titleLarge: LumenTypography.title,
    headlineMedium: LumenTypography.heading,
    titleMedium: LumenTypography.subheading,
    bodyLarge: LumenTypography.body,
    bodySmall: LumenTypography.caption,
    labelSmall: LumenTypography.hint,
  );

  // ==========================================
  // 🌙 LUMEN DARK (Primary)
  // ==========================================

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: LumenColors.backgroundDark,
      colorScheme: const ColorScheme.dark(
        primary: LumenColors.accentBlue,
        surface: LumenColors.surfaceDark,
        surfaceContainerHighest: LumenColors.surfaceElevatedDark,
        error: LumenColors.danger,
      ),
      textTheme: _textTheme.apply(
        bodyColor: Colors.white.withOpacity(0.9),
        displayColor: Colors.white,
      ),
      // Future-proofing standard component shapes (Corners: 10px - 14px)
      cardTheme: CardThemeData(
        color: LumenColors.surfaceDark,
        elevation: 0, // We will use glass/shadows manually for liquid glass
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  // ==========================================
  // ☀️ LUMEN LIGHT (Office / Prep)
  // ==========================================

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: LumenColors.backgroundLight,
      colorScheme: const ColorScheme.light(
        primary: LumenColors.accentBlue,
        surface: LumenColors.surfaceLight,
        surfaceContainerHighest: Color(0xFFF4F4F5), // Soft gray for elevation
        error: LumenColors.danger,
      ),
      textTheme: _textTheme.apply(
        bodyColor: Colors.black87,
        displayColor: Colors.black,
      ),
      cardTheme: CardThemeData(
        color: LumenColors.surfaceLight,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  // ==========================================
  // 🌑 ULTRA DIM MODE (A/V Booths)
  // ==========================================

  static ThemeData get ultraDimTheme {
    // Drops the brightness by another ~20% compared to standard dark mode
    return darkTheme.copyWith(
      scaffoldBackgroundColor: Colors.black,
      colorScheme: const ColorScheme.dark(
        primary: LumenColors.accentSlate, // Muted accent to prevent glare
        surface: Color(0xFF09090B),
        surfaceContainerHighest: Color(0xFF121214),
        error: Color(0xFF991B1B), // Darkened red
      ),
      textTheme: _textTheme.apply(
        bodyColor: Colors.white.withOpacity(0.6), // Dimmed text
        displayColor: Colors.white.withOpacity(0.8),
      ),
    );
  }

  // ==========================================
  // 🎥 SERVICE MODE (Live Worship)
  // ==========================================

  static ThemeData get serviceModeTheme {
    // Inherits Ultra Dim, but we can use this getter later to enforce
    // strict UI changes (like hiding toolbars) at the router/component level.
    return ultraDimTheme;
  }
}