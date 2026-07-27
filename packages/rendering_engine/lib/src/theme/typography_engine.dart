import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class TypographyEngine {
  static TextStyle getSlideTextStyle({
    required String fontName,
    required double baseSize,
    bool isCompact = false,
  }) {
    return GoogleFonts.getFont(
      fontName,
      textStyle: TextStyle(
        color: Colors.white,
        fontSize: isCompact ? baseSize * 0.5 : baseSize,
        fontWeight: FontWeight.bold,
        height: 1.4,
        shadows: const [
          Shadow(color: Colors.black87, blurRadius: 4, offset: Offset(2, 2)),
          Shadow(color: Colors.black, blurRadius: 8, offset: Offset(0, 0)),
        ],
      ),
    );
  }
}