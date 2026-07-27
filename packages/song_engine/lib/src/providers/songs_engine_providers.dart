import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../database/database_provider.dart';
import '../services/synonym_service.dart';
import '../repositories/worship_content_repository.dart';

/// Provides the singleton instance of the DatabaseProvider.
/// Keeps the SQLite connection alive efficiently across the app.
final databaseProvider = Provider<DatabaseProvider>((ref) {
  final provider = DatabaseProvider();
  ref.onDispose(() => provider.close());
  return provider;
});

/// Provides the stateless SynonymService for query expansion.
final synonymServiceProvider = Provider<SynonymService>((ref) {
  return SynonymService();
});

/// Provides the core WorshipContentRepository interface.
/// Injecting the Database and Synonym dependencies naturally.
final worshipContentRepositoryProvider = Provider<WorshipContentRepository>((ref) {
  final dbProvider = ref.watch(databaseProvider);
  final synonymService = ref.watch(synonymServiceProvider);

  return SqliteWorshipContentRepository(dbProvider, synonymService);
});