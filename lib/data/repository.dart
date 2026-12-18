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

  Future<void> saveSetting(String key, String value) => _db.insert('settings', {
    'key': key,
    'value': value,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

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
    String? topic,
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
    final cleanTopic = topic?.trim() ?? '';
    if (cleanTopic.isNotEmpty) {
      where.add('LOWER(topic) = LOWER(?)');
      args.add(cleanTopic);
    }
    final rows = await _db.query(
      'items',
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: onlyMistakes ? 'wrong_count DESC, id' : 'id',
    );
    return rows.map(StudyItem.fromMap).toList();
  }

  Future<int> insertItems(int materialId, List<StudyItem> items) async {
    if (items.isEmpty) return 0;
    return _db.transaction((txn) async {
      var inserted = 0;
      for (final item in items) {
        final id = await txn.insert(
          'items',
          item.toMap(materialId, null),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        if (id > 0) inserted++;
      }
      return inserted;
    });
  }

  Future<List<StudyItem>> syncItems(
    int materialId,
    List<StudyItem> items,
  ) async {
    if (items.isEmpty) return [];
    return _db.transaction((txn) async {
      final result = <StudyItem>[];
      for (final item in items) {
        final values = item.toMap(materialId, null);
        const where =
            'material_id = ? AND type = ? AND prompt = ? AND answer = ?';
        final args = <Object?>[
          materialId,
          item.type.key,
          item.prompt,
          item.answer,
        ];
        await txn.insert(
          'items',
          values,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        await txn.update(
          'items',
          {
            for (final column in const [
              'options',
              'explanation',
              'source',
              'difficulty',
              'topic',
              'bloom',
              'focus',
              'weight',
            ])
              column: values[column],
          },
          where: where,
          whereArgs: args,
        );
        final rows = await txn.query('items', where: where, whereArgs: args);
        if (rows.isNotEmpty) result.add(StudyItem.fromMap(rows.first));
      }
      return result;
    });
  }

  Future<Set<String>> itemSignatures(int materialId) async {
    final rows = await _db.query(
      'items',
      columns: ['type', 'prompt', 'answer'],
      where: 'material_id = ?',
      whereArgs: [materialId],
    );
    return rows
        .map(
          (r) => StudyItem(
            type: ItemTypeX.parse(r['type'] as String),
            prompt: r['prompt'] as String,
            answer: r['answer'] as String,
          ).signature,
        )
        .toSet();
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
    const priority = ['ident', 'enum', 'mcq', 'tf', 'flashcard'];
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

  Future<void> setBookmarked(int itemId, bool bookmarked) => _db.update(
    'items',
    {'bookmarked': bookmarked ? 1 : 0},
    where: 'id = ? AND type = ?',
    whereArgs: [itemId, ItemType.flashcard.key],
  );

  Future<void> updateFlashcard({
    required int itemId,
    required String prompt,
    required String answer,
    required String explanation,
    required String source,
  }) => _db.update(
    'items',
    {
      'prompt': prompt,
      'answer': answer,
      'explanation': explanation,
      'source': source,
      'last_at': DateTime.now().millisecondsSinceEpoch,
    },
    where: 'id = ? AND type = ?',
    whereArgs: [itemId, ItemType.flashcard.key],
  );

  Future<void> resetProgress(int materialId) async {
    await _db.rawUpdate(
      '''
      UPDATE review_schedules SET interval_days = 0, repetitions = 0,
        ease = 2.5, due_at = ?, updated_at = ?
      WHERE item_id IN (SELECT id FROM items WHERE material_id = ?)
    ''',
      [
        DateTime.now().millisecondsSinceEpoch,
        DateTime.now().millisecondsSinceEpoch,
        materialId,
      ],
    );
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
      orderBy: 'created_at DESC, id DESC',
      limit: limit.clamp(1, 200),
    );
    return rows.map(Attempt.fromMap).toList();
  }

  Future<StudyAttemptStats> attemptStats({int? materialId}) async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS rounds, COALESCE(SUM(total), 0) AS questions, '
      'COALESCE(SUM(correct), 0) AS correct, MAX(created_at) AS last_at '
      'FROM attempts ${materialId == null ? '' : 'WHERE material_id = ?'}',
      [?materialId],
    );
    final row = rows.first;
    final last = row['last_at'] as int?;
    return StudyAttemptStats(
      attempts: (row['rounds'] as int?) ?? 0,
      questions: (row['questions'] as int?) ?? 0,
      correct: (row['correct'] as int?) ?? 0,
      lastAt: last == null ? null : DateTime.fromMillisecondsSinceEpoch(last),
    );
  }

  Future<List<TopicPerformance>> difficultTopics(
    int materialId, {
    int limit = 5,
  }) async {
    final rows = await _db.rawQuery(
      '''
      SELECT
        CASE WHEN TRIM(topic) = '' THEN 'General' ELSE topic END AS topic_name,
        COALESCE(SUM(correct_count), 0) AS correct,
        COALESCE(SUM(wrong_count), 0) AS wrong
      FROM items
      WHERE material_id = ? AND type != ?
      GROUP BY topic_name
      HAVING wrong > 0
      ORDER BY wrong DESC, correct ASC
      LIMIT ?
      ''',
      [materialId, ItemType.flashcard.key, limit.clamp(1, 20)],
    );
    return rows
        .map(
          (r) => TopicPerformance(
            topic: (r['topic_name'] as String?) ?? 'General',
            correct: (r['correct'] as int?) ?? 0,
            wrong: (r['wrong'] as int?) ?? 0,
          ),
        )
        .toList();
  }

  Future<List<Semester>> listSemesters() async {
    final rows = await _db.query(
      'gwa_semesters',
      orderBy: 'created_at DESC, id DESC',
    );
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

  Future<void> syncAutoGrades(
    List<GradeTransmutationRow> table, {
    int? subjectId,
  }) async {
    for (final subject in await allSubjects()) {
      if (!subject.autoGrade) continue;
      if (subjectId != null && subject.id != subjectId) continue;
      final period = await currentPeriodForSubject(subject.id!);
      final grades = <CategoryGrade>[
        if (period != null)
          for (final category in await categoriesForPeriod(period.id!))
            CategoryGrade(
              category: category,
              assessments: await assessmentsForCategory(category.id!),
            ),
      ];
      final percentage = GradeCalculator.weightedPercentage(grades);
      final grade = percentage == null
          ? null
          : GradeScale.convertPercentage(percentage, table);
      await _db.update(
        'gwa_subjects',
        {'grade': grade ?? 0, 'has_grade': grade == null ? 0 : 1},
        where: 'id = ?',
        whereArgs: [subject.id],
      );
    }
  }

  Future<int> saveSubject(
    GradedSubject subject, {
    String firstPeriodName = 'General',
  }) async {
    return _db.transaction((txn) async {
      late final int id;
      if (subject.id == null) {
        id = await txn.insert('gwa_subjects', {
          ...subject.toMap(),
          'created_at': DateTime.now().millisecondsSinceEpoch,
        });
      } else {
        await txn.update(
          'gwa_subjects',
          subject.toMap(),
          where: 'id = ?',
          whereArgs: [subject.id],
        );
        id = subject.id!;
      }
      final periods = await txn.query(
        'gwa_periods',
        columns: ['id'],
        where: 'subject_id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (periods.isEmpty) {
        var name = firstPeriodName.trim();
        if (name.isEmpty) name = 'General';
        await txn.insert('gwa_periods', {
          'subject_id': id,
          'name': name,
          'sort_order': 0,
          'is_current': 1,
          'created_at': DateTime.now().millisecondsSinceEpoch,
        });
      }
      return id;
    });
  }

  Future<void> deleteSubject(int id) =>
      _db.delete('gwa_subjects', where: 'id = ?', whereArgs: [id]);

  Future<List<GradingPeriod>> periodsForSubject(int subjectId) async {
    final rows = await _db.query(
      'gwa_periods',
      where: 'subject_id = ?',
      whereArgs: [subjectId],
      orderBy: 'sort_order, id',
    );
    return rows.map(GradingPeriod.fromMap).toList();
  }

  Future<GradingPeriod?> currentPeriodForSubject(int subjectId) async {
    final rows = await _db.query(
      'gwa_periods',
      where: 'subject_id = ?',
      whereArgs: [subjectId],
      orderBy: 'is_current DESC, sort_order, id',
      limit: 1,
    );
    return rows.isEmpty ? null : GradingPeriod.fromMap(rows.first);
  }

  Future<int> addPeriod(int subjectId, String name) {
    return _db.transaction((txn) async {
      final rows = await txn.query(
        'gwa_periods',
        where: 'subject_id = ?',
        whereArgs: [subjectId],
        orderBy: 'sort_order DESC, id DESC',
        limit: 1,
      );
      final nextOrder = rows.isEmpty
          ? 0
          : ((rows.first['sort_order'] as int?) ?? 0) + 1;
      return txn.insert('gwa_periods', {
        'subject_id': subjectId,
        'name': name,
        'sort_order': nextOrder,
        'is_current': rows.isEmpty ? 1 : 0,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    });
  }

  Future<void> renamePeriod(int id, String name) => _db.update(
    'gwa_periods',
    {'name': name},
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<void> setCurrentPeriod(int subjectId, int periodId) async {
    await _db.transaction((txn) async {
      await txn.update(
        'gwa_periods',
        {'is_current': 0},
        where: 'subject_id = ?',
        whereArgs: [subjectId],
      );
      await txn.update(
        'gwa_periods',
        {'is_current': 1},
        where: 'id = ? AND subject_id = ?',
        whereArgs: [periodId, subjectId],
      );
    });
  }

  Future<void> deletePeriod(int subjectId, int periodId) async {
    await _db.transaction((txn) async {
      final periods = await txn.query(
        'gwa_periods',
        columns: ['id', 'is_current'],
        where: 'subject_id = ?',
        whereArgs: [subjectId],
        orderBy: 'sort_order, id',
      );
      if (periods.length <= 1) return;
      final wasCurrent = periods.any(
        (p) => p['id'] == periodId && p['is_current'] == 1,
      );
      await txn.delete(
        'gwa_periods',
        where: 'id = ? AND subject_id = ?',
        whereArgs: [periodId, subjectId],
      );
      if (wasCurrent) {
        final rest = await txn.query(
          'gwa_periods',
          columns: ['id'],
          where: 'subject_id = ?',
          whereArgs: [subjectId],
          orderBy: 'sort_order, id',
          limit: 1,
        );
        if (rest.isNotEmpty) {
          await txn.update(
            'gwa_periods',
            {'is_current': 1},
            where: 'id = ?',
            whereArgs: [rest.first['id']],
          );
        }
      }
    });
  }

  Future<List<GradeCategory>> categoriesForSubject(int subjectId) async {
    final rows = await _db.query(
      'gwa_categories',
      where: 'subject_id = ?',
      whereArgs: [subjectId],
      orderBy: 'sort_order, id',
    );
    return rows.map(GradeCategory.fromMap).toList();
  }

  Future<List<GradeCategory>> categoriesForPeriod(int periodId) async {
    final rows = await _db.query(
      'gwa_categories',
      where: 'period_id = ?',
      whereArgs: [periodId],
      orderBy: 'sort_order, id',
    );
    return rows.map(GradeCategory.fromMap).toList();
  }

  Future<double> categoryWeightForPeriod(
    int periodId, {
    int? excludingId,
  }) async {
    final rows = await _db.rawQuery(
      'SELECT COALESCE(SUM(weight), 0) AS total FROM gwa_categories '
      'WHERE period_id = ? ${excludingId == null ? '' : 'AND id != ?'}',
      [periodId, ?excludingId],
    );
    return ((rows.first['total'] as num?) ?? 0).toDouble();
  }

  Future<int> addGradeCategory(GradeCategory category) =>
      _db.insert('gwa_categories', category.toMap());
  Future<void> updateGradeCategory(GradeCategory category) => _db.update(
    'gwa_categories',
    category.toMap(),
    where: 'id = ?',
    whereArgs: [category.id],
  );
  Future<void> deleteGradeCategory(int id) =>
      _db.delete('gwa_categories', where: 'id = ?', whereArgs: [id]);
  Future<List<GradeAssessment>> assessmentsForCategory(int categoryId) async {
    final rows = await _db.query(
      'gwa_assessments',
      where: 'category_id = ?',
      whereArgs: [categoryId],
      orderBy: 'recorded_at, id',
    );
    return rows.map(GradeAssessment.fromMap).toList();
  }

  Future<List<GradeAssessment>> assessmentsForSubject(int subjectId) async {
    final rows = await _db.rawQuery(
      "SELECT a.* FROM gwa_assessments a INNER JOIN gwa_categories c ON c.id = a.category_id WHERE c.subject_id = ? ORDER BY a.recorded_at, a.id",
      [subjectId],
    );
    return rows.map(GradeAssessment.fromMap).toList();
  }

  Future<int> addGradeAssessment(GradeAssessment assessment) =>
      _db.insert('gwa_assessments', assessment.toMap());
  Future<void> updateGradeAssessment(GradeAssessment assessment) => _db.update(
    'gwa_assessments',
    assessment.toMap(),
    where: 'id = ?',
    whereArgs: [assessment.id],
  );
  Future<void> deleteGradeAssessment(int id) =>
      _db.delete('gwa_assessments', where: 'id = ?', whereArgs: [id]);

  Future<void> initializeReviewSchedules(int materialId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.rawInsert(
      '''
      INSERT OR IGNORE INTO review_schedules
        (item_id, interval_days, repetitions, ease, due_at, updated_at)
      SELECT id, 0, 0, 2.5, ?, ? FROM items
      WHERE material_id = ? AND type = 'flashcard'
    ''',
      [now, now, materialId],
    );
  }

  Future<List<Map<String, Object?>>> dueReviewCards({int limit = 80}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    return _db.rawQuery(
      '''
      SELECT i.*, m.title AS material_title, rs.interval_days,
        rs.repetitions, rs.ease, rs.due_at
      FROM review_schedules rs
      INNER JOIN items i ON i.id = rs.item_id
      INNER JOIN materials m ON m.id = i.material_id
      WHERE rs.due_at <= ?
      ORDER BY rs.due_at, i.id
      LIMIT ?
    ''',
      [now, limit.clamp(1, 80)],
    );
  }

  Future<int> reviewDueCount() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM review_schedules WHERE due_at <= ?',
      [now],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<void> saveReviewSchedule({
    required int itemId,
    required int intervalDays,
    required int repetitions,
    required double ease,
    required DateTime dueAt,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.insert('review_schedules', {
      'item_id': itemId,
      'interval_days': intervalDays,
      'repetitions': repetitions,
      'ease': ease,
      'due_at': dueAt.millisecondsSinceEpoch,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> insertPomodoro(PomodoroSession session) =>
      _db.insert('pomodoro_sessions', {
        'kind': session.kind,
        'minutes': session.minutes,
        'started_at': session.startedAt.millisecondsSinceEpoch,
        'completed_at': session.completedAt.millisecondsSinceEpoch,
        'subject_id': session.subjectId,
        'subject_name': session.subjectName,
      });

  Future<List<PomodoroSession>> pomodoroBetween(
    DateTime from,
    DateTime to,
  ) async {
    final rows = await _db.query(
      'pomodoro_sessions',
      where: 'completed_at >= ? AND completed_at < ?',
      whereArgs: [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
      orderBy: 'completed_at DESC, id DESC',
    );
    return rows.map(PomodoroSession.fromMap).toList();
  }

  Future<List<PomodoroSession>> pomodoroHistory({int limit = 60}) async {
    final rows = await _db.query(
      'pomodoro_sessions',
      orderBy: 'completed_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(PomodoroSession.fromMap).toList();
  }

  Future<void> clearStudyData() async {
    await _db.delete('materials');
  }

  Future<void> clearUserData() async {
    await _db.transaction((txn) async {
      await txn.delete('materials');
      await txn.delete('gwa_semesters');
      await txn.delete('pomodoro_sessions');
      await txn.delete('review_schedules');
    });
  }
}
