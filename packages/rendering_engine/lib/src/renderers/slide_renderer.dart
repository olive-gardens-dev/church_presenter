import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../theme/typography_engine.dart';
import 'media_compositor.dart';

class SlideRenderer extends StatefulWidget {
  final String contentText;
  final String? mediaPath;
  final VideoPlayerController? videoController;
  final String fontName;
  final bool isCompact;
  final double fontSize; // Treated as MAX allowed font size
  final int fontColorValue;
  final double shadowIntensity;

  const SlideRenderer({
    super.key,
    required this.contentText,
    this.mediaPath,
    this.videoController,
    this.fontName = 'Roboto',
    this.isCompact = false,
    this.fontSize = 96.0,
    this.fontColorValue = 0xFFFFFFFF,
    this.shadowIntensity = 1.0,
  });

  @override
  State<SlideRenderer> createState() => _SlideRendererState();
}

class _SlideRendererState extends State<SlideRenderer> {
  // 🚨 VERSIONED CACHE: Clears old values on reload
  static const int _cacheVersion = 5;
  static final Map<int, double> _sizeCache = {};

  double _getOptimalFontSize(double maxWidth, double maxHeight, String cleanText) {
    if (cleanText.isEmpty) return widget.fontSize;

    final cacheKey = Object.hash(_cacheVersion, cleanText, widget.fontName, widget.fontSize, maxWidth, maxHeight);
    if (_sizeCache.containsKey(cacheKey)) {
      return _sizeCache[cacheKey]!;
    }

    double minSize = 10.0;
    double maxSize = widget.fontSize;
    double optimalSize = minSize;

    const double heightBuffer = 100.0;
    final adjustedMaxHeight = (maxHeight - heightBuffer).clamp(200.0, maxHeight);

    while (maxSize - minSize > 0.5) {
      double mid = (minSize + maxSize) / 2;
      if (_checkTextFits(mid, maxWidth, adjustedMaxHeight, cleanText)) {
        optimalSize = mid;
        minSize = mid;
      } else {
        maxSize = mid;
      }
    }

    // 🚨 TRACE 3: Print rendering math diagnostics
    print('📐 [RENDERER TRACE] Text Length: ${cleanText.length} | Max Allowed Font: ${widget.fontSize} | Calculated Optimal Font: $optimalSize');

    _sizeCache[cacheKey] = optimalSize;
    return optimalSize;
  }

  // double _getOptimalFontSize(double maxWidth, double maxHeight, String cleanText) {
  //   if (cleanText.isEmpty) return widget.fontSize;
  //
  //   final cacheKey = Object.hash(_cacheVersion, cleanText, widget.fontName, widget.fontSize, maxWidth, maxHeight);
  //   if (_sizeCache.containsKey(cacheKey)) {
  //     return _sizeCache[cacheKey]!;
  //   }
  //
  //   // Binary Search Algorithm with strict safety buffer for massive paragraphs
  //   double minSize = 10.0;
  //   double maxSize = widget.fontSize; // User configuration is absolute ceiling
  //   double optimalSize = minSize;
  //
  //   // 🚨 SAFETY BUFFER: Force massive paragraphs to fit into a tighter box during calculation
  //   // so Flutter's layout engine never miscalculates rounding errors at the edge.
  //   const double heightBuffer = 100.0;
  //   final adjustedMaxHeight = (maxHeight - heightBuffer).clamp(200.0, maxHeight);
  //
  //   while (maxSize - minSize > 0.5) {
  //     double mid = (minSize + maxSize) / 2;
  //     if (_checkTextFits(mid, maxWidth, adjustedMaxHeight, cleanText)) {
  //       optimalSize = mid; // Fits safely! Try scaling up.
  //       minSize = mid;
  //     } else {
  //       maxSize = mid; // Too tall or wide. Scale down.
  //     }
  //   }
  //
  //   _sizeCache[cacheKey] = optimalSize;
  //   return optimalSize;
  // }

  bool _checkTextFits(double size, double maxWidth, double maxHeight, String text) {
    final style = TypographyEngine.getSlideTextStyle(
      fontName: widget.fontName,
      baseSize: size,
      isCompact: widget.isCompact,
    ).copyWith(height: 1.35, letterSpacing: 0.0);

    final textPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      textScaler: const TextScaler.linear(1.0),
    );

    textPainter.layout(maxWidth: maxWidth);

    // 1. Must fit within our padded calculation height
    if (textPainter.size.height > maxHeight) return false;

    // 2. Must not overflow the horizontal width
    if (textPainter.size.width > maxWidth) return false;

    return true;
  }

  @override
  Widget build(BuildContext context) {
    // Exact safe area (1920x1080 minus 120px horizontal and 80px vertical padding)
    const double safeWidth = 1920.0 - 240.0;
    const double safeHeight = 1080.0 - 160.0;

    // BRUTAL SANITIZATION: Destroy non-breaking spaces (\u00A0) and hidden legacy characters
    String cleanText = widget.contentText
        .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'\\n'), '\n')
        .replaceAll('\u00A0', ' ')
        .replaceAll('\r', '')
        .replaceAll('\t', ' ')
        .trim();

    cleanText = cleanText.replaceAll(RegExp(r' +'), ' ');

    final optimalFontSize = _getOptimalFontSize(safeWidth, safeHeight, cleanText);

    return Stack(
      fit: StackFit.expand,
      children: [
        MediaCompositor(
          mediaPath: widget.mediaPath,
          videoController: widget.videoController,
        ),
        Center(
          child: FittedBox(
            fit: BoxFit.contain,
            child: Container(
              width: 1920,
              height: 1080,
              padding: const EdgeInsets.symmetric(horizontal: 120.0, vertical: 80.0),
              alignment: Alignment.center,
              child: Text(
                cleanText,
                textAlign: TextAlign.center,
                softWrap: true,
                overflow: TextOverflow.visible,
                textScaler: const TextScaler.linear(1.0),
                style: TypographyEngine.getSlideTextStyle(
                  fontName: widget.fontName,
                  baseSize: optimalFontSize,
                  isCompact: widget.isCompact,
                ).copyWith(
                  color: Color(widget.fontColorValue),
                  height: 1.35,
                  shadows: widget.shadowIntensity > 0 ? [
                    Shadow(
                        color: Colors.black.withOpacity((0.6 * widget.shadowIntensity).clamp(0.0, 1.0)),
                        blurRadius: 10 * widget.shadowIntensity,
                        offset: Offset(3 * widget.shadowIntensity, 3 * widget.shadowIntensity)
                    ),
                    Shadow(
                        color: Colors.black.withOpacity((0.9 * widget.shadowIntensity).clamp(0.0, 1.0)),
                        blurRadius: 20 * widget.shadowIntensity,
                        offset: Offset(0, 5 * widget.shadowIntensity)
                    ),
                  ] : null,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}