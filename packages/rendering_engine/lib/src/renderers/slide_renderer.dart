import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../theme/typography_engine.dart';
import 'media_compositor.dart';

class SlideRenderer extends StatelessWidget {
  final String contentText;
  final String? mediaPath;
  final VideoPlayerController? videoController;
  final String fontName;
  final bool isCompact;

  const SlideRenderer({
    super.key,
    required this.contentText,
    this.mediaPath,
    this.videoController,
    this.fontName = 'Roboto',
    this.isCompact = false,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Dynamically calculate the maximum bounds of the container/window
        final maxWidth = constraints.maxWidth;
        final maxHeight = constraints.maxHeight;

        // Dynamic scaling factor based on whether it's a preview monitor or full screen
        final double textScaleBase = isCompact ? (maxHeight * 0.15) : (maxHeight * 0.08);

        return Stack(
          fit: StackFit.expand,
          children: [
            // 1. The Fluid Background Media Layer
            MediaCompositor(
              mediaPath: mediaPath,
              videoController: videoController,
            ),

            // 2. The Fluid Typography Layer
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: maxWidth * 0.04, // 8% margins dynamically
                vertical: maxHeight * 0.06,  // 10% margins dynamically
              ),
              child: Align(
                alignment: Alignment.center,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.center,
                  child: SizedBox(
                    width: 1920,
                    height: 1080,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 160.0, vertical: 120.0),
                      child: Center(
                        child: Text(
                          contentText.replaceAll(r'\n', '\n'),
                          key: ValueKey(contentText),
                          textAlign: TextAlign.center,
                          style: TypographyEngine.getSlideTextStyle(
                            fontName: fontName,
                            baseSize: 96.0,
                            isCompact: false,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}