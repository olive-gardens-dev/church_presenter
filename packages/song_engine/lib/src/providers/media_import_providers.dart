import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'songs_engine_providers.dart'; // Imports databaseProvider & worshipContentRepositoryProvider
import '../repositories/media_repository.dart';
import '../services/deduplication_service.dart';
import '../services/import_manager_service.dart';

/// Provides the MediaRepository for handling Backgrounds, MP3s, and PDFs.
final mediaRepositoryProvider = Provider<MediaRepository>((ref) {
  final dbProvider = ref.watch(databaseProvider);
  return SqliteMediaRepository(dbProvider);
});

/// Provides the stateless Deduplication Service.
final deduplicationServiceProvider = Provider<DeduplicationService>((ref) {
  return DeduplicationService();
});

/// Provides the ImportManagerService, bridging the DB, the Deduplicator, and XML parsing.
final importManagerServiceProvider = Provider<ImportManagerService>((ref) {
  final contentRepo = ref.watch(worshipContentRepositoryProvider);
  final dedupeService = ref.watch(deduplicationServiceProvider);
  return ImportManagerService(contentRepo, dedupeService);
});