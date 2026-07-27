import 'package:flutter/painting.dart';

/// The foundational color tokens for the Lumen Design System.
///
/// "Software should disappear. Worship should remain."
class LumenColors {
  LumenColors._();

  // ==========================================
  // NEUTRAL TOKENS (The calm background layers)
  // ==========================================

  /// The deepest background color for Lumen Dark. Not pure black.
  static const Color backgroundDark = Color(0xFF121214);

  /// Slightly elevated surface for cards and sidebars in Dark mode.
  static const Color surfaceDark = Color(0xFF1C1C1F);

  /// Elevated floating elements (dialogs, flyouts) in Dark mode.
  static const Color surfaceElevatedDark = Color(0xFF27272A);

  /// The primary background for Lumen Light. Warm white, not harsh.
  static const Color backgroundLight = Color(0xFFFAFAFA);

  /// Elevated surface for cards in Light mode.
  static const Color surfaceLight = Color(0xFFFFFFFF);

  // ==========================================
  // CURATED ACCENT TOKENS (User selectable)
  // ==========================================

  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color accentPurple = Color(0xFF8B5CF6);
  static const Color accentEmerald = Color(0xFF10B981);
  static const Color accentAmber = Color(0xFFF59E0B);
  static const Color accentRed = Color(0xFFEF4444);
  static const Color accentSlate = Color(0xFF64748B);

  // ==========================================
  // SEMANTIC TOKENS (State feedback)
  // ==========================================

  static const Color success = Color(0xFF10B981); // Matches Emerald
  static const Color warning = Color(0xFFF59E0B); // Matches Amber
  static const Color danger = Color(0xFFEF4444);  // Matches Red

  // ==========================================
  // CORE ALIASES (For main.dart UI binding)
  // ==========================================

  static const Color primary = accentBlue;
  static const Color error = danger;
}