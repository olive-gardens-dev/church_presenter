import 'package:sqflite/sqflite.dart';
import '../models/bible_translation.dart';
import '../models/scripture.dart';
import 'bible_repository.dart';
import 'database_provider.dart';

class SqliteBibleRepository implements BibleRepository {
  final DatabaseProvider _dbProvider;

  // In-memory cache to prevent redundant configuration table reads
  final Map<String, BibleTranslation> _metadataCache = {};

  SqliteBibleRepository(this._dbProvider);

  String _getDbFileName(String translationId) => '$translationId.db';

  /// Ensures metadata is loaded and cached for the target translation
  Future<BibleTranslation> _ensureMetadata(String translationId) async {
    if (_metadataCache.containsKey(translationId)) {
      return _metadataCache[translationId]!;
    }

    final metadata = await getTranslationMetadata(translationId);
    _metadataCache[translationId] = metadata;
    return metadata;
  }

  /// Helper to safely resolve a book name from the cached list
  String _resolveBookName(BibleTranslation translation, int bookNum) {
    final index = bookNum - 1;
    if (index >= 0 && index < translation.bookNames.length) {
      return translation.bookNames[index];
    }
    return 'Book $bookNum';
  }

  @override
  Future<void> initialize(List<String> translationIds) async {
    for (final id in translationIds) {
      await _dbProvider.getDatabase(_getDbFileName(id));
      await _ensureMetadata(id);
    }
  }

  @override
  Future<BibleTranslation> getTranslationMetadata(String translationId) async {
    final db = await _dbProvider.getDatabase(_getDbFileName(translationId));
    final List<Map<String, dynamic>> configResult = await db.query('configuration');

    // Default fallback derived from the translation identifier string layout
    String language = translationId.split('_').first;
    List<String> bookNames = [];
    String fontStack = 'Baloo Chettan, Arial, Helvetica, sans-serif, Calibri';

    if (configResult.isNotEmpty) {
      final config = configResult.first;

      // Polymorphic case-insensitive column validation
      final languageKey = config.keys.firstWhere((k) => k.toLowerCase() == 'language', orElse: () => '');
      if (languageKey.isNotEmpty) {
        language = config[languageKey].toString();
      }

      final bookNamesKey = config.keys.firstWhere((k) => k.toLowerCase() == 'booknames', orElse: () => '');
      if (bookNamesKey.isNotEmpty) {
        final rawBooks = config[bookNamesKey].toString();
        bookNames = rawBooks.split(',').map((e) => e.replaceAll('"', '').trim()).toList();      }

      final fontStackKey = config.keys.firstWhere((k) => k.toLowerCase() == 'fonts' || k.toLowerCase() == 'fontstack', orElse: () => '');
      if (fontStackKey.isNotEmpty) {
        fontStack = config[fontStackKey].toString();
      }
    }

    return BibleTranslation(
      id: translationId,
      name: translationId,
      language: language,
      bookNames: bookNames,
      fontStack: fontStack,
    );
  }
  @override
  Future<Scripture> getVerse({
    required String translationId,
    required int bookNum,
    required int chapterNum,
    required int verseNum,
  }) async {
    final db = await _dbProvider.getDatabase(_getDbFileName(translationId));
    final translation = await _ensureMetadata(translationId);

    final List<Map<String, dynamic>> maps = await db.query(
      'words',
      where: 'bookNum = ? AND chNum = ? AND verseNum = ?',
      whereArgs: [bookNum, chapterNum, verseNum],
      limit: 1,
    );

    if (maps.isEmpty) {
      throw Exception('Verse not found: $translationId $bookNum:$chapterNum:$verseNum');
    }

    return Scripture.fromMap(
      maps.first,
      translationId: translationId,
      language: translation.language,
      bookName: _resolveBookName(translation, bookNum),
    );
  }

  @override
  Future<List<Scripture>> getChapter({
    required String translationId,
    required int bookNum,
    required int chapterNum,
  }) async {
    final db = await _dbProvider.getDatabase(_getDbFileName(translationId));
    final translation = await _ensureMetadata(translationId);

    final List<Map<String, dynamic>> maps = await db.query(
      'words',
      where: 'bookNum = ? AND chNum = ?',
      whereArgs: [bookNum, chapterNum],
      orderBy: 'verseNum ASC',
    );

    return maps.map((map) => Scripture.fromMap(
      map,
      translationId: translationId,
      language: translation.language,
      bookName: _resolveBookName(translation, bookNum),
    )).toList();
  }

  @override
  Future<List<Scripture>> search({
    required String translationId,
    required String query,
    int limit = 50,
    int offset = 0,
  }) async {
    final db = await _dbProvider.getDatabase(_getDbFileName(translationId));
    final translation = await _ensureMetadata(translationId);

    final List<Map<String, dynamic>> maps = await db.query(
      'words',
      where: 'word LIKE ?', // Updated from 'text' to 'word'
      whereArgs: ['%$query%'],
      limit: limit,
      offset: offset,
    );

    return maps.map((map) {
      final bNum = map['bookNum'] as int;
      return Scripture.fromMap(
        map,
        translationId: translationId,
        language: translation.language,
        bookName: _resolveBookName(translation, bNum),
      );
    }).toList();
  }
}