import 'package:sqflite/sqflite.dart';

import '../database.dart';
import '../models/reviewer.dart';

class LearningRepository {
  LearningRepository(this._database);

  final AppDatabase _database;

  Database get _db => _database.db;

  Future<List<Reviewer>> getReviewers() async {
    final rows = await _db.query('reviewers', orderBy: 'updated_at DESC');
    return rows.map(Reviewer.fromMap).toList();
  }

  Future<int> saveReviewer(Reviewer reviewer) async {
    if (reviewer.id == null) {
      return _db.insert('reviewers', reviewer.toMap());
    }
    await _db.update(
      'reviewers',
      reviewer.toMap(),
      where: 'id = ?',
      whereArgs: [reviewer.id],
    );
    return reviewer.id!;
  }

  Future<void> deleteReviewer(int id) =>
      _db.delete('reviewers', where: 'id = ?', whereArgs: [id]);

  Future<List<QuizQuestion>> getQuestions() async {
    final rows = await _db.query(
      'questions',
      orderBy: 'reviewer_id ASC, position ASC, id ASC',
    );
    return rows.map(QuizQuestion.fromMap).toList();
  }

  Future<int> saveQuestion(QuizQuestion question) async {
    if (question.id == null) {
      return _db.insert('questions', question.toMap());
    }
    await _db.update(
      'questions',
      question.toMap(),
      where: 'id = ?',
      whereArgs: [question.id],
    );
    return question.id!;
  }

  Future<void> deleteQuestion(int id) =>
      _db.delete('questions', where: 'id = ?', whereArgs: [id]);

  Future<List<QuizResult>> getResults() async {
    final rows = await _db.query('quiz_results', orderBy: 'taken_at DESC');
    return rows.map(QuizResult.fromMap).toList();
  }

  Future<int> saveResult(QuizResult result) =>
      _db.insert('quiz_results', result.toMap());

  Future<void> deleteResult(int id) =>
      _db.delete('quiz_results', where: 'id = ?', whereArgs: [id]);

  Future<void> touchReviewer(int id) async {
    await _db.update(
      'reviewers',
      {'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
