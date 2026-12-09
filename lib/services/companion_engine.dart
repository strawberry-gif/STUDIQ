import '../core/utils.dart';
import '../data/models/assignment.dart';
import '../data/models/exam.dart';

enum CompanionMood {
  idle,
  greeting,
  happy,
  thinking,
  encouraging,
  celebrating,
  reminding,
  studying,
  resting,
}

extension CompanionMoodX on CompanionMood {
  String get label => switch (this) {
    CompanionMood.idle => 'Calm and ready',
    CompanionMood.greeting => 'Happy to see you',
    CompanionMood.happy => 'Cheering you on',
    CompanionMood.thinking => 'Thinking it through',
    CompanionMood.encouraging => 'In your corner',
    CompanionMood.celebrating => 'Celebrating you',
    CompanionMood.reminding => 'Keeping watch',
    CompanionMood.studying => 'Focusing with you',
    CompanionMood.resting => 'Resting',
  };
}

enum CompanionAction {
  none,
  tasks,
  schedule,
  subjects,
  exams,
  study,
  analytics,
}

class CompanionMoment {
  const CompanionMoment({
    required this.mood,
    required this.message,
    this.actionLabel,
    this.action = CompanionAction.none,
  });

  final CompanionMood mood;
  final String message;
  final String? actionLabel;
  final CompanionAction action;
}

class CompanionInput {
  const CompanionInput({
    required this.now,
    required this.firstName,
    required this.subjectCount,
    required this.classesToday,
    required this.nextClassSubject,
    required this.nextClassStart,
    required this.pendingTasks,
    required this.overdueTasks,
    required this.dueToday,
    required this.completedToday,
    required this.streak,
    required this.weeklyStudyMinutes,
    required this.nextExam,
    required this.timerRunning,
  });

  final DateTime now;
  final String firstName;
  final int subjectCount;
  final int classesToday;
  final String? nextClassSubject;
  final DateTime? nextClassStart;
  final int pendingTasks;
  final int overdueTasks;
  final int dueToday;
  final int completedToday;
  final int streak;
  final int weeklyStudyMinutes;
  final Exam? nextExam;
  final bool timerRunning;
}

class CompanionEngine {
  const CompanionEngine();

  CompanionMoment momentFor(CompanionInput input) {
    final now = input.now;
    final firstName = input.firstName;

    if (input.timerRunning) {
      return CompanionMoment(
        mood: CompanionMood.studying,
        message:
            'I’m right here with you, $firstName. One page, one problem, one minute at a time.',
        actionLabel: 'Open focus',
        action: CompanionAction.study,
      );
    }

    if (now.hour >= 23 || now.hour < 5) {
      return CompanionMoment(
        mood: CompanionMood.resting,
        message: 'The night is quiet. Rest is part of the work too — tomorrow will be lighter after it.',
        actionLabel: 'Plan tomorrow',
        action: CompanionAction.tasks,
      );
    }

    if (input.subjectCount == 0) {
      return CompanionMoment(
        mood: CompanionMood.encouraging,
        message:
            'Your academic HQ is a blank canvas, $firstName. Add your first subject and I’ll help you shape the semester.',
        actionLabel: 'Add a subject',
        action: CompanionAction.subjects,
      );
    }

    if (input.overdueTasks > 0) {
      final n = input.overdueTasks;
      return CompanionMoment(
        mood: CompanionMood.reminding,
        message:
            '$n ${plural(n, 'task is', 'tasks are')} past due. Pick the smallest one and give it ten honest minutes — momentum loves a small start.',
        actionLabel: 'Review overdue',
        action: CompanionAction.tasks,
      );
    }

    if (input.nextExam != null) {
      final days = Dates.daysBetween(now, input.nextExam!.examAt);
      if (days <= 7 && !input.nextExam!.examAt.isBefore(now)) {
        return CompanionMoment(
          mood: CompanionMood.thinking,
          message:
              '${input.nextExam!.title} is ${days <= 0 ? 'today' : 'in $days ${plural(days, 'day')}'}. A calm 25-minute review today beats a frantic hour tomorrow.',
          actionLabel: 'See exam plan',
          action: CompanionAction.exams,
        );
      }
    }

    if (input.dueToday > 0) {
      final n = input.dueToday;
      return CompanionMoment(
        mood: CompanionMood.reminding,
        message:
            '$n ${plural(n, 'task is', 'tasks are')} due today. Start with the one you’re avoiding — it’s usually smaller than it looks.',
        actionLabel: 'Open tasks',
        action: CompanionAction.tasks,
      );
    }

    if (input.pendingTasks >= 8) {
      return CompanionMoment(
        mood: CompanionMood.encouraging,
        message:
            '${input.pendingTasks} open tasks is a lot to hold in your head. Choose three for today and let the rest wait their turn.',
        actionLabel: 'Prioritize',
        action: CompanionAction.tasks,
      );
    }

    if (input.completedToday > 0) {
      final n = input.completedToday;
      return CompanionMoment(
        mood: CompanionMood.celebrating,
        message:
            '${n == 1 ? 'One task' : '$n tasks'} done today. I saw that — and it counts. Keep the streak warm.',
        actionLabel: 'See progress',
        action: CompanionAction.analytics,
      );
    }

    if (input.classesToday > 0 && input.nextClassSubject != null) {
      return CompanionMoment(
        mood: CompanionMood.greeting,
        message:
            '${input.nextClassSubject} is next${input.nextClassStart != null ? ' at ${Dates.time(input.nextClassStart!)}' : ''}. Water, notebook, and you — that’s enough to begin.',
        actionLabel: 'Today’s schedule',
        action: CompanionAction.schedule,
      );
    }

    if (input.streak >= 3) {
      return CompanionMoment(
        mood: CompanionMood.happy,
        message:
            'A ${input.streak}-day study streak, $firstName. Quiet consistency is quietly powerful.',
        actionLabel: 'View insights',
        action: CompanionAction.analytics,
      );
    }

    if (input.weeklyStudyMinutes > 0) {
      return CompanionMoment(
        mood: CompanionMood.happy,
        message:
            '${Dates.hoursLabel(input.weeklyStudyMinutes)} of focus this week. Small sessions are adding up beautifully.',
        actionLabel: 'Start a session',
        action: CompanionAction.study,
      );
    }

    return CompanionMoment(
      mood: CompanionMood.greeting,
      message: _greetingMessage(now, firstName),
      actionLabel: input.classesToday > 0 ? 'Today’s schedule' : 'Plan my day',
      action: input.classesToday > 0
          ? CompanionAction.schedule
          : CompanionAction.tasks,
    );
  }

  String _greetingMessage(DateTime now, String name) {
    if (now.hour < 12) {
      return 'Morning, $name. What’s the one thing that would make today feel lighter?';
    }
    if (now.hour < 17) {
      return 'Afternoon check-in, $name. A short focus session now can clear the whole evening.';
    }
    return 'Evening, $name. Let’s close the day with a little order, not a lot of pressure.';
  }

  CompanionMoment forTaskCompleted(int remainingTasks) => CompanionMoment(
    mood: CompanionMood.celebrating,
    message: remainingTasks == 0
        ? 'That was the last one. Your list is clear — go enjoy the space you made.'
        : 'Done and dusted. ${remainingTasks == 1 ? 'One more task' : '$remainingTasks more tasks'} on the list, but this one is officially behind you.',
  );

  CompanionMoment forStudySession(int minutes) => CompanionMoment(
    mood: CompanionMood.encouraging,
    message:
        '${Dates.minutesLabel(minutes)} of focus completed. I’m proud of the showing up — that’s the part that builds everything.',
  );

  CompanionMoment forQuiz(int correct, int total) {
    final ratio = total == 0 ? 0.0 : correct / total;
    if (ratio >= 0.8) {
      return CompanionMoment(
        mood: CompanionMood.celebrating,
        message:
            '$correct out of $total. That knowledge is sticking — give it one more pass tomorrow to keep it.',
      );
    }
    if (ratio >= 0.5) {
      return CompanionMoment(
        mood: CompanionMood.encouraging,
        message:
            '$correct out of $total is real progress. Review the misses while they’re fresh, then try again.',
      );
    }
    return CompanionMoment(
      mood: CompanionMood.thinking,
      message:
          '$correct out of $total today — that’s information, not a verdict. Let’s review the answers and close the gap.',
    );
  }

  CompanionMoment forTaskCompletion() => const CompanionMoment(
    mood: CompanionMood.celebrating,
    message: 'That’s one less thing on your mind. Well done.',
  );

  CompanionMoment rested() => const CompanionMoment(
    mood: CompanionMood.happy,
    message: 'I’m here whenever you’re ready. No rush, no judgment — just a calm place to start.',
  );
}

bool isTaskDueToday(Assignment assignment, DateTime now) =>
    !assignment.isCompleted && Dates.isSameDay(assignment.dueAt, now);
