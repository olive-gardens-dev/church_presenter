import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart'; // <-- Missing import added
import 'config_db_provider.dart';

class ConfigRepository {
  final ConfigDbProvider _dbProvider;

  ConfigRepository(this._dbProvider);

  Future<String?> resolveValue({
    required String key,
    required String activeProfile,
  }) async {
    final db = await _dbProvider.database;

    final List<Map<String, dynamic>> maps = await db.query(
      'system_config',
      columns: ['profile_scope', 'value'],
      where: 'key = ? AND (profile_scope = ? OR profile_scope = ?)',
      whereArgs: [key, activeProfile, 'global'],
    );

    if (maps.isEmpty) return null;

    final targetMatch = maps.firstWhere(
          (m) => m['profile_scope'] == activeProfile,
      orElse: () => maps.firstWhere((m) => m['profile_scope'] == 'global'),
    );

    return targetMatch['value'] as String;
  }

  Future<void> setValue({
    required String key,
    required String profileScope,
    required String value,
    required String valueType,
  }) async {
    final db = await _dbProvider.database;

    await db.insert(
      'system_config',
      {
        'key': key,
        'profile_scope': profileScope,
        'value_type': valueType,
        'value': value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}

final _dbProvider = Provider((ref) => ConfigDbProvider());
final configRepositoryProvider = Provider((ref) {
  final db = ref.watch(_dbProvider);
  return ConfigRepository(db);
});