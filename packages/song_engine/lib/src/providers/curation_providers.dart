import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'songs_engine_providers.dart'; // Imports databaseProvider & worshipContentRepositoryProvider
import '../repositories/collection_repository.dart';
import '../services/language_variant_service.dart';

/// Provides the CollectionRepository for managing Playlists, Favorites, and Tags.
final collectionRepositoryProvider = Provider<CollectionRepository>((ref) {
  final dbProvider = ref.watch(databaseProvider);
  final contentRepo = ref.watch(worshipContentRepositoryProvider);

  return SqliteCollectionRepository(dbProvider, contentRepo);
});

/// Provides the LanguageVariantService for cross-language matching.
final languageVariantServiceProvider = Provider<LanguageVariantService>((ref) {
  final dbProvider = ref.watch(databaseProvider);

  return LanguageVariantService(dbProvider);
});