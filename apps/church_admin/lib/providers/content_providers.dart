import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqlite_engine/sqlite_engine.dart';
import 'package:path/path.dart';

// ==========================================
// MODELS
// ==========================================
class SermonContent {
  final String id;
  final String title;
  final String speaker;
  final String tags;
  final String language;
  final DateTime date;

  SermonContent({required this.id, required this.title, required this.speaker, required this.tags, required this.language, required this.date});
}

class FeatureFlag {
  final String id;
  final String name;
  final String description;
  final String category;
  final bool isEnabled;

  FeatureFlag({required this.id, required this.name, required this.description, required this.category, required this.isEnabled});
}

// ==========================================
// SQLITE DATABASE ENGINE FOR CONTENT
// ==========================================
class ContentDatabaseEngine {
  Database? _db;
  Future<void>? _initFuture;

  Database get _requireDb {
    final db = _db;
    if (db == null || !db.isOpen) {
      throw StateError('ContentDatabaseEngine is not initialized.');
    }
    return db;
  }

  Future<void> init() async {
    if (_db != null && _db!.isOpen) return;
    if (_initFuture != null) {
      await _initFuture;
      return;
    }

    final future = () async {
      final factory = SqliteRuntime.ensureInitialized() ?? databaseFactory;
      final databasesPath = await factory.getDatabasesPath();
      final path = join(databasesPath, 'lefi_content.db');

      _db = await SqliteRuntime.openConfiguredDatabase(
        path,
        version: 1,
        enableWal: true,
        busyTimeoutMs: SqliteRuntime.defaultBusyTimeoutMs,
        enableForeignKeys: true,
        factoryOverride: factory,
        onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE sermons (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            speaker TEXT NOT NULL,
            tags TEXT NOT NULL,
            language TEXT NOT NULL,
            date TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE feature_flags (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            description TEXT NOT NULL,
            category TEXT NOT NULL,
            isEnabled INTEGER NOT NULL DEFAULT 0
          )
        ''');

        // Insert Default Feature Flags
        final defaultFlags = [
          {'id': 'ff_remote', 'name': 'Remote Control Access', 'description': 'Allow iPads to connect to the presenter.', 'category': 'Network', 'isEnabled': 1},
          {'id': 'ff_stage', 'name': 'Dark Stage Mode', 'description': 'Force OLED black backgrounds on all stage displays.', 'category': 'Display', 'isEnabled': 0},
          {'id': 'ff_livestream', 'name': 'OBS Livestream Integration', 'description': 'Enable WebSocket communication with OBS.', 'category': 'Broadcast', 'isEnabled': 1},
          {'id': 'ff_guest', 'name': 'Guest Mode', 'description': 'Allow users to browse songs without an account.', 'category': 'App', 'isEnabled': 0},
        ];

        for (var flag in defaultFlags) {
          await db.insert('feature_flags', flag);
        }
      },
    );
    }();
    _initFuture = future;
    try {
      await future;
    } finally {
      _initFuture = null;
    }
  }

  Future<void> close() async {
    if (_initFuture != null) {
      try {
        await _initFuture;
      } catch (_) {}
    }
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }

  // --- SERMON QUERIES ---
  Future<List<SermonContent>> getSermons() async {
    final results = await _requireDb.query('sermons', orderBy: 'date DESC');
    return results.map((r) => SermonContent(
      id: r['id'] as String,
      title: r['title'] as String,
      speaker: r['speaker'] as String,
      tags: r['tags'] as String,
      language: r['language'] as String,
      date: DateTime.parse(r['date'] as String),
    )).toList();
  }

  Future<void> addSermon(SermonContent sermon) async {
    await _requireDb.insert('sermons', {
      'id': sermon.id,
      'title': sermon.title,
      'speaker': sermon.speaker,
      'tags': sermon.tags,
      'language': sermon.language,
      'date': sermon.date.toIso8601String(),
    });
  }

  // --- FEATURE FLAG QUERIES ---
  Future<List<FeatureFlag>> getFeatureFlags() async {
    final results = await _requireDb.query('feature_flags');
    return results.map((r) => FeatureFlag(
      id: r['id'] as String,
      name: r['name'] as String,
      description: r['description'] as String,
      category: r['category'] as String,
      isEnabled: (r['isEnabled'] as int) == 1,
    )).toList();
  }

  Future<void> toggleFeature(String id, bool isEnabled) async {
    await _requireDb.update('feature_flags', {'isEnabled': isEnabled ? 1 : 0}, where: 'id = ?', whereArgs: [id]);
  }
}

// ==========================================
// RIVERPOD PROVIDERS
// ==========================================
final contentEngineProvider = FutureProvider<ContentDatabaseEngine>((ref) async {
  final engine = ContentDatabaseEngine();
  await engine.init();
  return engine;
});

class SermonNotifier extends AsyncNotifier<List<SermonContent>> {
  @override
  Future<List<SermonContent>> build() async {
    final engine = await ref.watch(contentEngineProvider.future);
    return await engine.getSermons();
  }

  Future<void> createSermon(String title, String speaker, String tags, String language) async {
    final engine = await ref.read(contentEngineProvider.future);
    await engine.addSermon(SermonContent(
        id: 'srm_${DateTime.now().millisecondsSinceEpoch}',
        title: title, speaker: speaker, tags: tags, language: language, date: DateTime.now()
    ));
    ref.invalidateSelf();
  }
}
final sermonProvider = AsyncNotifierProvider<SermonNotifier, List<SermonContent>>(SermonNotifier.new);

class FeatureFlagNotifier extends AsyncNotifier<List<FeatureFlag>> {
  @override
  Future<List<FeatureFlag>> build() async {
    final engine = await ref.watch(contentEngineProvider.future);
    return await engine.getFeatureFlags();
  }

  Future<void> toggleFlag(String id, bool currentState) async {
    final engine = await ref.read(contentEngineProvider.future);
    await engine.toggleFeature(id, !currentState);
    ref.invalidateSelf();
  }
}
final featureFlagProvider = AsyncNotifierProvider<FeatureFlagNotifier, List<FeatureFlag>>(FeatureFlagNotifier.new);