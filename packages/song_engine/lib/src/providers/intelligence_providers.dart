import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'songs_engine_providers.dart'; // Imports databaseProvider
import '../repositories/history_repository.dart';
import '../services/service_intelligence_service.dart';

/// Provides the repository for logging and retrieving raw presentation history.
final historyRepositoryProvider = Provider<HistoryRepository>((ref) {
  final dbProvider = ref.watch(databaseProvider);
  return SqliteHistoryRepository(dbProvider);
});

/// Provides the intelligence service for querying trends and usage insights.
final serviceIntelligenceServiceProvider = Provider<ServiceIntelligenceService>((ref) {
  final dbProvider = ref.watch(databaseProvider);
  return ServiceIntelligenceService(dbProvider);
});