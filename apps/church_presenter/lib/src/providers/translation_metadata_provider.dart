import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bible_engine/bible_engine.dart';

/// Fetches and caches the Translation Metadata to retrieve configuration
/// variables such as the font stack and book names for rendering.
final translationMetadataProvider = FutureProvider.family<BibleTranslation, String>((ref, translationId) async {
  final repository = ref.read(bibleRepositoryProvider);
  return await repository.getTranslationMetadata(translationId);
});