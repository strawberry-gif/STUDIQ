import 'package:sqflite/sqflite.dart';

import '../database.dart';
import '../models/note.dart';
import '../models/reminder.dart';
import '../models/study_session.dart';

class PersonalRepository {
  PersonalRepository(this._database);

  final AppDatabase _database;

  Database get _db => _database.db;

  Future<List<Note>> getNotes() async {
    final rows = await _db.query(
      'notes',
      orderBy: 'pinned DESC, updated_at DESC',
    );
    return rows.map(Note.fromMap).toList();
  }

  Future<int> saveNote(Note note) async {
    if (note.id == null) {
      return _db.insert('notes', note.toMap());
    }
    await _db.update(
      'notes',
      note.toMap(),
      where: 'id = ?',
      whereArgs: [note.id],
    );
    return note.id!;
  }

  Future<void> deleteNote(int id) =>
      _db.delete('notes', where: 'id = ?', whereArgs: [id]);

  Future<List<StudySession>> getStudySessions() async {
    final rows = await _db.query(
      'study_sessions',
      orderBy: 'completed_at DESC',
    );
    return rows.map(StudySession.fromMap).toList();
  }

  Future<int> saveStudySession(StudySession session) =>
      _db.insert('study_sessions', session.toMap());

  Future<void> deleteStudySession(int id) =>
      _db.delete('study_sessions', where: 'id = ?', whereArgs: [id]);

  Future<List<Reminder>> getReminders() async {
    final rows = await _db.query('reminders', orderBy: 'scheduled_at ASC');
    return rows.map(Reminder.fromMap).toList();
  }

  Future<int> saveReminder(Reminder reminder) async {
    if (reminder.id == null) {
      return _db.insert('reminders', reminder.toMap());
    }
    await _db.update(
      'reminders',
      reminder.toMap(),
      where: 'id = ?',
      whereArgs: [reminder.id],
    );
    return reminder.id!;
  }

  Future<void> deleteReminder(int id) =>
      _db.delete('reminders', where: 'id = ?', whereArgs: [id]);
}
