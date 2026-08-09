import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:google_fonts/google_fonts.dart'; // 🚨 FIX: Added Google Fonts importer
import '../theme/presentation_theme.dart';
import '../theme/theme_layer.dart';
import '../theme/layout_bounds.dart';
import '../theme/typography_config.dart';
import 'media_compositor.dart';

class SlideRenderer extends StatefulWidget {
  final String contentText;
  final String? referenceText; // 🚨 ADDED: Receives the reference from the payload
  final String? mediaPath;
  final VideoPlayerController? videoController;

  // The advanced Layer System
  final PresentationTheme? theme;

  // Legacy variables (Bridging the gap before Phase 3 is fully wired)
  final String fontName;
  final bool isCompact;
  final double fontSize;
  final int fontColorValue;
  final double shadowIntensity;

  const SlideRenderer({
    super.key,
    required this.contentText,
    this.referenceText, // 🚨 ADDED
    this.mediaPath,
    this.videoController,
    this.theme,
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
  static const int _cacheVersion = 8; // Bumped cache for reference injection
  static final Map<int, double> _sizeCache = {};

  /// 🚨 THE BRIDGE: Safely merges the Global Toolbar settings into the active Theme
  PresentationTheme get _activeTheme {
    final baseTheme = widget.theme ?? PresentationTheme(
      id: 'legacy_fallback',
      name: 'Legacy Fallback Theme',
      category: 'general',
      canvasBackgroundColor: 0xFF000000,
      layers: [
        ThemeLayer(
          id: 'bg_media',
          name: 'Background Media',
          type: LayerType.media,
          bounds: const LayoutBounds(x: 0, y: 0, width: 1.0, height: 1.0),
          zIndex: 0,
        ),
        ThemeLayer(
          id: 'main_lyrics',
          name: 'Main Text',
          type: LayerType.text,
          contentBinding: 'lyrics_current',
          // 🚨 FIX: Removed the forced lowerThird() math. Standard 90% centered box.
          bounds: const LayoutBounds(x: 0.05, y: 0.05, width: 0.90, height: 0.90),
          zIndex: 10,
        ),
      ],
    );

    // Apply global font, size, color, and shadow overrides to the text layer
    final updatedLayers = baseTheme.layers.map((layer) {
      if (layer.type == LayerType.text && (layer.contentBinding == 'lyrics_current' || layer.contentBinding == 'scripture_reference')) {
        final existingConfig = layer.typography ?? const TypographyConfig();
        return ThemeLayer(
          id: layer.id,
          name: layer.name,
          type: layer.type,
          bounds: layer.bounds,
          zIndex: layer.zIndex,
          contentBinding: layer.contentBinding,
          backgroundColor: layer.backgroundColor,
          cornerRadius: layer.cornerRadius,
          opacity: layer.opacity,
          typography: TypographyConfig(
            fontFamily: widget.fontName, // Global override
            fontColor: widget.fontColorValue, // Global override
            maxSize: widget.fontSize, // Global override
            minSize: existingConfig.minSize,
            lineHeight: existingConfig.lineHeight,
            letterSpacing: existingConfig.letterSpacing,
            fontWeight: existingConfig.fontWeight,
            hasShadow: widget.shadowIntensity > 0,
            shadowBlur: 15.0 * widget.shadowIntensity,
            shadowOffset: 4.0 * widget.shadowIntensity,
            hasStroke: true,
            strokeColor: 0xFF000000,
            strokeWidth: 3.0 * widget.shadowIntensity.clamp(0.5, 1.0),
          ),
        );
      }
      return layer;
    }).toList();

    return PresentationTheme(
      id: baseTheme.id,
      name: baseTheme.name,
      category: baseTheme.category,
      canvasBackgroundColor: baseTheme.canvasBackgroundColor,
      layers: updatedLayers,
    );
  }

  // 🚨 FIX: Extracts a safe Google Font or falls back gracefully
  TextStyle _getSafeTextStyle(TypographyConfig config, double fontSize) {
    final weight = _parseFontWeight(config.fontWeight);
    try {
      return GoogleFonts.getFont(
        config.fontFamily,
        fontSize: fontSize,
        height: config.lineHeight,
        letterSpacing: config.letterSpacing,
        fontWeight: weight,
      );
    } catch (e) {
      return TextStyle(
        fontFamily: config.fontFamily,
        fontSize: fontSize,
        height: config.lineHeight,
        letterSpacing: config.letterSpacing,
        fontWeight: weight,
      );
    }
  }

  double _getOptimalFontSize(double maxWidth, double maxHeight, String cleanText, TypographyConfig config) {
    if (cleanText.isEmpty) return config.maxSize;

    final cacheKey = Object.hash(_cacheVersion, cleanText, config.fontFamily, config.maxSize, maxWidth, maxHeight);
    if (_sizeCache.containsKey(cacheKey)) return _sizeCache[cacheKey]!;

    double minSize = config.minSize;
    double maxSize = config.maxSize;
    double optimalSize = minSize;

    const double heightBuffer = 40.0;
    final adjustedMaxHeight = (maxHeight - heightBuffer).clamp(50.0, maxHeight);

    while (maxSize - minSize > 0.5) {
      double mid = (minSize + maxSize) / 2;
      if (_checkTextFits(mid, maxWidth, adjustedMaxHeight, cleanText, config)) {
        optimalSize = mid;
        minSize = mid;
      } else {
        maxSize = mid;
      }
    }

    _sizeCache[cacheKey] = optimalSize;
    return optimalSize;
  }

  bool _checkTextFits(double size, double maxWidth, double maxHeight, String text, TypographyConfig config) {
    final style = _getSafeTextStyle(config, size);

    final textPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      textScaler: const TextScaler.linear(1.0),
    );

    textPainter.layout(maxWidth: maxWidth);
    if (textPainter.size.height > maxHeight) return false;
    if (textPainter.size.width > maxWidth) return false;

    return true;
  }

  FontWeight _parseFontWeight(String weight) {
    switch (weight) {
      case 'w400': return FontWeight.w400;
      case 'w500': return FontWeight.w500;
      case 'w600': return FontWeight.w600;
      case 'w700': return FontWeight.w700;
      case 'w900': return FontWeight.w900;
      default: return FontWeight.w700;
    }
  }

  String _sanitizeText(String input) {
    String clean = input
        .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'\\n'), '\n')
        .replaceAll('\u00A0', ' ')
        .replaceAll('\r', '')
        .replaceAll('\t', ' ')
        .trim();
    return clean.replaceAll(RegExp(r' +'), ' ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = _activeTheme;
    final layers = List<ThemeLayer>.from(theme.layers)..sort((a, b) => a.zIndex.compareTo(b.zIndex));
    final cleanText = _sanitizeText(widget.contentText);
    final cleanRef = widget.referenceText?.trim(); // Clean the reference text

    return Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: FittedBox(
            fit: BoxFit.contain,
            child: Container(
              width: 1920,
              height: 1080,
              color: Color(theme.canvasBackgroundColor),
              child: Stack(
                children: layers.map((layer) => _buildLayer(layer, cleanText, cleanRef, theme)).toList(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLayer(ThemeLayer layer, String cleanText, String? refText, PresentationTheme activeTheme) {
    final double left = layer.bounds.x * 1920.0;
    final double top = layer.bounds.y * 1080.0;
    final double width = layer.bounds.width * 1920.0;
    final double height = layer.bounds.height * 1080.0;

    Widget content = const SizedBox.shrink();

    switch (layer.type) {
      case LayerType.media:
        content = MediaCompositor(
          mediaPath: widget.mediaPath,
          videoController: widget.videoController,
        );
        break;

      case LayerType.shape:
        content = Container(
          decoration: BoxDecoration(
            color: layer.backgroundColor != null ? Color(layer.backgroundColor!) : Colors.transparent,
            borderRadius: BorderRadius.circular(layer.cornerRadius),
          ),
        );
        break;

      case LayerType.text:
        if (layer.typography != null) {
          String targetText = '';

          if (layer.contentBinding == 'lyrics_current') {
            targetText = cleanText;

            // 🚨 THE SMART FALLBACK: Appends the reference dynamically if there is no dedicated layer for it
            final hasRefLayer = activeTheme.layers.any((l) => l.contentBinding == 'scripture_reference');
            if (!hasRefLayer && refText != null && refText.isNotEmpty) {
              targetText = '$refText\n$targetText';
            }
          } else if (layer.contentBinding == 'scripture_reference') {
            targetText = refText ?? '';
          }

          if (targetText.isNotEmpty) {
            final optimalSize = _getOptimalFontSize(width, height, targetText, layer.typography!);
            content = _buildAdvancedText(targetText, layer.typography!, optimalSize);
          }
        }
        break;

      default:
        break;
    }

    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: Opacity(
        opacity: layer.opacity,
        child: content,
      ),
    );
  }

  Widget _buildAdvancedText(String text, TypographyConfig config, double fontSize) {
    final baseStyle = _getSafeTextStyle(config, fontSize);

    List<Widget> textStacks = [];

    if (config.hasStroke) {
      textStacks.add(Text(
        text,
        textAlign: TextAlign.center,
        softWrap: true,
        overflow: TextOverflow.visible,
        textScaler: const TextScaler.linear(1.0),
        style: baseStyle.copyWith(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = config.strokeWidth
            ..color = Color(config.strokeColor),
        ),
      ));
    }

    textStacks.add(Text(
      text,
      textAlign: TextAlign.center,
      softWrap: true,
      overflow: TextOverflow.visible,
      textScaler: const TextScaler.linear(1.0),
      style: baseStyle.copyWith(
        color: Color(config.fontColor),
        shadows: config.hasShadow ? [
          Shadow(
            color: const Color(0xFF000000),
            blurRadius: config.shadowBlur,
            offset: Offset(config.shadowOffset, config.shadowOffset),
          )
        ] : null,
      ),
    ));

    return Align(
      alignment: Alignment.center,
      child: Stack(
        alignment: Alignment.center,
        children: textStacks,
      ),
    );
  }
}