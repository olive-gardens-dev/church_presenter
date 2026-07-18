import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'database_provider.dart';
import 'bible_repository.dart';
import 'sqlite_bible_repository.dart';

part 'bible_engine_providers.g.dart';

/// Provides the singleton instance of the DatabaseProvider.
/// Kept alive globally so database connections are cached and reused.
@Riverpod(keepAlive: true)
DatabaseProvider database(DatabaseRef ref) {
  final provider = DatabaseProvider();

  // Ensure we close connections if this provider is ever explicitly disposed
  ref.onDispose(() {
    provider.closeAll();
  });

  return provider;
}

/// Provides the concrete implementation of the BibleRepository.
/// Other packages in the JWS workspace will watch this provider to execute queries.
@Riverpod(keepAlive: true)
BibleRepository bibleRepository(BibleRepositoryRef ref) {
  final dbProvider = ref.watch(databaseProvider);
  return SqliteBibleRepository(dbProvider);
}