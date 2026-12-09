import 'package:sqflite/sqflite.dart';

import '../database.dart';

class SettingsRepository {
  SettingsRepository(this._database);

  final AppDatabase _database;

  Future<Map<String, String>> getAll() async {
    final rows = await _database.db.query('settings');
    return {
      for (final row in rows)
        (row['key'] as String): (row['value'] as String? ?? ''),
    };
  }

  Future<void> put(String key, String value) async {
    await _database.db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> putAll(Map<String, String> values) async {
    final batch = _database.db.batch();
    for (final entry in values.entries) {
      batch.insert('settings', {
        'key': entry.key,
        'value': entry.value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }
}
