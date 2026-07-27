import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:bible_engine/bible_engine.dart';

part 'bible_orchestrator.g.dart';

/// Handles the asynchronous lifecycle of copying and mounting the target databases.
@riverpod
class BibleInitialization extends _$BibleInitialization {
  @override
  Future<void> build() async {
    final repository = ref.read(bibleRepositoryProvider);

    // Hardcoded default translations to spin up on startup.
    // This can be fed dynamically from a configuration engine later.
    await repository.initialize(['ENG_KJV', 'SPA_RVR']);
  }
}

/// Watches the current workspace coordinates and automatically fetches the
/// full chapter list of Scripture objects once initialization is complete.
@riverpod
class ActiveChapter extends _$ActiveChapter {
  @override
  Future<List<Scripture>> build({
    required String translationId,
    required int bookNum,
    required int chapterNum,
  }) async {
    // Force this provider to wait until the databases are physically mounted
    await ref.watch(bibleInitializationProvider.future);

    final repository = ref.read(bibleRepositoryProvider);
    return repository.getChapter(
      translationId: translationId,
      bookNum: bookNum,
      chapterNum: chapterNum,
    );
  }
}