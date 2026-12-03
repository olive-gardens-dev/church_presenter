import 'dart:convert';
import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart'; // 🚨 NEW IMPORT
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'presentation_theme.dart';

final themeRepositoryProvider = Provider<ThemeRepository>((ref) => SqliteThemeRepository());

abstract class ThemeRepository {
  Future<void> saveTheme(PresentationTheme theme);
  Future<List<PresentationTheme>> getAllThemes();
  Future<void> deleteTheme(String id);
}

class SqliteThemeRepository implements ThemeRepository {
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;

    // 🚨 THE FIX: Use macOS Application Support Directory instead of getDatabasesPath()
    final supportDir = await getApplicationSupportDirectory();
    final dbFolder = Directory(join(supportDir.path, 'LEFI', 'databases'));

    if (!await dbFolder.exists()) {
      await dbFolder.create(recursive: true);
    }

    final path = join(dbFolder.path, 'lumen_themes.db');

    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE themes(
            id TEXT PRIMARY KEY,
            name TEXT,
            category TEXT,
            payload TEXT
          )
        ''');
      },
    );
    return _db!;
  }

  @override
  Future<void> saveTheme(PresentationTheme theme) async {
    final db = await database;
    await db.insert(
      'themes',
      {
        'id': theme.id,
        'name': theme.name,
        'category': theme.category,
        'payload': json.encode(theme.toMap()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<PresentationTheme>> getAllThemes() async {
    final db = await database;
    final maps = await db.query('themes', orderBy: 'name ASC');
    if (maps.isEmpty) return [];

    return maps.map((map) {
      final payload = json.decode(map['payload'] as String);
      return PresentationTheme.fromMap(payload);
    }).toList();
  }

  @override
  Future<void> deleteTheme(String id) async {
    final db = await database;
    await db.delete('themes', where: 'id = ?', whereArgs: [id]);
  }
}