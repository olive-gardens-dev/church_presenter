import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bible_engine/bible_engine.dart';
import '../providers/translation_metadata_provider.dart';

class ScriptureSlideRenderer extends ConsumerWidget {
  final Scripture scripture;
  final double aspectRatio;

  const ScriptureSlideRenderer({
    super.key,
    required this.scripture,
    this.aspectRatio = 16 / 9,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metadataAsync = ref.watch(translationMetadataProvider(scripture.translationId));

    return AspectRatio(
      aspectRatio: aspectRatio,
      child: Container(
        color: Colors.black,
        padding: const EdgeInsets.symmetric(horizontal: 64.0, vertical: 48.0),
        child: metadataAsync.when(
          data: (metadata) {
            final fontList = metadata.fontStack.split(',').map((e) => e.trim()).toList();
            final primaryFont = fontList.isNotEmpty ? fontList.first : null;
            final fallbackFonts = fontList.length > 1 ? fontList.sublist(1) : null;

            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Center(
                    child: Text(
                      scripture.text,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: primaryFont,
                        fontFamilyFallback: fallbackFonts,
                        fontSize: 56.0,
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  '${scripture.bookName} ${scripture.chapterNum}:${scripture.verseNum}  |  ${metadata.name}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 24.0,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            );
          },
          loading: () => const Center(
            child: CircularProgressIndicator(color: Colors.white54),
          ),
          error: (error, stackTrace) => Center(
            child: Text(
              'Rendering Failure: $error',
              style: const TextStyle(color: Colors.redAccent, fontSize: 18.0),
            ),
          ),
        ),
      ),
    );
  }
}