import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  static const int version = 1;
  static const String fileName = 'studiq.db';
  static const List<String> dataTables = [
    'subjects',
    'schedules',
    'assignments',
    'examinations',
    'assessments',
    'notes',
    'study_sessions',
    'reviewers',
    'questions',
    'quiz_results',
    'reminders',
    'settings',
  ];

  Database? _database;
  DatabaseFactory? factoryOverride;
  String? pathOverride;
  bool _testMode = false;

  Database get db {
    final database = _database;
    if (database == null) {
      throw StateError('The STUDIQ database has not been opened yet.');
    }
    return database;
  }

  bool get isOpen => _database != null;

  Future<Database> open() async {
    if (_database != null) return _database!;
    final factory = factoryOverride ?? databaseFactory;
    final path =
        pathOverride ??
        (_testMode
            ? inMemoryDatabasePath
            : p.join(await factory.getDatabasesPath(), fileName));
    _database = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: version,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _createSchema,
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
    _testMode = true;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  Future<void> _createSchema(Database db, int newVersion) async {
    final batch = db.batch();
    batch.execute('''
      CREATE TABLE subjects (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        code TEXT NOT NULL DEFAULT '',
        description TEXT NOT NULL DEFAULT '',
        instructor TEXT NOT NULL DEFAULT '',
        room TEXT NOT NULL DEFAULT '',
        color INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE schedules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER NOT NULL REFERENCES subjects(id) ON DELETE CASCADE,
        day_of_week INTEGER NOT NULL,
        start_minutes INTEGER NOT NULL,
        end_minutes INTEGER NOT NULL,
        room TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        reminder_minutes INTEGER NOT NULL DEFAULT 15,
        created_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE assignments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER NOT NULL REFERENCES subjects(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        due_at INTEGER NOT NULL,
        priority INTEGER NOT NULL DEFAULT 1,
        status TEXT NOT NULL DEFAULT 'upcoming',
        completed_at INTEGER,
        created_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE examinations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER NOT NULL REFERENCES subjects(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        exam_at INTEGER NOT NULL,
        duration_minutes INTEGER NOT NULL DEFAULT 60,
        coverage TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        prep_status INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE assessments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER NOT NULL REFERENCES subjects(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'other',
        score REAL NOT NULL DEFAULT 0,
        max_score REAL NOT NULL DEFAULT 100,
        date INTEGER NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER REFERENCES subjects(id) ON DELETE SET NULL,
        title TEXT NOT NULL,
        content TEXT NOT NULL DEFAULT '',
        pinned INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE study_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER REFERENCES subjects(id) ON DELETE SET NULL,
        label TEXT NOT NULL DEFAULT 'Focus session',
        mode TEXT NOT NULL DEFAULT 'focus',
        minutes INTEGER NOT NULL DEFAULT 0,
        started_at INTEGER NOT NULL,
        completed_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE reviewers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER REFERENCES subjects(id) ON DELETE SET NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE questions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        reviewer_id INTEGER NOT NULL REFERENCES reviewers(id) ON DELETE CASCADE,
        type TEXT NOT NULL DEFAULT 'mcq',
        prompt TEXT NOT NULL,
        options TEXT NOT NULL DEFAULT '[]',
        answer TEXT NOT NULL,
        explanation TEXT NOT NULL DEFAULT '',
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');
    batch.execute('''
      CREATE TABLE quiz_results (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        reviewer_id INTEGER NOT NULL REFERENCES reviewers(id) ON DELETE CASCADE,
        correct INTEGER NOT NULL DEFAULT 0,
        total INTEGER NOT NULL DEFAULT 0,
        taken_at INTEGER NOT NULL,
        details TEXT NOT NULL DEFAULT '[]'
      )
    ''');
    batch.execute('''
      CREATE TABLE reminders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        body TEXT NOT NULL DEFAULT '',
        scheduled_at INTEGER NOT NULL,
        repeat_rule TEXT NOT NULL DEFAULT 'none',
        enabled INTEGER NOT NULL DEFAULT 1,
        created_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    batch.execute(
      'CREATE INDEX idx_schedules_subject ON schedules(subject_id)',
    );
    batch.execute(
      'CREATE INDEX idx_schedules_day ON schedules(day_of_week, start_minutes)',
    );
    batch.execute(
      'CREATE INDEX idx_assignments_subject ON assignments(subject_id)',
    );
    batch.execute('CREATE INDEX idx_assignments_due ON assignments(due_at)');
    batch.execute('CREATE INDEX idx_exams_subject ON examinations(subject_id)');
    batch.execute('CREATE INDEX idx_exams_date ON examinations(exam_at)');
    batch.execute(
      'CREATE INDEX idx_assessments_subject ON assessments(subject_id)',
    );
    batch.execute('CREATE INDEX idx_assessments_date ON assessments(date)');
    batch.execute('CREATE INDEX idx_notes_subject ON notes(subject_id)');
    batch.execute('CREATE INDEX idx_notes_pinned ON notes(pinned, updated_at)');
    batch.execute(
      'CREATE INDEX idx_sessions_completed ON study_sessions(completed_at)',
    );
    batch.execute(
      'CREATE INDEX idx_questions_reviewer ON questions(reviewer_id)',
    );
    batch.execute(
      'CREATE INDEX idx_results_reviewer ON quiz_results(reviewer_id)',
    );
    batch.execute('CREATE INDEX idx_reminders_time ON reminders(scheduled_at)');
    await batch.commit(noResult: true);
    debugPrint('STUDIQ database created (v$newVersion)');
  }

  Future<void> _upgradeSchema(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    final migrations = <int, List<String>>{
      // Future schema migrations are appended here, e.g.
      // 2: ['ALTER TABLE assignments ADD COLUMN tags TEXT NOT NULL DEFAULT ""'],
    };
    for (var v = oldVersion + 1; v <= newVersion; v++) {
      for (final statement in migrations[v] ?? const <String>[]) {
        await db.execute(statement);
      }
    }
    debugPrint('STUDIQ database upgraded from v$oldVersion to v$newVersion');
  }

  Future<T> transaction<T>(Future<T> Function(Transaction txn) action) =>
      db.transaction(action);
}
