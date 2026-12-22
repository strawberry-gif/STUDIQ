import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  static const int version = 9;
  static const String fileName = 'studiq.db';

  Database? _database;
  DatabaseFactory? factoryOverride;
  String? pathOverride;

  Database get db {
    final database = _database;
    if (database == null) {
      throw StateError('The STUDIQ database has not been opened yet.');
    }
    return database;
  }

  Future<Database> open() async {
    if (_database != null) return _database!;
    final factory = factoryOverride ?? databaseFactory;
    final path =
        pathOverride ?? p.join(await factory.getDatabasesPath(), fileName);
    _database = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: version,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, v) => _createSchema(db),
        onUpgrade: _upgradeSchema,
      ),
    );
    return _database!;
  }

  void configureForTests({
    required DatabaseFactory factory,
    String path = inMemoryDatabasePath,
  }) {
    factoryOverride = factory;
    pathOverride = path;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  Future<String> databasePath() async {
    final factory = factoryOverride ?? databaseFactory;
    return pathOverride ?? p.join(await factory.getDatabasesPath(), fileName);
  }

  Future<Uint8List> exportBytes() async {
    final source = await databasePath();
    return File(source).readAsBytes();
  }

  Future<void> backupTo(String destinationPath) async {
    final source = await databasePath();
    await File(source).copy(destinationPath);
  }

  Future<void> restoreFrom(Uint8List bytes) async {
    await close();
    final destination = await databasePath();
    await File(destination).writeAsBytes(bytes, flush: true);
    await open();
  }

  Future<void> _createSchema(Database db) async {
    final batch = db.batch();
    batch.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS materials (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        file_name TEXT NOT NULL,
        file_type TEXT NOT NULL,
        file_path TEXT NOT NULL DEFAULT '',
        text TEXT NOT NULL,
        char_count INTEGER NOT NULL DEFAULT 0,
        page_count INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        last_studied_at INTEGER
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS facts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        material_id INTEGER NOT NULL REFERENCES materials(id) ON DELETE CASCADE,
        kind TEXT NOT NULL,
        term TEXT NOT NULL,
        definition TEXT NOT NULL,
        source TEXT NOT NULL,
        heading TEXT NOT NULL DEFAULT ''
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        material_id INTEGER NOT NULL REFERENCES materials(id) ON DELETE CASCADE,
        fact_id INTEGER REFERENCES facts(id) ON DELETE CASCADE,
        type TEXT NOT NULL,
        prompt TEXT NOT NULL,
        answer TEXT NOT NULL,
        options TEXT NOT NULL DEFAULT '[]',
        explanation TEXT NOT NULL DEFAULT '',
        source TEXT NOT NULL DEFAULT '',
        difficulty TEXT NOT NULL DEFAULT '',
        topic TEXT NOT NULL DEFAULT '',
        bloom TEXT NOT NULL DEFAULT '',
        focus TEXT NOT NULL DEFAULT '',
        weight INTEGER NOT NULL DEFAULT 0,
        bookmarked INTEGER NOT NULL DEFAULT 0,
        flash_status INTEGER NOT NULL DEFAULT 0,
        correct_count INTEGER NOT NULL DEFAULT 0,
        wrong_count INTEGER NOT NULL DEFAULT 0,
        mistake INTEGER NOT NULL DEFAULT 0,
        last_at INTEGER
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS attempts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        material_id INTEGER NOT NULL REFERENCES materials(id) ON DELETE CASCADE,
        mode TEXT NOT NULL,
        total INTEGER NOT NULL,
        correct INTEGER NOT NULL,
        duration_sec INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS gwa_semesters (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        is_current INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS gwa_subjects (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        semester_id INTEGER NOT NULL REFERENCES gwa_semesters(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        units REAL NOT NULL,
        grade REAL NOT NULL,
        auto_grade INTEGER NOT NULL DEFAULT 0,
        has_grade INTEGER NOT NULL DEFAULT 1,
        target_percentage REAL,
        created_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS gwa_periods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER NOT NULL REFERENCES gwa_subjects(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        is_current INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS gwa_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER NOT NULL REFERENCES gwa_subjects(id) ON DELETE CASCADE,
        period_id INTEGER REFERENCES gwa_periods(id) ON DELETE CASCADE,
        name TEXT NOT NULL, weight REAL NOT NULL, sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS gwa_assessments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL REFERENCES gwa_categories(id) ON DELETE CASCADE,
        title TEXT NOT NULL, score REAL NOT NULL, total REAL NOT NULL,
        notes TEXT NOT NULL DEFAULT '', recorded_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS review_schedules (
        item_id INTEGER PRIMARY KEY REFERENCES items(id) ON DELETE CASCADE,
        interval_days INTEGER NOT NULL DEFAULT 0,
        repetitions INTEGER NOT NULL DEFAULT 0,
        ease REAL NOT NULL DEFAULT 2.5,
        due_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS pomodoro_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL DEFAULT 'focus',
        minutes INTEGER NOT NULL,
        started_at INTEGER NOT NULL,
        completed_at INTEGER NOT NULL,
        subject_id INTEGER,
        subject_name TEXT NOT NULL DEFAULT ''
      )
    ''');
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_facts_material ON facts(material_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_items_material ON items(material_id, type)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_items_topic ON items(material_id, topic)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_attempts_material ON attempts(material_id)',
    );
    batch.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_items_unique_source ON items(material_id, type, prompt, answer)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_gwa_subjects_sem ON gwa_subjects(semester_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_pomo_completed ON pomodoro_sessions(completed_at)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_gwa_periods_subject ON gwa_periods(subject_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_gwa_categories_subject ON gwa_categories(subject_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_gwa_categories_period ON gwa_categories(period_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_gwa_assessments_category ON gwa_assessments(category_id)',
    );
    await batch.commit(noResult: true);
  }

  Future<void> _upgradeSchema(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _createSchema(db);
      final hasOld = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='study_sessions'",
      );
      if (hasOld.isNotEmpty) {
        await db.execute('''
          INSERT INTO pomodoro_sessions (kind, minutes, started_at, completed_at)
          SELECT 'focus', minutes, started_at, completed_at
          FROM study_sessions
          WHERE mode = 'focus' AND minutes > 0
        ''');
      }
    }
    if (oldVersion < 3) {
      await db.execute('''CREATE TABLE IF NOT EXISTS gwa_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER NOT NULL REFERENCES gwa_subjects(id) ON DELETE CASCADE,
        name TEXT NOT NULL, weight REAL NOT NULL, sort_order INTEGER NOT NULL DEFAULT 0
      )''');
      await db.execute('''CREATE TABLE IF NOT EXISTS gwa_assessments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL REFERENCES gwa_categories(id) ON DELETE CASCADE,
        title TEXT NOT NULL, score REAL NOT NULL, total REAL NOT NULL,
        notes TEXT NOT NULL DEFAULT '', recorded_at INTEGER NOT NULL
      )''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_gwa_categories_subject ON gwa_categories(subject_id)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_gwa_assessments_category ON gwa_assessments(category_id)',
      );
    }
    if (oldVersion < 4) {
      await db.execute('''CREATE TABLE IF NOT EXISTS review_schedules (
        item_id INTEGER PRIMARY KEY REFERENCES items(id) ON DELETE CASCADE,
        interval_days INTEGER NOT NULL DEFAULT 0,
        repetitions INTEGER NOT NULL DEFAULT 0,
        ease REAL NOT NULL DEFAULT 2.5,
        due_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');
    }
    if (oldVersion < 5) {
      await db.execute('''DELETE FROM items
        WHERE id NOT IN (
          SELECT MIN(id) FROM items
          GROUP BY material_id, type, prompt, answer
        )''');
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_items_unique_source ON items(material_id, type, prompt, answer)',
      );
    }
    if (oldVersion < 6) {
      final columns = (await db.rawQuery('PRAGMA table_info(gwa_subjects)'))
          .map((row) => row['name'])
          .toSet();
      for (final entry in const {'auto_grade': 0, 'has_grade': 1}.entries) {
        if (!columns.contains(entry.key)) {
          await db.execute(
            'ALTER TABLE gwa_subjects ADD COLUMN ${entry.key} INTEGER NOT NULL DEFAULT ${entry.value}',
          );
        }
      }
    }
    if (oldVersion < 7) {
      final columns = (await db.rawQuery('PRAGMA table_info(items)'))
          .map((row) => row['name'])
          .toSet();
      for (final entry in const {
        'difficulty': "''",
        'topic': "''",
        'bloom': "''",
      }.entries) {
        if (!columns.contains(entry.key)) {
          await db.execute(
            'ALTER TABLE items ADD COLUMN ${entry.key} TEXT NOT NULL DEFAULT ${entry.value}',
          );
        }
      }

      await db.execute('''
        UPDATE items SET topic = COALESCE(
          (SELECT f.heading FROM facts f WHERE f.id = items.fact_id), ''
        )
        WHERE topic = ''
      ''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_items_topic ON items(material_id, topic)',
      );
    }
    if (oldVersion < 8) {
      await db.execute('''CREATE TABLE IF NOT EXISTS gwa_periods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER NOT NULL REFERENCES gwa_subjects(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        is_current INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )''');

      final subjectColumns = (await db.rawQuery(
        'PRAGMA table_info(gwa_subjects)',
      )).map((row) => row['name']).toSet();
      if (!subjectColumns.contains('target_percentage')) {
        await db.execute(
          'ALTER TABLE gwa_subjects ADD COLUMN target_percentage REAL',
        );
      }

      final categoryColumns = (await db.rawQuery(
        'PRAGMA table_info(gwa_categories)',
      )).map((row) => row['name']).toSet();
      if (!categoryColumns.contains('period_id')) {
        await db.execute(
          'ALTER TABLE gwa_categories ADD COLUMN period_id INTEGER '
          'REFERENCES gwa_periods(id) ON DELETE CASCADE',
        );
      }

      final itemColumns = (await db.rawQuery('PRAGMA table_info(items)'))
          .map((row) => row['name'])
          .toSet();
      if (!itemColumns.contains('bookmarked')) {
        await db.execute(
          'ALTER TABLE items ADD COLUMN bookmarked INTEGER NOT NULL DEFAULT 0',
        );
      }

      final pomodoroColumns = (await db.rawQuery(
        'PRAGMA table_info(pomodoro_sessions)',
      )).map((row) => row['name']).toSet();
      if (!pomodoroColumns.contains('subject_id')) {
        await db.execute(
          'ALTER TABLE pomodoro_sessions ADD COLUMN subject_id INTEGER',
        );
      }
      if (!pomodoroColumns.contains('subject_name')) {
        await db.execute(
          "ALTER TABLE pomodoro_sessions ADD COLUMN subject_name TEXT NOT NULL DEFAULT ''",
        );
      }

      final subjects = await db.query('gwa_subjects', columns: ['id']);
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final subject in subjects) {
        final subjectId = subject['id'] as int;
        final existing = await db.query(
          'gwa_periods',
          columns: ['id'],
          where: 'subject_id = ?',
          whereArgs: [subjectId],
          limit: 1,
        );
        if (existing.isEmpty) {
          await db.insert('gwa_periods', {
            'subject_id': subjectId,
            'name': 'General',
            'sort_order': 0,
            'is_current': 1,
            'created_at': now,
          });
        }
      }
      await db.execute('''
        UPDATE gwa_categories SET period_id = (
          SELECT p.id FROM gwa_periods p
          WHERE p.subject_id = gwa_categories.subject_id
          ORDER BY p.id LIMIT 1
        ) WHERE period_id IS NULL
      ''');

      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_gwa_periods_subject ON gwa_periods(subject_id)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_gwa_categories_period ON gwa_categories(period_id)',
      );
    }
    if (oldVersion < 9) {
      final columns = (await db.rawQuery('PRAGMA table_info(items)'))
          .map((row) => row['name'])
          .toSet();
      if (!columns.contains('focus')) {
        await db.execute(
          "ALTER TABLE items ADD COLUMN focus TEXT NOT NULL DEFAULT ''",
        );
      }
      if (!columns.contains('weight')) {
        await db.execute(
          'ALTER TABLE items ADD COLUMN weight INTEGER NOT NULL DEFAULT 0',
        );
      }
    }
  }
}
