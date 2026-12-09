import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../data/models/assignment.dart';
import '../../data/models/exam.dart';
import '../../navigation.dart';
import '../../state/app_state.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/owl.dart';
import '../../widgets/surfaces.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onTab, required this.onQuickAdd});

  final ValueChanged<int> onTab;
  final VoidCallback onQuickAdd;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final now = DateTime.now();
    final moment = state.companionMoment;
    final next = state.nextClass;
    final goal = state.dailyStudyGoal;
    final todayMinutes = state.todayStudyMinutes;
    final progress = goal == 0 ? 0.0 : (todayMinutes / goal).clamp(0.0, 1.0);

    return SafeArea(
      bottom: false,
      child: ScreenBody(
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CapsLabel(Dates.fullDate(now)),
                      const SizedBox(height: 5),
                      Text(
                        '${Dates.greeting(now)},\n${state.firstName}.',
                        style: context.text.displayMedium?.copyWith(
                          fontSize: 30,
                          height: 1.08,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Pressable(
                  onTap: () => onTab(3),
                  borderRadius: BorderRadius.circular(18),
                  semanticLabel: 'Open profile and more',
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [palette.accent, palette.accentDeep],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: palette.accentDeep.withValues(alpha: 0.28),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        state.initials,
                        style: context.text.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            CompanionCard(
              moment: moment,
              compact: true,
              onTap: () => openCompanion(
                context,
                onAction: (action) =>
                    handleCompanionAction(context, action, onTab: onTab),
              ),
              onAction: () =>
                  handleCompanionAction(context, moment.action, onTab: onTab),
            ),
            const SizedBox(height: 14),
            StudiqCard(
              padding: const EdgeInsets.all(16),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  palette.accentSoft.withValues(
                    alpha: palette.isDark ? 0.55 : 0.8,
                  ),
                  palette.surface,
                ],
              ),
              borderColor: palette.accent.withValues(alpha: 0.14),
              child: Row(
                children: [
                  RingProgress(
                    value: progress,
                    size: 96,
                    stroke: 9,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(progress * 100).round()}%',
                          style: context.text.headlineSmall?.copyWith(
                            fontSize: 19,
                          ),
                        ),
                        Text(
                          'of goal',
                          style: context.text.bodySmall?.copyWith(
                            fontSize: 9.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Today’s focus',
                          style: context.text.titleMedium?.copyWith(
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${Dates.minutesLabel(todayMinutes)} of ${Dates.minutesLabel(goal)}',
                          style: context.text.bodySmall?.copyWith(
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: StatBlock(
                                value: '${state.completedTodayCount}',
                                label: 'Done today',
                                icon: Icons.check_circle_rounded,
                                color: palette.success,
                              ),
                            ),
                            Expanded(
                              child: StatBlock(
                                value: '${state.pendingTasks.length}',
                                label: 'Open tasks',
                                icon: Icons.task_alt_rounded,
                                color: palette.accent,
                              ),
                            ),
                            Expanded(
                              child: StatBlock(
                                value: '${state.studyStreak}',
                                label: 'Streak',
                                icon: Icons.local_fire_department_rounded,
                                color: palette.warning,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _Shortcut(
                  icon: Icons.add_task_rounded,
                  label: 'Task',
                  color: palette.accent,
                  onTap: () => openAssignmentForm(context),
                ),
                const SizedBox(width: 8),
                _Shortcut(
                  icon: Icons.timer_rounded,
                  label: 'Focus',
                  color: const Color(0xFFC25B8E),
                  onTap: () => pushStudyTimer(context),
                ),
                const SizedBox(width: 8),
                _Shortcut(
                  icon: Icons.sticky_note_2_rounded,
                  label: 'Note',
                  color: palette.warning,
                  onTap: () => pushNoteEditor(context),
                ),
                const SizedBox(width: 8),
                _Shortcut(
                  icon: Icons.grade_rounded,
                  label: 'Grades',
                  color: palette.success,
                  onTap: () => pushGrades(context),
                ),
              ],
            ),
            SectionHeader(
              title: next != null && Dates.isSameDay(next.start, now)
                  ? 'Up next'
                  : 'Today’s classes',
              subtitle: state.todaySchedules.isEmpty
                  ? 'No classes scheduled today.'
                  : '${state.todaySchedules.length} ${state.todaySchedules.length == 1 ? 'class' : 'classes'} on your timetable.',
              actionLabel: 'Schedule',
              onAction: () => onTab(1),
            ),
            if (next != null)
              _UpNextCard(
                subjectName: next.subject.name,
                subjectColorIndex: next.subject.color,
                time: Dates.timeFromMinutes(next.schedule.startMinutes),
                endTime: Dates.timeFromMinutes(next.schedule.endMinutes),
                room: next.schedule.room.isNotEmpty
                    ? next.schedule.room
                    : next.subject.room,
                countdown: Dates.countdown(next.start),
                isToday: Dates.isSameDay(next.start, now),
                dayLabel: Dates.weekdayLong(next.start.weekday),
                onTap: () => openScheduleForm(context, schedule: next.schedule),
              )
            else if (state.todaySchedules.isEmpty)
              EmptyState(
                icon: Icons.calendar_month_rounded,
                title: 'A clear day',
                message: 'No classes today. Use the space to get ahead, or add your timetable so reminders can help.',
                actionLabel: 'Add a class',
                onAction: () =>
                    openScheduleForm(context, dayOfWeek: now.weekday),
                compact: true,
              ),
            if (state.todaySchedules.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final schedule in state.todaySchedules.take(3))
                ClassRow(
                  schedule: schedule,
                  subject: state.subjectById(schedule.subjectId),
                  onTap: () => openScheduleForm(context, schedule: schedule),
                ),
            ],
            SectionHeader(
              title: 'Tasks',
              subtitle: state.pendingTasks.isEmpty
                  ? 'Nothing pending. Beautifully clear.'
                  : '${state.pendingTasks.length} ${state.pendingTasks.length == 1 ? 'task needs' : 'tasks need'} your attention.',
              actionLabel: 'See all',
              onAction: () => onTab(2),
            ),
            if (state.pendingTasks.isEmpty)
              EmptyState(
                icon: Icons.task_alt_rounded,
                title: 'All caught up',
                message: 'No open tasks right now. Add one when something comes up — Quill will help you keep an eye on it.',
                actionLabel: 'Add a task',
                onAction: () => openAssignmentForm(context),
                compact: true,
              )
            else
              for (final task in state.pendingTasks.take(3))
                TaskTile(
                  assignment: task,
                  subject: state.subjectById(task.subjectId),
                  onTap: () => openAssignmentForm(context, assignment: task),
                  onToggle: () => state.toggleAssignment(task),
                  onMenu: () => _taskMenu(context, state, task),
                ),
            if (state.nextExam != null) ...[
              const SizedBox(height: 6),
              SectionHeader(
                title: 'Next exam',
                subtitle: 'A little preparation goes a long way.',
                actionLabel: 'All exams',
                onAction: () => pushExams(context),
              ),
              _ExamCountdownCard(
                exam: state.nextExam!,
                subjectName:
                    state.subjectById(state.nextExam!.subjectId)?.name ?? '',
                onTap: () => pushExams(context),
              ),
            ],
            SectionHeader(
              title: 'This week',
              subtitle: 'Your focus is adding up.',
              actionLabel: 'Insights',
              onAction: () => pushAnalytics(context),
            ),
            StudiqCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconTile(
                        icon: Icons.insights_rounded,
                        color: palette.accent,
                        size: 34,
                        iconSize: 17,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          '${Dates.minutesLabel(state.weeklyStudyMinutes)} focused',
                          style: context.text.titleMedium?.copyWith(
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      Tag(
                        label: '${state.studyStreak} day streak',
                        color: palette.warning,
                        icon: Icons.local_fire_department_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  MiniBars(
                    values: [
                      for (final day in state.lastSevenStudyDays)
                        day.minutes.toDouble(),
                    ],
                    labels: [
                      for (final day in state.lastSevenStudyDays)
                        Dates.weekdayShort(day.date.weekday).substring(0, 1),
                    ],
                    height: 76,
                    highlightLast: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _taskMenu(
    BuildContext context,
    AppState state,
    Assignment task,
  ) {
    return showActionMenu(
      context,
      title: task.title,
      items: [
        ActionMenuItem(
          label: 'Edit task',
          icon: Icons.edit_rounded,
          onTap: () => openAssignmentForm(context, assignment: task),
        ),
        if (!task.isCompleted)
          ActionMenuItem(
            label: 'Mark complete',
            icon: Icons.check_circle_outline_rounded,
            color: context.palette.success,
            onTap: () => state.toggleAssignment(task),
          ),
        ActionMenuItem(
          label: 'Delete task',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () async {
            final confirmed = await confirmDialog(
              context,
              title: 'Delete this task?',
              message:
                  '“${task.title}” will be removed from your list. This cannot be undone.',
              icon: Icons.delete_outline_rounded,
            );
            if (confirmed) await state.deleteAssignment(task.id!);
          },
        ),
      ],
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Expanded(
      child: Pressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.panel),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: palette.isDark ? 0.18 : 0.11),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 17, color: color),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: context.text.labelMedium?.copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpNextCard extends StatelessWidget {
  const _UpNextCard({
    required this.subjectName,
    required this.subjectColorIndex,
    required this.time,
    required this.endTime,
    required this.room,
    required this.countdown,
    required this.isToday,
    required this.dayLabel,
    required this.onTap,
  });

  final String subjectName;
  final int subjectColorIndex;
  final String time;
  final String endTime;
  final String room;
  final String countdown;
  final bool isToday;
  final String dayLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = subjectColor(subjectColorIndex);
    return StudiqCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      radius: AppRadius.card,
      clip: true,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withValues(alpha: palette.isDark ? 0.28 : 0.16),
              palette.surface,
            ],
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(17),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: const Icon(
                Icons.school_rounded,
                color: Colors.white,
                size: 25,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CapsLabel(
                    isToday ? 'Up next · $countdown' : 'Next · $dayLabel',
                    color: color,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subjectName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleLarge?.copyWith(fontSize: 16),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    ['$time – $endTime', if (room.isNotEmpty) room].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(fontSize: 11.6),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: palette.faint, size: 20),
          ],
        ),
      ),
    );
  }
}

class _ExamCountdownCard extends StatelessWidget {
  const _ExamCountdownCard({
    required this.exam,
    required this.subjectName,
    required this.onTap,
  });

  final Exam exam;
  final String subjectName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final days = Dates.daysBetween(DateTime.now(), exam.examAt);
    return StudiqCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconTile(icon: Icons.flag_rounded, color: palette.danger),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exam.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium?.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        subjectName,
                        Dates.deadline(exam.examAt),
                      ].where((e) => e.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall?.copyWith(fontSize: 11.4),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: palette.dangerSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(
                  days <= 0 ? 'Today' : '${days}d',
                  style: context.text.titleMedium?.copyWith(
                    fontSize: 13,
                    color: palette.danger,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ProgressBar(
                  value: (exam.prepStatus + 1) / 4,
                  color: palette.danger,
                  height: 6,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                prepStatusLabels[exam.prepStatus.clamp(0, 3)],
                style: context.text.labelSmall?.copyWith(
                  fontSize: 9.5,
                  letterSpacing: 0.4,
                  color: palette.muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
