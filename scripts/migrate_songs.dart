import 'dart:convert';
import 'dart:io';
import 'package:args/args.dart';
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:xml/xml.dart';

// Enum for field states
enum FieldState { missing, empty, whitespace, literal_null, literal_undefined, nonempty }

void main(List<String> arguments) async {
  final parser = ArgParser()
    ..addOption('input', abbr: 'i', help: 'Input XML file (e.g., songs.xml)', mandatory: true)
    ..addOption('output', abbr: 'o', help: 'Output SQLite file (e.g., songs.db)', mandatory: true)
    ..addFlag('validate', abbr: 'v', help: 'Run post-migration validation', defaultsTo: true)
    ..addOption('report', abbr: 'r', help: 'JSON Report output path');

  late final ArgResults argResults;
  try {
    argResults = parser.parse(arguments);
  } catch (e) {
    print('Error: ${e.toString()}');
    print(parser.usage);
    exit(1);
  }

  final inputPath = argResults['input'];
  final outputPath = argResults['output'];
  final reportPath = argResults['report'];
  final runValidation = argResults['validate'];

  final inputFile = File(inputPath);
  if (!inputFile.existsSync()) {
    print('FATAL: Input file $inputPath does not exist.');
    exit(1);
  }

  final tempDbPath = p.join(p.dirname(outputPath), 'temp_migration_${DateTime.now().millisecondsSinceEpoch}.db');

  print('--- LEFI XML TO SQLITE PRESERVATION MIGRATION ---');
  print('Input: $inputPath');
  print('Temp DB: $tempDbPath');

  final db = sqlite3.open(tempDbPath);

  try {
    _applyPragmas(db);
    _createSchema(db);

    print('Parsing XML file into memory...');
    final document = XmlDocument.parse(inputFile.readAsStringSync());
    final songNodes = document.findAllElements('song').toList();

    print('Found ${songNodes.length} source records. Beginning migration...');

    final stats = await _migrateRecords(db, songNodes);

    bool isValid = true;
    if (runValidation) {
      print('Running aggressive validation...');
      isValid = _runValidation(db, songNodes.length, stats);
    }

    db.dispose();

    if (isValid) {
      print('Validation PASSED. Committing atomic replacement...');
      final tempFile = File(tempDbPath);
      if (File(outputPath).existsSync()) {
        File(outputPath).deleteSync();
      }
      tempFile.renameSync(outputPath);
      print('SUCCESS: Database successfully saved to $outputPath');
    } else {
      print('FATAL: Validation FAILED. Temporary DB retained at $tempDbPath for forensics.');
      exit(1);
    }

    if (reportPath != null) {
      _writeReport(reportPath, stats, isValid);
    }

  } catch (e, stack) {
    print('FATAL EXCEPTION: $e\n$stack');
    db.dispose();
    exit(1);
  }
}

/// Applies safety and performance configurations to SQLite
void _applyPragmas(Database db) {
  db.execute('PRAGMA foreign_keys = ON;'); // Prevent orphaned records
  db.execute('PRAGMA journal_mode = WAL;'); // Write-Ahead Logging for safety and speed
  db.execute('PRAGMA synchronous = NORMAL;');
}

/// Creates the strictly normalized, lossless schema
void _createSchema(Database db) {
  db.execute('''
    CREATE TABLE categories (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE,
      first_source_index INTEGER NOT NULL,
      song_count INTEGER DEFAULT 0,
      created_at TEXT NOT NULL
    );
  ''');

  db.execute('''
    CREATE TABLE songs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      source_record_index INTEGER NOT NULL UNIQUE,
      category_id INTEGER NOT NULL,
      name TEXT NOT NULL,
      name2 TEXT,
      font TEXT,
      font2 TEXT,
      timestamp_raw TEXT,
      timestamp_parsed TEXT,
      timestamp_parse_status TEXT NOT NULL,
      yvideo TEXT,
      bkgnd TEXT,
      key_raw TEXT,
      copyright TEXT,
      notes TEXT,
      slide_raw TEXT NOT NULL,
      slide2_raw TEXT,
      tags_raw TEXT,
      slideseq_raw TEXT,
      subcat_raw TEXT,
      imported_at TEXT NOT NULL,
      FOREIGN KEY (category_id) REFERENCES categories(id)
    );
  ''');

  db.execute('''
    CREATE TABLE field_states (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      song_id INTEGER NOT NULL,
      field_name TEXT NOT NULL,
      state_classification TEXT NOT NULL,
      FOREIGN KEY (song_id) REFERENCES songs(id) ON DELETE CASCADE
    );
  ''');

  db.execute('''
    CREATE TABLE song_slides (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      song_id INTEGER NOT NULL,
      language_variant INTEGER NOT NULL,
      slide_index INTEGER NOT NULL,
      content_raw TEXT NOT NULL,
      source_delimiter TEXT NOT NULL,
      UNIQUE(song_id, language_variant, slide_index),
      FOREIGN KEY (song_id) REFERENCES songs(id) ON DELETE CASCADE
    );
  ''');

  db.execute('''
    CREATE TABLE source_records (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      song_id INTEGER NOT NULL UNIQUE,
      source_record_index INTEGER NOT NULL UNIQUE,
      raw_xml TEXT NOT NULL,
      source_hash TEXT NOT NULL UNIQUE,
      imported_at TEXT NOT NULL,
      migration_version TEXT NOT NULL,
      FOREIGN KEY (song_id) REFERENCES songs(id) ON DELETE CASCADE
    );
  ''');

  db.execute('''
    CREATE TABLE migration_errors (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      source_record_index INTEGER NOT NULL,
      error_message TEXT NOT NULL,
      stack_trace TEXT,
      occurred_at TEXT NOT NULL
    );
  ''');

  // Virtual table for Fast Text Search
  db.execute('''
    CREATE VIRTUAL TABLE song_search USING fts5(
      name, 
      name2, 
      category, 
      lyrics_derived, 
      content=songs, 
      content_rowid=id
    );
  ''');

  // Indexes for performance
  db.execute('CREATE INDEX idx_songs_category ON songs(category_id);');
  db.execute('CREATE INDEX idx_songs_name ON songs(name);');
}

/// Evaluates a string to classify its legacy/structural state
FieldState _evaluateFieldState(String? value) {
  if (value == null) return FieldState.missing;
  if (value.isEmpty) return FieldState.empty;
  if (value.trim().isEmpty) return FieldState.whitespace;
  if (value.toLowerCase() == 'null') return FieldState.literal_null;
  if (value.toLowerCase() == 'undefined') return FieldState.literal_undefined;
  return FieldState.nonempty;
}

/// Safely extracts text from an XML element
String? _extract(XmlElement node, String tag) {
  final elements = node.findElements(tag);
  if (elements.isEmpty) return null;
  return elements.first.innerText;
}

Map<String, dynamic> _parseTimestamp(String? raw) {
  if (raw == null || raw.trim().isEmpty) return {'parsed': null, 'status': 'empty'};
  if (raw.toLowerCase() == 'null') return {'parsed': null, 'status': 'literal_null'};

  final formats = [
    DateFormat("M/d/yyyy HH:mm"),
    DateFormat("M/d/yyyy H:mm"),
    DateFormat("MM/dd/yyyy HH:mm"),
    DateFormat("yyyy-MM-dd HH:mm:ss.SSSSSS"),
    DateFormat("MM/dd/yy hh:mm a"),
  ];

  for (var format in formats) {
    try {
      final date = format.parse(raw.trim());
      return {'parsed': date.toIso8601String(), 'status': 'parsed'};
    } catch (_) {}
  }
  return {'parsed': null, 'status': 'unsupported_format'};
}

/// Executes the core migration logic inside a transaction
Future<Map<String, dynamic>> _migrateRecords(Database db, List<XmlElement> songNodes) async {
  int successCount = 0;
  int errorCount = 0;
  final Map<String, int> categoryCache = {};

  final insertCategory = db.prepare('INSERT INTO categories (name, first_source_index, created_at) VALUES (?, ?, ?)');
  final insertSong = db.prepare('''
    INSERT INTO songs (
      source_record_index, category_id, name, name2, font, font2, timestamp_raw, 
      timestamp_parsed, timestamp_parse_status, yvideo, bkgnd, key_raw, copyright, 
      notes, slide_raw, slide2_raw, tags_raw, slideseq_raw, subcat_raw, imported_at
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  ''');
  final insertFieldState = db.prepare('INSERT INTO field_states (song_id, field_name, state_classification) VALUES (?, ?, ?)');
  final insertSource = db.prepare('INSERT INTO source_records (song_id, source_record_index, raw_xml, source_hash, imported_at, migration_version) VALUES (?, ?, ?, ?, ?, ?)');
  final insertSlide = db.prepare('INSERT INTO song_slides (song_id, language_variant, slide_index, content_raw, source_delimiter) VALUES (?, ?, ?, ?, ?)');
  final insertFts = db.prepare('INSERT INTO song_search (rowid, name, name2, category, lyrics_derived) VALUES (?, ?, ?, ?, ?)');
  final insertError = db.prepare('INSERT INTO migration_errors (source_record_index, error_message, stack_trace, occurred_at) VALUES (?, ?, ?, ?)');

  final migrationVersion = '1.0.0-LEFI-Preservation';
  final now = DateTime.now().toIso8601String();

  db.execute('BEGIN TRANSACTION;');

  for (int i = 0; i < songNodes.length; i++) {
    final node = songNodes[i];
    final recordIndex = i + 1;

    try {
      final rawXml = node.toXmlString();
      final sourceHash = sha256.convert(utf8.encode(rawXml)).toString();

      final categoryRaw = _extract(node, 'category');
      final name = _extract(node, 'name');

      if (name == null) throw Exception('Critical: <name> missing in record $recordIndex');

      // Resolve Category ID
      int categoryId;
      final catKey = categoryRaw ?? 'UNCATEGORIZED';
      if (!categoryCache.containsKey(catKey)) {
        insertCategory.execute([catKey, recordIndex, now]);
        categoryId = db.lastInsertRowId;
        categoryCache[catKey] = categoryId;
      } else {
        categoryId = categoryCache[catKey]!;
      }

      // Extract raw strings
      final name2 = _extract(node, 'name2');
      final font = _extract(node, 'font');
      final font2 = _extract(node, 'font2');
      final timestampRaw = _extract(node, 'timestamp');
      final yvideo = _extract(node, 'yvideo');
      final bkgnd = _extract(node, 'bkgnd');
      final key = _extract(node, 'key');
      final copyright = _extract(node, 'copyright');
      final notes = _extract(node, 'notes');
      final slideRaw = _extract(node, 'slide') ?? '';
      final slide2Raw = _extract(node, 'slide2');
      final tags = _extract(node, 'tags');
      final slideseq = _extract(node, 'slideseq');
      final subcat = _extract(node, 'subcat');

      final tsParse = _parseTimestamp(timestampRaw);

      insertSong.execute([
        recordIndex, categoryId, name, name2, font, font2, timestampRaw,
        tsParse['parsed'], tsParse['status'], yvideo, bkgnd, key, copyright,
        notes, slideRaw, slide2Raw, tags, slideseq, subcat, now
      ]);
      final songId = db.lastInsertRowId;

      // Track states for anomalous inputs
      final fieldsToTrack = {
        'bkgnd': bkgnd, 'timestamp': timestampRaw, 'yvideo': yvideo,
        'key': key, 'subcat': subcat, 'slide2': slide2Raw
      };

      for (var entry in fieldsToTrack.entries) {
        final state = _evaluateFieldState(entry.value);
        if (state != FieldState.nonempty) {
          insertFieldState.execute([songId, entry.key, state.name]);
        }
      }

      insertSource.execute([songId, recordIndex, rawXml, sourceHash, now, migrationVersion]);

      // Parse Slides Forensically
      final slideSegments = slideRaw.split('<slide>');
      for (int s = 0; s < slideSegments.length; s++) {
        insertSlide.execute([songId, 1, s, slideSegments[s], '<slide>']);
      }

      if (slide2Raw != null && slide2Raw.isNotEmpty) {
        final slide2Segments = slide2Raw.split('<slide>');
        for (int s = 0; s < slide2Segments.length; s++) {
          insertSlide.execute([songId, 2, s, slide2Segments[s], '<slide>']);
        }
      }

      // Populate Search Index (Replace <BR> with space for searching)
      final lyricsDerived = slideRaw.replaceAll(RegExp(r'<BR>|<br>', caseSensitive: false), ' ');
      insertFts.execute([songId, name, name2, catKey, lyricsDerived]);

      successCount++;
    } catch (e, st) {
      insertError.execute([recordIndex, e.toString(), st.toString(), now]);
      errorCount++;
    }
  }

  // Update category counts
  db.execute('''
    UPDATE categories SET song_count = (
      SELECT COUNT(*) FROM songs WHERE songs.category_id = categories.id
    )
  ''');

  db.execute('COMMIT;');

  insertCategory.dispose();
  insertSong.dispose();
  insertFieldState.dispose();
  insertSource.dispose();
  insertSlide.dispose();
  insertFts.dispose();
  insertError.dispose();

  return {
    'total_processed': songNodes.length,
    'success_count': successCount,
    'error_count': errorCount,
  };
}

/// Aggressive Verification
bool _runValidation(Database db, int sourceCount, Map<String, dynamic> stats) {
  final songCount = db.select('SELECT COUNT(*) as c FROM songs').first['c'] as int;
  final sourceCountDb = db.select('SELECT COUNT(*) as c FROM source_records').first['c'] as int;
  final errorCount = db.select('SELECT COUNT(*) as c FROM migration_errors').first['c'] as int;

  print('--- Validation Results ---');
  print('Source XML Nodes: $sourceCount');
  print('Database Songs: $songCount');
  print('Source Hashes Stored: $sourceCountDb');
  print('Caught Errors: $errorCount');

  if (sourceCount != songCount || sourceCount != sourceCountDb || errorCount > 0) {
    return false;
  }
  return true;
}

void _writeReport(String path, Map<String, dynamic> stats, bool isValid) {
  final report = {
    'timestamp': DateTime.now().toIso8601String(),
    'validation_passed': isValid,
    'statistics': stats
  };
  File(path).writeAsStringSync(jsonEncode(report));
  print('Report written to $path');
}