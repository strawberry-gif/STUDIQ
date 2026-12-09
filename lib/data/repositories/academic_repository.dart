import 'package:sqflite/sqflite.dart';

import '../database.dart';
import '../models/assessment.dart';
import '../models/assignment.dart';
import '../models/exam.dart';
import '../models/schedule.dart';
import '../models/subject.dart';

class AcademicRepository {
  AcademicRepository(this._database);

  final AppDatabase _database;

  Database get _db => _database.db;

  Future<List<Subject>> getSubjects() async {
    final rows = await _db.query(
      'subjects',
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(Subject.fromMap).toList();
  }

  Future<int> saveSubject(Subject subject) async {
    if (subject.id == null) {
      return _db.insert('subjects', subject.toMap());
    }
    await _db.update(
      'subjects',
      subject.toMap(),
      where: 'id = ?',
      whereArgs: [subject.id],
    );
    return subject.id!;
  }

  Future<void> deleteSubject(int id) =>
      _db.delete('subjects', where: 'id = ?', whereArgs: [id]);

  Future<List<Schedule>> getSchedules() async {
    final rows = await _db.query(
      'schedules',
      orderBy: 'day_of_week ASC, start_minutes ASC',
    );
    return rows.map(Schedule.fromMap).toList();
  }

  Future<int> saveSchedule(Schedule schedule) async {
    if (schedule.id == null) {
      return _db.insert('schedules', schedule.toMap());
    }
    await _db.update(
      'schedules',
      schedule.toMap(),
      where: 'id = ?',
      whereArgs: [schedule.id],
    );
    return schedule.id!;
  }

  Future<void> deleteSchedule(int id) =>
      _db.delete('schedules', where: 'id = ?', whereArgs: [id]);

  /// Applies the global class lead time to every class that has reminders on.
  Future<void> updateScheduleReminders(int minutes) async {
    await _db.update(
      'schedules',
      {'reminder_minutes': minutes},
      where: 'reminder_minutes > 0',
    );
  }

  Future<List<Assignment>> getAssignments() async {
    final rows = await _db.query('assignments', orderBy: 'due_at ASC, id DESC');
    return rows.map(Assignment.fromMap).toList();
  }

  Future<int> saveAssignment(Assignment assignment) async {
    if (assignment.id == null) {
      return _db.insert('assignments', assignment.toMap());
    }
    await _db.update(
      'assignments',
      assignment.toMap(),
      where: 'id = ?',
      whereArgs: [assignment.id],
    );
    return assignment.id!;
  }

  Future<void> deleteAssignment(int id) =>
      _db.delete('assignments', where: 'id = ?', whereArgs: [id]);

  Future<List<Exam>> getExams() async {
    final rows = await _db.query('examinations', orderBy: 'exam_at ASC');
    return rows.map(Exam.fromMap).toList();
  }

  Future<int> saveExam(Exam exam) async {
    if (exam.id == null) {
      return _db.insert('examinations', exam.toMap());
    }
    await _db.update(
      'examinations',
      exam.toMap(),
      where: 'id = ?',
      whereArgs: [exam.id],
    );
    return exam.id!;
  }

  Future<void> deleteExam(int id) =>
      _db.delete('examinations', where: 'id = ?', whereArgs: [id]);

  Future<List<Assessment>> getAssessments() async {
    final rows = await _db.query('assessments', orderBy: 'date DESC, id DESC');
    return rows.map(Assessment.fromMap).toList();
  }

  Future<int> saveAssessment(Assessment assessment) async {
    if (assessment.id == null) {
      return _db.insert('assessments', assessment.toMap());
    }
    await _db.update(
      'assessments',
      assessment.toMap(),
      where: 'id = ?',
      whereArgs: [assessment.id],
    );
    return assessment.id!;
  }

  Future<void> deleteAssessment(int id) =>
      _db.delete('assessments', where: 'id = ?', whereArgs: [id]);
}
