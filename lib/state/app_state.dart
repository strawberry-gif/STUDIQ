import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/utils.dart';
import '../data/backup_service.dart';
import '../data/database.dart';
import '../data/models/assessment.dart';
import '../data/models/assignment.dart';
import '../data/models/exam.dart';
import '../data/models/grade_config.dart';
import '../data/models/note.dart';
import '../data/models/reminder.dart';
import '../data/models/reviewer.dart';
import '../data/models/schedule.dart';
import '../data/models/study_session.dart';
import '../data/models/subject.dart';
import '../data/repositories/academic_repository.dart';
import '../data/repositories/learning_repository.dart';
import '../data/repositories/personal_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../services/companion_engine.dart';
import '../services/notification_service.dart';
import 'study_timer.dart';

class NextClass {
  const NextClass({
    required this.schedule,
    required this.subject,
    required this.start,
  });

  final Schedule schedule;
  final Subject subject;
  final DateTime start;
}

class StudyDay {
  const StudyDay({required this.date, required this.minutes});

  final DateTime date;
  final int minutes;
}

class AppState extends ChangeNotifier {
  AppState({
    AppDatabase? database,
    NotificationService? notifications,
    BackupService? backup,
  }) : _database = database ?? AppDatabase.instance,
       notifications = notifications ?? NotificationService(),
       backup = backup ?? BackupService(database ?? AppDatabase.instance) {
    academic = AcademicRepository(_database);
    personal = PersonalRepository(_database);
    learning = LearningRepository(_database);
    settingsRepository = SettingsRepository(_database);
    timer = StudyTimerController(
      onComplete: _onTimerComplete,
      onEndScheduled: (end) =>
          unawaited(this.notifications.scheduleFocusEnd(end)),
      onEndCancelled: () => unawaited(this.notifications.cancelFocusEnd()),
    );
  }

  final AppDatabase _database;
  final NotificationService notifications;
  final BackupService backup;
  final CompanionEngine companion = const CompanionEngine();

  late final AcademicRepository academic;
  late final PersonalRepository personal;
  late final LearningRepository learning;
  late final SettingsRepository settingsRepository;
  late final StudyTimerController timer;

  final ValueNotifier<CompanionMoment?> announcement =
      ValueNotifier<CompanionMoment?>(null);
  Timer? _announcementTimer;

  bool initializing = true;
  bool initialized = false;
  String? error;
  Map<String, String> _settings = {};

  List<Subject> subjects = [];
  List<Schedule> schedules = [];
  List<Assignment> assignments = [];
  List<Exam> exams = [];
  List<Assessment> assessments = [];
  List<Note> notes = [];
  List<StudySession> studySessions = [];
  List<Reviewer> reviewers = [];
  List<QuizQuestion> questions = [];
  List<QuizResult> quizResults = [];
  List<Reminder> reminders = [];

  Map<String, String> get settings => Map.unmodifiable(_settings);
  bool get isReady => initialized && error == null;
  bool get isOnboarded => _settings['onboarding_complete'] == '1';

  Future<void> initialize() async {
    initializing = true;
    error = null;
    notifyListeners();
    try {
      await _database.open();
      await _loadEverything();
      await notifications.initialize();
      initialized = true;
      initializing = false;
      notifyListeners();
      unawaited(_syncNotifications());
    } catch (e, stack) {
      debugPrint('STUDIQ initialization failed: $e\n$stack');
      error = 'STUDIQ could not open your local library.';
      initializing = false;
      initialized = false;
      notifyListeners();
    }
  }

  Future<void> retryInitialization() => initialize();

  Future<void> _loadEverything() async {
    final results = await Future.wait<Object>([
      academic.getSubjects(),
      academic.getSchedules(),
      academic.getAssignments(),
      academic.getExams(),
      academic.getAssessments(),
      personal.getNotes(),
      personal.getStudySessions(),
      learning.getReviewers(),
      learning.getQuestions(),
      learning.getResults(),
      personal.getReminders(),
      settingsRepository.getAll(),
    ]);
    subjects = results[0] as List<Subject>;
    schedules = results[1] as List<Schedule>;
    assignments = results[2] as List<Assignment>;
    exams = results[3] as List<Exam>;
    assessments = results[4] as List<Assessment>;
    notes = results[5] as List<Note>;
    studySessions = results[6] as List<StudySession>;
    reviewers = results[7] as List<Reviewer>;
    questions = results[8] as List<QuizQuestion>;
    quizResults = results[9] as List<QuizResult>;
    reminders = results[10] as List<Reminder>;
    _settings = results[11] as Map<String, String>;
  }

  Future<void> refresh() async {
    await _loadEverything();
    notifyListeners();
  }

  Subject? subjectById(int? id) {
    if (id == null) return null;
    for (final subject in subjects) {
      if (subject.id == id) return subject;
    }
    return null;
  }

  Reviewer? reviewerById(int? id) {
    if (id == null) return null;
    for (final reviewer in reviewers) {
      if (reviewer.id == id) return reviewer;
    }
    return null;
  }

  // ---------------------------------------------------------------- profile

  String get displayName => _settings['display_name'] ?? '';
  String get schoolName => _settings['school_name'] ?? '';
  String get academicYear => _settings['academic_year'] ?? '';
  String get semester => _settings['semester'] ?? '';
  String get firstName => firstNameOf(displayName);
  String get initials => initialsOf(displayName);
  String get profileSubtitle {
    final pieces = [academicYear, semester].where((e) => e.isNotEmpty);
    if (pieces.isNotEmpty) return pieces.join(' · ');
    return schoolName.isNotEmpty ? schoolName : 'Your academic home';
  }

  ThemeMode get themeMode => switch (_settings['theme_mode']) {
    'dark' => ThemeMode.dark,
    'light' => ThemeMode.light,
    _ => ThemeMode.system,
  };

  bool get notificationsEnabled => _settings['notifications_enabled'] != '0';
  bool get classReminders => _settings['notif_classes'] != '0';
  bool get taskReminders => _settings['notif_tasks'] != '0';
  bool get examReminders => _settings['notif_exams'] != '0';
  bool get dailyStudyReminders => _settings['notif_daily_study'] == '1';
  int get notificationLeadMinutes =>
      int.tryParse(_settings['notif_lead_minutes'] ?? '') ?? 15;
  String get dailyStudyTime => _settings['daily_study_time'] ?? '19:00';
  int get dailyStudyGoal =>
      int.tryParse(_settings['daily_study_goal'] ?? '') ?? 120;

  GradeConfig get gradeConfig => GradeConfig.fromSettings(_settings);
  GradeCalculator get gradeCalculator => GradeCalculator(gradeConfig);

  Future<void> setSetting(String key, String value) async {
    await settingsRepository.put(key, value);
    _settings[key] = value;
    if (key == 'notif_lead_minutes') {
      final minutes = int.tryParse(value);
      if (minutes != null) {
        await academic.updateScheduleReminders(minutes);
        schedules = await academic.getSchedules();
      }
    }
    notifyListeners();
    if (key.startsWith('notif') || key == 'notifications_enabled') {
      unawaited(_syncNotifications());
    }
  }

  Future<void> setSettings(Map<String, String> values) async {
    await settingsRepository.putAll(values);
    _settings.addAll(values);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await setSetting('theme_mode', switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
  }

  Future<void> finishOnboarding({
    required String name,
    required String school,
    required String year,
    required String semester,
    required ThemeMode themeMode,
    required bool enableNotifications,
    required int dailyGoalMinutes,
  }) async {
    await setSettings({
      'onboarding_complete': '1',
      'display_name': name.trim(),
      'school_name': school.trim(),
      'academic_year': year.trim(),
      'semester': semester.trim(),
      'theme_mode': switch (themeMode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      },
      'notifications_enabled': enableNotifications ? '1' : '0',
      'notif_classes': _flag(enableNotifications),
      'notif_tasks': _flag(enableNotifications),
      'notif_exams': _flag(enableNotifications),
      'notif_daily_study': enableNotifications ? '1' : '0',
      'daily_study_goal': dailyGoalMinutes.toString(),
      'notif_lead_minutes': '15',
      'daily_study_time': '19:00',
    });
    if (enableNotifications) {
      await notifications.requestPermission();
    }
    unawaited(_syncNotifications());
  }

  String _flag(bool enabled) => enabled ? '1' : '0';

  Future<void> saveProfile({
    required String name,
    required String school,
    required String year,
    required String semester,
  }) async {
    await setSettings({
      'display_name': name.trim(),
      'school_name': school.trim(),
      'academic_year': year.trim(),
      'semester': semester.trim(),
    });
  }

  Future<void> saveGradeConfig(GradeConfig config) async {
    await setSettings(config.toSettings());
  }

  Future<bool> requestNotificationPermission() =>
      notifications.requestPermission();

  Future<void> syncNotifications() => _syncNotifications();

  Future<void> _syncNotifications() async {
    try {
      await notifications.syncAll(
        enabled: notificationsEnabled,
        subjects: subjects,
        schedules: schedules,
        assignments: assignments,
        exams: exams,
        reminders: reminders,
        settings: _settings,
      );
    } catch (error) {
      debugPrint('STUDIQ notification sync failed: $error');
    }
  }

  // ---------------------------------------------------------------- subjects

  Future<int> saveSubject(Subject subject) async {
    final id = await academic.saveSubject(subject);
    subjects = await academic.getSubjects();
    notifyListeners();
    unawaited(_syncNotifications());
    return id;
  }

  Future<void> deleteSubject(int id) async {
    await academic.deleteSubject(id);
    await _loadEverything();
    notifyListeners();
    unawaited(_syncNotifications());
  }

  List<Schedule> schedulesForSubject(int id) =>
      schedules.where((s) => s.subjectId == id).toList()..sort((a, b) {
        final day = a.dayOfWeek.compareTo(b.dayOfWeek);
        return day != 0 ? day : a.startMinutes.compareTo(b.startMinutes);
      });

  List<Assignment> assignmentsForSubject(int id) =>
      assignments.where((a) => a.subjectId == id).toList();

  List<Exam> examsForSubject(int id) =>
      exams.where((e) => e.subjectId == id).toList();

  List<Assessment> assessmentsForSubject(int id) =>
      assessments.where((a) => a.subjectId == id).toList();

  List<Note> notesForSubject(int id) =>
      notes.where((n) => n.subjectId == id).toList();

  double? subjectAverage(int subjectId) =>
      gradeCalculator.subjectAverage(assessmentsForSubject(subjectId));

  int nextExamForSubject(int subjectId) {
    final now = DateTime.now();
    final list =
        examsForSubject(subjectId).where((e) => e.endsAt.isAfter(now)).toList()
          ..sort((a, b) => a.examAt.compareTo(b.examAt));
    return list.length;
  }

  // --------------------------------------------------------------- schedules

  Future<int> saveSchedule(Schedule schedule) async {
    final id = await academic.saveSchedule(schedule);
    schedules = await academic.getSchedules();
    notifyListeners();
    unawaited(_syncNotifications());
    return id;
  }

  Future<void> deleteSchedule(int id) async {
    await academic.deleteSchedule(id);
    schedules = await academic.getSchedules();
    notifyListeners();
    unawaited(_syncNotifications());
  }

  List<Schedule> schedulesForDay(int dayOfWeek) =>
      schedules.where((s) => s.dayOfWeek == dayOfWeek).toList()
        ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

  List<Schedule> get todaySchedules => schedulesForDay(DateTime.now().weekday);

  NextClass? get nextClass {
    final now = DateTime.now();
    for (var offset = 0; offset <= 7; offset++) {
      final date = DateTime(
        now.year,
        now.month,
        now.day,
      ).add(Duration(days: offset));
      final daySchedules = schedulesForDay(date.weekday);
      for (final schedule in daySchedules) {
        final start = date.add(Duration(minutes: schedule.startMinutes));
        if (start.isAfter(now)) {
          final subject = subjectById(schedule.subjectId);
          if (subject != null) {
            return NextClass(
              schedule: schedule,
              subject: subject,
              start: start,
            );
          }
        }
      }
    }
    return null;
  }

  bool scheduleConflicts(Schedule candidate) {
    for (final existing in schedules) {
      if (existing.id != null && existing.id == candidate.id) continue;
      if (existing.conflictsWith(candidate)) return true;
    }
    return false;
  }

  Schedule? conflictingSchedule(Schedule candidate) {
    for (final existing in schedules) {
      if (existing.id != null && existing.id == candidate.id) continue;
      if (existing.conflictsWith(candidate)) return existing;
    }
    return null;
  }

  // --------------------------------------------------------------- tasks

  Future<int> saveAssignment(Assignment assignment) async {
    final id = await academic.saveAssignment(assignment);
    assignments = await academic.getAssignments();
    notifyListeners();
    unawaited(_syncNotifications());
    return id;
  }

  Future<void> deleteAssignment(int id) async {
    await academic.deleteAssignment(id);
    assignments = await academic.getAssignments();
    notifyListeners();
    unawaited(_syncNotifications());
  }

  Future<void> toggleAssignment(Assignment assignment) async {
    final completing = !assignment.isCompleted;
    final updated = assignment.copyWith(
      status: completing
          ? Assignment.statusCompleted
          : Assignment.statusUpcoming,
      completedAt: completing ? DateTime.now() : null,
      clearCompletedAt: !completing,
    );
    await academic.saveAssignment(updated);
    assignments = await academic.getAssignments();
    notifyListeners();
    unawaited(_syncNotifications());
    if (completing) {
      announce(companion.forTaskCompleted(pendingTasks.length));
    }
  }

  Future<void> setAssignmentStatus(Assignment assignment, String status) async {
    final completed = status == Assignment.statusCompleted;
    final updated = assignment.copyWith(
      status: status,
      completedAt: completed
          ? (assignment.completedAt ?? DateTime.now())
          : null,
      clearCompletedAt: !completed,
    );
    await academic.saveAssignment(updated);
    assignments = await academic.getAssignments();
    notifyListeners();
    unawaited(_syncNotifications());
    if (completed) {
      announce(companion.forTaskCompleted(pendingTasks.length));
    }
  }

  List<Assignment> get pendingTasks {
    final now = DateTime.now();
    final list = assignments.where((a) => !a.isCompleted).toList()
      ..sort((a, b) {
        final overdueA = a.dueAt.isBefore(now);
        final overdueB = b.dueAt.isBefore(now);
        if (overdueA != overdueB) return overdueA ? -1 : 1;
        return a.dueAt.compareTo(b.dueAt);
      });
    return list;
  }

  List<Assignment> get overdueTasks {
    final now = DateTime.now();
    return assignments
        .where((a) => !a.isCompleted && a.dueAt.isBefore(now))
        .toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  }

  List<Assignment> get dueTodayTasks {
    final now = DateTime.now();
    return assignments
        .where((a) => !a.isCompleted && Dates.isSameDay(a.dueAt, now))
        .toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  }

  List<Assignment> get completedAssignments =>
      assignments.where((a) => a.isCompleted).toList()..sort(
        (a, b) =>
            (b.completedAt ?? b.dueAt).compareTo(a.completedAt ?? a.dueAt),
      );

  List<Assignment> get upcomingTasks {
    final now = DateTime.now();
    return assignments
        .where((a) => !a.isCompleted && a.dueAt.isAfter(now))
        .toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  }

  int get completedTodayCount {
    final now = DateTime.now();
    return assignments
        .where(
          (a) =>
              a.isCompleted &&
              a.completedAt != null &&
              Dates.isSameDay(a.completedAt!, now),
        )
        .length;
  }

  int get completedThisWeekCount {
    final start = Dates.startOfWeek(DateTime.now());
    return assignments
        .where(
          (a) =>
              a.isCompleted &&
              a.completedAt != null &&
              !a.completedAt!.isBefore(start),
        )
        .length;
  }

  int get tasksDueThisWeekCount {
    final now = DateTime.now();
    final start = Dates.startOfWeek(now);
    final end = start.add(const Duration(days: 7));
    return assignments
        .where((a) => !a.dueAt.isBefore(start) && a.dueAt.isBefore(end))
        .length;
  }

  double get taskCompletionRate {
    if (assignments.isEmpty) return 0;
    return assignments.where((a) => a.isCompleted).length / assignments.length;
  }

  // ---------------------------------------------------------------- exams

  Future<int> saveExam(Exam exam) async {
    final id = await academic.saveExam(exam);
    exams = await academic.getExams();
    notifyListeners();
    unawaited(_syncNotifications());
    return id;
  }

  Future<void> deleteExam(int id) async {
    await academic.deleteExam(id);
    exams = await academic.getExams();
    notifyListeners();
    unawaited(_syncNotifications());
  }

  Future<void> updateExamPrep(Exam exam, int prep) async {
    await academic.saveExam(exam.copyWith(prepStatus: prep));
    exams = await academic.getExams();
    notifyListeners();
  }

  List<Exam> get upcomingExams {
    final now = DateTime.now();
    return exams.where((e) => e.endsAt.isAfter(now)).toList()
      ..sort((a, b) => a.examAt.compareTo(b.examAt));
  }

  List<Exam> get pastExams {
    final now = DateTime.now();
    return exams.where((e) => !e.endsAt.isAfter(now)).toList()
      ..sort((a, b) => b.examAt.compareTo(a.examAt));
  }

  Exam? get nextExam => upcomingExams.isEmpty ? null : upcomingExams.first;

  // ------------------------------------------------------------ assessments

  Future<int> saveAssessment(Assessment assessment) async {
    final id = await academic.saveAssessment(assessment);
    assessments = await academic.getAssessments();
    notifyListeners();
    return id;
  }

  Future<void> deleteAssessment(int id) async {
    await academic.deleteAssessment(id);
    assessments = await academic.getAssessments();
    notifyListeners();
  }

  Map<int, List<Assessment>> get assessmentsBySubject {
    final map = <int, List<Assessment>>{};
    for (final assessment in assessments) {
      map.putIfAbsent(assessment.subjectId, () => []).add(assessment);
    }
    for (final list in map.values) {
      list.sort((a, b) => a.date.compareTo(b.date));
    }
    return map;
  }

  double? get overallAverage =>
      gradeCalculator.overallAverage(assessmentsBySubject);

  List<Assessment> get gradeTimeline {
    final list = List<Assessment>.from(assessments)
      ..sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  // ----------------------------------------------------------------- notes

  Future<int> saveNote(Note note) async {
    final id = await personal.saveNote(note);
    notes = await personal.getNotes();
    notifyListeners();
    return id;
  }

  Future<void> deleteNote(int id) async {
    await personal.deleteNote(id);
    notes = await personal.getNotes();
    notifyListeners();
  }

  Future<void> toggleNotePin(Note note) async {
    await personal.saveNote(note.copyWith(pinned: !note.pinned));
    notes = await personal.getNotes();
    notifyListeners();
  }

  // ---------------------------------------------------------- study sessions

  Future<int> saveStudySession(StudySession session) async {
    final id = await personal.saveStudySession(session);
    studySessions = await personal.getStudySessions();
    notifyListeners();
    return id;
  }

  Future<void> deleteStudySession(int id) async {
    await personal.deleteStudySession(id);
    studySessions = await personal.getStudySessions();
    notifyListeners();
  }

  Future<void> _onTimerComplete(TimerCompletion completion) async {
    await notifications.cancelFocusEnd();
    await saveStudySession(
      StudySession(
        subjectId: completion.subjectId,
        label: completion.mode == StudyTimerMode.custom
            ? 'Custom focus'
            : 'Focus session',
        mode: completion.mode.dbKey,
        minutes: completion.minutes,
        startedAt: completion.startedAt,
        completedAt: completion.completedAt,
      ),
    );
    announce(companion.forStudySession(completion.minutes));
  }

  int studyMinutesOn(DateTime date) {
    return studySessions
        .where((s) => Dates.isSameDay(s.completedAt, date))
        .fold(0, (sum, s) => sum + s.minutes);
  }

  int get todayStudyMinutes => studyMinutesOn(DateTime.now());

  int get weeklyStudyMinutes {
    final start = Dates.startOfWeek(DateTime.now());
    return studySessions
        .where((s) => !s.completedAt.isBefore(start))
        .fold(0, (sum, s) => sum + s.minutes);
  }

  int get monthlyStudyMinutes {
    final start = Dates.startOfMonth(DateTime.now());
    return studySessions
        .where((s) => !s.completedAt.isBefore(start))
        .fold(0, (sum, s) => sum + s.minutes);
  }

  int get studyStreak {
    final days = studySessions
        .where((s) => s.minutes > 0)
        .map((s) => Dates.startOfDay(s.completedAt))
        .toSet();
    if (days.isEmpty) return 0;
    var cursor = Dates.startOfDay(DateTime.now());
    if (!days.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var count = 0;
    while (days.contains(cursor)) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  List<StudyDay> get lastSevenStudyDays {
    final today = Dates.startOfDay(DateTime.now());
    return List.generate(7, (i) {
      final date = today.subtract(Duration(days: 6 - i));
      return StudyDay(date: date, minutes: studyMinutesOn(date));
    });
  }

  List<StudyDay> get lastThirtyFiveStudyDays {
    final today = Dates.startOfDay(DateTime.now());
    return List.generate(35, (i) {
      final date = today.subtract(Duration(days: 34 - i));
      return StudyDay(date: date, minutes: studyMinutesOn(date));
    });
  }

  List<StudyDay> get lastFourWeeks {
    final weekStart = Dates.startOfWeek(DateTime.now());
    return List.generate(4, (i) {
      final start = weekStart.subtract(Duration(days: 21 - i * 7));
      final end = start.add(const Duration(days: 7));
      final minutes = studySessions
          .where(
            (s) =>
                !s.completedAt.isBefore(start) && s.completedAt.isBefore(end),
          )
          .fold(0, (sum, s) => sum + s.minutes);
      return StudyDay(date: start, minutes: minutes);
    });
  }

  List<int> get workloadNextSevenDays {
    final today = Dates.startOfDay(DateTime.now());
    return List.generate(7, (i) {
      final date = today.add(Duration(days: i));
      final tasks = assignments
          .where(
            (a) =>
                !a.isCompleted &&
                Dates.isSameDay(a.dueAt, date) &&
                !a.dueAt.isBefore(DateTime.now()),
          )
          .length;
      final examCount = exams
          .where((e) => Dates.isSameDay(e.examAt, date))
          .length;
      return tasks + examCount;
    });
  }

  // -------------------------------------------------------------- reviewers

  Future<int> saveReviewer(Reviewer reviewer) async {
    final id = await learning.saveReviewer(reviewer);
    reviewers = await learning.getReviewers();
    notifyListeners();
    return id;
  }

  Future<void> deleteReviewer(int id) async {
    await learning.deleteReviewer(id);
    reviewers = await learning.getReviewers();
    questions = await learning.getQuestions();
    quizResults = await learning.getResults();
    notifyListeners();
  }

  List<QuizQuestion> questionsFor(int reviewerId) =>
      questions.where((q) => q.reviewerId == reviewerId).toList()
        ..sort((a, b) => a.position.compareTo(b.position));

  Future<int> saveQuestion(QuizQuestion question) async {
    final id = await learning.saveQuestion(question);
    questions = await learning.getQuestions();
    if (question.reviewerId != 0) {
      await learning.touchReviewer(question.reviewerId);
      reviewers = await learning.getReviewers();
    }
    notifyListeners();
    return id;
  }

  Future<void> deleteQuestion(int id, int reviewerId) async {
    await learning.deleteQuestion(id);
    questions = await learning.getQuestions();
    await learning.touchReviewer(reviewerId);
    reviewers = await learning.getReviewers();
    notifyListeners();
  }

  List<QuizResult> resultsFor(int reviewerId) =>
      quizResults.where((r) => r.reviewerId == reviewerId).toList()
        ..sort((a, b) => b.takenAt.compareTo(a.takenAt));

  double? bestScoreFor(int reviewerId) {
    final results = resultsFor(reviewerId);
    if (results.isEmpty) return null;
    return results.map((r) => r.percentage).reduce((a, b) => math.max(a, b));
  }

  Future<int> saveQuizResult(QuizResult result) async {
    final id = await learning.saveResult(result);
    quizResults = await learning.getResults();
    notifyListeners();
    announce(companion.forQuiz(result.correct, result.total));
    return id;
  }

  Future<void> deleteQuizResult(int id) async {
    await learning.deleteResult(id);
    quizResults = await learning.getResults();
    notifyListeners();
  }

  // -------------------------------------------------------------- reminders

  Future<int> saveReminder(Reminder reminder) async {
    final id = await personal.saveReminder(reminder);
    reminders = await personal.getReminders();
    notifyListeners();
    unawaited(_syncNotifications());
    return id;
  }

  Future<void> deleteReminder(int id) async {
    await personal.deleteReminder(id);
    reminders = await personal.getReminders();
    notifyListeners();
    unawaited(_syncNotifications());
  }

  Future<void> toggleReminder(Reminder reminder) async {
    await personal.saveReminder(reminder.copyWith(enabled: !reminder.enabled));
    reminders = await personal.getReminders();
    notifyListeners();
    unawaited(_syncNotifications());
  }

  // ---------------------------------------------------------------- companion

  CompanionMoment get companionMoment {
    final now = DateTime.now();
    final classes = todaySchedules;
    final next = nextClass;
    return companion.momentFor(
      CompanionInput(
        now: now,
        firstName: firstName,
        subjectCount: subjects.length,
        classesToday: classes.length,
        nextClassSubject: next?.subject.name,
        nextClassStart: next?.start,
        pendingTasks: pendingTasks.length,
        overdueTasks: overdueTasks.length,
        dueToday: dueTodayTasks.length,
        completedToday: completedTodayCount,
        streak: studyStreak,
        weeklyStudyMinutes: weeklyStudyMinutes,
        nextExam: nextExam,
        timerRunning: timer.running,
      ),
    );
  }

  void announce(CompanionMoment moment) {
    _announcementTimer?.cancel();
    announcement.value = moment;
    _announcementTimer = Timer(const Duration(milliseconds: 4200), () {
      announcement.value = null;
    });
  }

  void dismissAnnouncement() {
    _announcementTimer?.cancel();
    announcement.value = null;
  }

  void pokeCompanion() {
    announce(
      companionMoment.mood == CompanionMood.studying
          ? companionMoment
          : companion.rested(),
    );
  }

  // ------------------------------------------------------------------- data

  int get recordCount =>
      subjects.length +
      schedules.length +
      assignments.length +
      exams.length +
      assessments.length +
      notes.length +
      studySessions.length +
      reviewers.length +
      questions.length +
      quizResults.length +
      reminders.length;

  Future<void> importBackup(String jsonText) async {
    await backup.restore(jsonText);
    await _loadEverything();
    notifyListeners();
    unawaited(_syncNotifications());
  }

  Future<void> clearAllData() async {
    await _database.db.transaction((txn) async {
      for (final table in AppDatabase.dataTables.reversed) {
        await txn.delete(table);
      }
    });
    await notifications.cancelFocusEnd();
    await _loadEverything();
    notifyListeners();
    unawaited(_syncNotifications());
  }

  @override
  void dispose() {
    _announcementTimer?.cancel();
    announcement.dispose();
    timer.dispose();
    super.dispose();
  }
}
