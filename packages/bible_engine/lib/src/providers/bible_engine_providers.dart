import 'dart:developer' as developer;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'database_provider.dart';
import 'bible_repository.dart';
import 'sqlite_bible_repository.dart';

part 'bible_engine_providers.g.dart';

@Riverpod(keepAlive: true)
DatabaseProvider database(DatabaseRef ref) {
  final provider = DatabaseProvider(
    logger: (message, [error, stackTrace]) {
      developer.log(message, error: error, stackTrace: stackTrace, name: 'BibleEngine.DatabaseProvider');
    },
  );

  ref.onDispose(() {
    provider.closeAll();
  });

  return provider;
}

@Riverpod(keepAlive: true)
BibleRepository bibleRepository(BibleRepositoryRef ref) {
  final dbProvider = ref.watch(databaseProvider);
  return SqliteBibleRepository(dbProvider);
}