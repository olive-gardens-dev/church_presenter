import 'package:flutter/painting.dart';
import 'package:google_fonts/google_fonts.dart';

/// The strict typographic scale for the Lumen Design System.
///
/// We never use arbitrary font sizes. Everything must map to one of these levels.
class LumenTypography {
  LumenTypography._();

  /// The primary font family for the UI (Desktop/Web).
  /// Google Fonts handles the caching automatically.
  static final String _fontFamily = GoogleFonts.inter().fontFamily ?? 'sans-serif';

  // ==========================================
  // TYPOGRAPHIC SCALE
  // ==========================================

  /// Massive text for empty states or heroic numbers.
  static TextStyle get display => TextStyle(
    fontFamily: _fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
  );

  /// Screen headers and major section titles.
  static TextStyle get title => TextStyle(
    fontFamily: _fontFamily,
    fontSize: 24,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
  );

  /// Subsection headings and large card titles.
  static TextStyle get heading => TextStyle(
    fontFamily: _fontFamily,
    fontSize: 20,
    fontWeight: FontWeight.w600,
  );

  /// Minor titles, list headers.
  static TextStyle get subheading => TextStyle(
    fontFamily: _fontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w500,
  );

  /// Standard readable text for paragraphs and lists.
  static TextStyle get body => TextStyle(
    fontFamily: _fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w400,
  );

  /// Secondary text, metadata, or timestamps.
  static TextStyle get caption => TextStyle(
    fontFamily: _fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.2,
  );

  /// The smallest readable text for hints and minor labels.
  static TextStyle get hint => TextStyle(
    fontFamily: _fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.3,
  );
}