import 'dart:io';

import 'package:sqflite/sqflite.dart';

import 'database.dart';
import 'models.dart';

class Repository {
  Repository(this._database);

  final AppDatabase _database;

  Database get _db => _database.db;

  Future<Map<String, String>> loadSettings() async {
    final rows = await _db.query('settings');
    return {for (final r in rows) r['key'] as String: r['value'] as String};
  }

  Future<void> saveSetting(String key, String value) => _db.insert(
    'settings',
    {'key': key, 'value': value},
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  Future<void> deleteSetting(String key) =>
      _db.delete('settings', where: 'key = ?', whereArgs: [key]);

  Future<List<MaterialSummary>> listMaterials() async {
    final rows = await _db.rawQuery('''
      SELECT m.id, m.title, m.file_type, m.created_at, m.last_studied_at, m.char_count,
        (SELECT COUNT(*) FROM facts f WHERE f.material_id = m.id) AS fact_count,
        (SELECT COUNT(*) FROM items i WHERE i.material_id = m.id) AS item_count,
        (SELECT COUNT(*) FROM items i WHERE i.material_id = m.id AND i.type = 'flashcard') AS card_count,
        (SELECT COUNT(*) FROM items i WHERE i.material_id = m.id AND i.type = 'flashcard' AND i.flash_status = 2) AS known_count,
        (SELECT COUNT(*) FROM items i WHERE i.material_id = m.id AND i.mistake = 1) AS mistake_count,
        (SELECT COALESCE(SUM(i.correct_count + i.wrong_count), 0) FROM items i WHERE i.material_id = m.id) AS answered,
        (SELECT COALESCE(SUM(i.correct_count), 0) FROM items i WHERE i.material_id = m.id) AS correct
      FROM materials m
      ORDER BY COALESCE(m.last_studied_at, m.created_at) DESC
    ''');
    return rows.map(MaterialSummary.fromMap).toList();
  }

  Future<MaterialSummary?> summaryFor(int id) async {
    final all = await listMaterials();
    for (final m in all) {
      if (m.id == id) return m;
    }
    return null;
  }

  Future<StudyMaterial?> getMaterial(int id) async {
    final rows = await _db.query(
      'materials',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return StudyMaterial.fromMap(rows.first);
  }

  Future<int> insertMaterial(
    StudyMaterial material,
    List<Fact> facts,
    List<StudyItem> items,
  ) {
    return _db.transaction((txn) async {
      final id = await txn.insert('materials', material.toMap());
      await _insertGenerated(txn, id, facts, items);
      return id;
    });
  }

  Future<void> replaceGenerated(
    int materialId,
    List<Fact> facts,
    List<StudyItem> items,
  ) {
    return _db.transaction((txn) async {
      await txn.delete(
        'items',
        where: 'material_id = ?',
        whereArgs: [materialId],
      );
      await txn.delete(
        'facts',
        where: 'material_id = ?',
        whereArgs: [materialId],
      );
      await _insertGenerated(txn, materialId, facts, items);
    });
  }

  Future<void> _insertGenerated(
    Transaction txn,
    int materialId,
    List<Fact> facts,
    List<StudyItem> items,
  ) async {
    final factIds = <int>[];
    for (final fact in facts) {
      factIds.add(await txn.insert('facts', fact.toMap(materialId)));
    }
    final batch = txn.batch();
    for (final item in items) {
      final index = item.factIndex;
      final factId = index != null && index >= 0 && index < factIds.length
          ? factIds[index]
          : null;
      batch.insert('items', item.toMap(materialId, factId));
    }
    await batch.commit(noResult: true);
  }

  Future<void> renameMaterial(int id, String title) => _db.update(
    'materials',
    {'title': title},
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<void> deleteMaterial(int id) async {
    final material = await getMaterial(id);
    await _db.delete('materials', where: 'id = ?', whereArgs: [id]);
    final path = material?.filePath ?? '';
    if (path.isNotEmpty) {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  }

  Future<void> touchStudied(int id) => _db.update(
    'materials',
    {'last_studied_at': DateTime.now().millisecondsSinceEpoch},
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<List<Fact>> loadFacts(int materialId) async {
    final rows = await _db.query(
      'facts',
      where: 'material_id = ?',
      whereArgs: [materialId],
      orderBy: 'id',
    );
    return rows.map(Fact.fromMap).toList();
  }

  Future<List<StudyItem>> loadItems(
    int materialId, {
    ItemType? type,
    bool onlyMistakes = false,
    bool onlyLearning = false,
  }) async {
    final where = <String>['material_id = ?'];
    final args = <Object?>[materialId];
    if (type != null) {
      where.add('type = ?');
      args.add(type.key);
    }
    if (onlyMistakes) {
      where.add('mistake = 1');
      where.add("type != 'flashcard'");
    }
    if (onlyLearning) where.add('flash_status != 2');
    final rows = await _db.query(
      'items',
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: onlyMistakes ? 'wrong_count DESC, id' : 'id',
    );
    return rows.map(StudyItem.fromMap).toList();
  }

  Future<Map<ItemType, int>> typeCounts(int materialId) async {
    final rows = await _db.rawQuery(
      'SELECT type, COUNT(*) AS c FROM items WHERE material_id = ? GROUP BY type',
      [materialId],
    );
    return {
      for (final r in rows) ItemTypeX.parse(r['type'] as String): r['c'] as int,
    };
  }

  Future<int> mistakeCount(int materialId) async {
    final rows = await _db.rawQuery(
      "SELECT COUNT(*) AS c FROM items WHERE material_id = ? AND mistake = 1 AND type != 'flashcard'",
      [materialId],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<void> recordAnswer(int itemId, bool correct) async {
    await _db.rawUpdate(
      '''
      UPDATE items SET
        correct_count = correct_count + ?,
        wrong_count = wrong_count + ?,
        mistake = ?,
        last_at = ?
      WHERE id = ?
      ''',
      [
        correct ? 1 : 0,
        correct ? 0 : 1,
        correct ? 0 : 1,
        DateTime.now().millisecondsSinceEpoch,
        itemId,
      ],
    );
  }

  Future<void> overrideToCorrect(int itemId) => _db.rawUpdate(
    'UPDATE items SET correct_count = correct_count + 1, '
    'wrong_count = MAX(wrong_count - 1, 0), mistake = 0 WHERE id = ?',
    [itemId],
  );

  Future<void> recordMatching(int factId, bool firstTry) async {
    final rows = await _db.query(
      'items',
      columns: ['id', 'type'],
      where: 'fact_id = ?',
      whereArgs: [factId],
    );
    if (rows.isEmpty) return;
    const priority = ['ident', 'mcq', 'tf', 'flashcard'];
    Map<String, Object?>? target;
    for (final key in priority) {
      for (final r in rows) {
        if (r['type'] == key) {
          target = r;
          break;
        }
      }
      if (target != null) break;
    }
    if (target == null) return;
    await recordAnswer(target['id'] as int, firstTry);
  }

  Future<void> setFlashStatus(int itemId, int status) => _db.update(
    'items',
    {'flash_status': status, 'last_at': DateTime.now().millisecondsSinceEpoch},
    where: 'id = ?',
    whereArgs: [itemId],
  );

  Future<void> resetProgress(int materialId) async {
    await _db.update(
      'items',
      {
        'flash_status': 0,
        'correct_count': 0,
        'wrong_count': 0,
        'mistake': 0,
        'last_at': null,
      },
      where: 'material_id = ?',
      whereArgs: [materialId],
    );
    await _db.delete(
      'attempts',
      where: 'material_id = ?',
      whereArgs: [materialId],
    );
  }

  Future<void> saveAttempt({
    required int materialId,
    required String mode,
    required int total,
    required int correct,
    required int durationSec,
  }) async {
    await _db.insert('attempts', {
      'material_id': materialId,
      'mode': mode,
      'total': total,
      'correct': correct,
      'duration_sec': durationSec,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    await touchStudied(materialId);
  }

  Future<List<Attempt>> recentAttempts(int materialId, {int limit = 5}) async {
    final rows = await _db.query(
      'attempts',
      where: 'material_id = ?',
      whereArgs: [materialId],
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(Attempt.fromMap).toList();
  }

  Future<List<Semester>> listSemesters() async {
    final rows = await _db.query('gwa_semesters', orderBy: 'created_at DESC, id DESC');
    return rows.map(Semester.fromMap).toList();
  }

  Future<int> addSemester(String name, {bool makeCurrent = true}) async {
    return _db.transaction((txn) async {
      if (makeCurrent) {
        await txn.update('gwa_semesters', {'is_current': 0});
      }
      return txn.insert('gwa_semesters', {
        'name': name,
        'is_current': makeCurrent ? 1 : 0,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    });
  }

  Future<void> renameSemester(int id, String name) => _db.update(
    'gwa_semesters',
    {'name': name},
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<void> setCurrentSemester(int id) async {
    await _db.transaction((txn) async {
      await txn.update('gwa_semesters', {'is_current': 0});
      await txn.update(
        'gwa_semesters',
        {'is_current': 1},
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  Future<void> deleteSemester(int id) async {
    final wasCurrent = await _db.query(
      'gwa_semesters',
      where: 'id = ? AND is_current = 1',
      whereArgs: [id],
    );
    await _db.delete('gwa_semesters', where: 'id = ?', whereArgs: [id]);
    if (wasCurrent.isNotEmpty) {
      final rest = await _db.query(
        'gwa_semesters',
        orderBy: 'created_at DESC, id DESC',
        limit: 1,
      );
      if (rest.isNotEmpty) await setCurrentSemester(rest.first['id'] as int);
    }
  }

  Future<List<GradedSubject>> subjectsFor(int semesterId) async {
    final rows = await _db.query(
      'gwa_subjects',
      where: 'semester_id = ?',
      whereArgs: [semesterId],
      orderBy: 'id',
    );
    return rows.map(GradedSubject.fromMap).toList();
  }

  Future<List<GradedSubject>> allSubjects() async {
    final rows = await _db.query('gwa_subjects', orderBy: 'id');
    return rows.map(GradedSubject.fromMap).toList();
  }

  Future<void> saveSubject(GradedSubject subject) async {
    if (subject.id == null) {
      await _db.insert('gwa_subjects', {
        ...subject.toMap(),
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    } else {
      await _db.update(
        'gwa_subjects',
        subject.toMap(),
        where: 'id = ?',
        whereArgs: [subject.id],
      );
    }
  }

  Future<void> deleteSubject(int id) =>
      _db.delete('gwa_subjects', where: 'id = ?', whereArgs: [id]);

  Future<void> insertPomodoro(PomodoroSession session) => _db.insert(
    'pomodoro_sessions',
    {
      'kind': session.kind,
      'minutes': session.minutes,
      'started_at': session.startedAt.millisecondsSinceEpoch,
      'completed_at': session.completedAt.millisecondsSinceEpoch,
    },
  );

  Future<List<PomodoroSession>> pomodoroBetween(
    DateTime from,
    DateTime to,
  ) async {
    final rows = await _db.query(
      'pomodoro_sessions',
      where: 'completed_at >= ? AND completed_at < ?',
      whereArgs: [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
      orderBy: 'completed_at DESC',
    );
    return rows.map(PomodoroSession.fromMap).toList();
  }

  Future<List<PomodoroSession>> pomodoroHistory({int limit = 60}) async {
    final rows = await _db.query(
      'pomodoro_sessions',
      orderBy: 'completed_at DESC',
      limit: limit,
    );
    return rows.map(PomodoroSession.fromMap).toList();
  }

  Future<void> clearStudyData() async {
    await _db.delete('materials');
  }

  Future<void> clearAll() async {
    await _db.transaction((txn) async {
      await txn.delete('materials');
      await txn.delete('gwa_semesters');
      await txn.delete('pomodoro_sessions');
      await txn.delete('settings');
    });
  }
}
