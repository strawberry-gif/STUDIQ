import 'package:flutter/material.dart';

import 'data/models/assessment.dart';
import 'data/models/assignment.dart';
import 'data/models/exam.dart';
import 'data/models/note.dart';
import 'data/models/reminder.dart';
import 'data/models/reviewer.dart';
import 'data/models/schedule.dart';
import 'data/models/subject.dart';
import 'forms/assignment_form.dart';
import 'forms/assessment_form.dart';
import 'forms/exam_form.dart';
import 'forms/question_form.dart';
import 'forms/reminder_form.dart';
import 'forms/reviewer_form.dart';
import 'forms/schedule_form.dart';
import 'forms/subject_form.dart';
import 'screens/analytics/analytics_screen.dart';
import 'screens/companion/companion_sheet.dart';
import 'screens/exams/exams_screen.dart';
import 'screens/grades/grades_screen.dart';
import 'screens/more/backup_screen.dart';
import 'screens/more/reminders_screen.dart';
import 'screens/more/settings_screen.dart';
import 'screens/notes/note_editor_screen.dart';
import 'screens/notes/notes_screen.dart';
import 'screens/reviewers/quiz_runner_screen.dart';
import 'screens/reviewers/reviewer_detail_screen.dart';
import 'screens/reviewers/reviewers_screen.dart';
import 'screens/study/study_timer_screen.dart';
import 'screens/subjects/subject_detail_screen.dart';
import 'screens/subjects/subjects_screen.dart';
import 'services/companion_engine.dart';
import 'widgets/dialogs.dart';

Future<bool> openGradeConfig(BuildContext context) async {
  final result = await showStudiqSheet<bool>(
    context: context,
    builder: (_) => const GradeConfigSheet(),
  );
  if (context.mounted && result == true) {
    showSnack(context, 'Grading preferences saved');
  }
  return result == true;
}

Future<bool> openSubjectForm(BuildContext context, {Subject? subject}) async {
  final result = await showStudiqSheet<bool>(
    context: context,
    builder: (_) => SubjectForm(subject: subject),
  );
  if (context.mounted && result == true) {
    showSnack(context, subject == null ? 'Subject added' : 'Subject updated');
  }
  return result == true;
}

Future<bool> openScheduleForm(
  BuildContext context, {
  int? dayOfWeek,
  Schedule? schedule,
}) async {
  final result = await showStudiqSheet<bool>(
    context: context,
    builder: (_) => ScheduleForm(schedule: schedule, dayOfWeek: dayOfWeek),
  );
  if (context.mounted && result == true) {
    showSnack(context, schedule == null ? 'Class added' : 'Class updated');
  }
  return result == true;
}

Future<bool> openAssignmentForm(
  BuildContext context, {
  Assignment? assignment,
  int? subjectId,
}) async {
  final result = await showStudiqSheet<bool>(
    context: context,
    builder: (_) =>
        AssignmentForm(assignment: assignment, subjectId: subjectId),
  );
  if (context.mounted && result == true) {
    showSnack(context, assignment == null ? 'Task added' : 'Task updated');
  }
  return result == true;
}

Future<bool> openExamForm(
  BuildContext context, {
  Exam? exam,
  int? subjectId,
}) async {
  final result = await showStudiqSheet<bool>(
    context: context,
    builder: (_) => ExamForm(exam: exam, subjectId: subjectId),
  );
  if (context.mounted && result == true) {
    showSnack(context, exam == null ? 'Exam added' : 'Exam updated');
  }
  return result == true;
}

Future<bool> openAssessmentForm(
  BuildContext context, {
  Assessment? assessment,
  int? subjectId,
}) async {
  final result = await showStudiqSheet<bool>(
    context: context,
    builder: (_) =>
        AssessmentForm(assessment: assessment, subjectId: subjectId),
  );
  if (context.mounted && result == true) {
    showSnack(context, assessment == null ? 'Score saved' : 'Score updated');
  }
  return result == true;
}

Future<bool> openReminderForm(
  BuildContext context, {
  Reminder? reminder,
}) async {
  final result = await showStudiqSheet<bool>(
    context: context,
    builder: (_) => ReminderForm(reminder: reminder),
  );
  if (context.mounted && result == true) {
    showSnack(
      context,
      reminder == null ? 'Reminder added' : 'Reminder updated',
    );
  }
  return result == true;
}

Future<bool> openReviewerForm(
  BuildContext context, {
  Reviewer? reviewer,
  int? subjectId,
}) async {
  final result = await showStudiqSheet<bool>(
    context: context,
    builder: (_) => ReviewerForm(reviewer: reviewer, subjectId: subjectId),
  );
  if (context.mounted && result == true) {
    showSnack(
      context,
      reviewer == null ? 'Reviewer created' : 'Reviewer updated',
    );
  }
  return result == true;
}

Future<bool> openQuestionForm(
  BuildContext context, {
  required int reviewerId,
  QuizQuestion? question,
}) async {
  final result = await showStudiqSheet<bool>(
    context: context,
    builder: (_) => QuestionForm(reviewerId: reviewerId, question: question),
  );
  if (context.mounted && result == true) {
    showSnack(
      context,
      question == null ? 'Question added' : 'Question updated',
    );
  }
  return result == true;
}

Future<void> pushSubjects(BuildContext context) {
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const SubjectsScreen()));
}

Future<void> pushSubjectDetail(BuildContext context, Subject subject) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SubjectDetailScreen(subjectId: subject.id!),
    ),
  );
}

Future<void> pushExams(BuildContext context) {
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const ExamsScreen()));
}

Future<void> pushGrades(BuildContext context) {
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const GradesScreen()));
}

Future<void> pushNotes(BuildContext context) {
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const NotesScreen()));
}

Future<void> pushNoteEditor(
  BuildContext context, {
  Note? note,
  int? subjectId,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => NoteEditorScreen(note: note, subjectId: subjectId),
    ),
  );
}

Future<void> pushStudyTimer(BuildContext context) {
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const StudyTimerScreen()));
}

Future<void> pushReviewers(BuildContext context) {
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const ReviewersScreen()));
}

Future<void> pushReviewerDetail(BuildContext context, Reviewer reviewer) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ReviewerDetailScreen(reviewerId: reviewer.id!),
    ),
  );
}

Future<void> pushQuizRunner(BuildContext context, Reviewer reviewer) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => QuizRunnerScreen(reviewerId: reviewer.id!),
    ),
  );
}

Future<void> pushAnalytics(BuildContext context) {
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const AnalyticsScreen()));
}

Future<void> pushSettings(BuildContext context) {
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
}

Future<void> pushReminders(BuildContext context) {
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const RemindersScreen()));
}

Future<void> pushBackup(BuildContext context) {
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const BackupScreen()));
}

Future<void> openCompanion(
  BuildContext context, {
  ValueChanged<CompanionAction>? onAction,
}) {
  return showCompanionSheet(context, onAction: onAction);
}

Future<void> handleQuickAdd(BuildContext context, String key) async {
  switch (key) {
    case 'assignment':
      await openAssignmentForm(context);
    case 'schedule':
      await openScheduleForm(context);
    case 'note':
      await pushNoteEditor(context);
    case 'exam':
      await openExamForm(context);
    case 'subject':
      await openSubjectForm(context);
    case 'study':
      await pushStudyTimer(context);
  }
}

Future<void> handleCompanionAction(
  BuildContext context,
  CompanionAction action, {
  ValueChanged<int>? onTab,
}) async {
  switch (action) {
    case CompanionAction.none:
      break;
    case CompanionAction.tasks:
      if (onTab != null) {
        onTab(2);
      }
      break;
    case CompanionAction.schedule:
      if (onTab != null) {
        onTab(1);
      }
      break;
    case CompanionAction.study:
      await pushStudyTimer(context);
      break;
    case CompanionAction.subjects:
      await pushSubjects(context);
      break;
    case CompanionAction.exams:
      await pushExams(context);
      break;
    case CompanionAction.analytics:
      await pushAnalytics(context);
      break;
  }
}
