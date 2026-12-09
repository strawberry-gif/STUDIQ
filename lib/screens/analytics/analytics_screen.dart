import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../navigation.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/surfaces.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final lastSeven = state.lastSevenStudyDays;
    final lastFourWeeks = state.lastFourWeeks;
    final workload = state.workloadNextSevenDays;
    final timeline = state.gradeTimeline;
    final gradeValues = timeline.map((a) => a.percentage).toList();
    final recentGrades = gradeValues.length > 12
        ? gradeValues.sublist(gradeValues.length - 12)
        : gradeValues;
    final overall = state.overallAverage;
    final goal = state.dailyStudyGoal;
    final today = state.todayStudyMinutes;
    final taskRate = state.taskCompletionRate;
    final totalStudy = state.studySessions.fold<int>(
      0,
      (sum, session) => sum + session.minutes,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Atmosphere(
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ScreenHeader(
                  title: 'Insights',
                  eyebrow: 'Your patterns',
                  subtitle: 'Everything here is calculated from your own activity on this device.',
                  onBack: () => Navigator.of(context).pop(),
                  actions: [
                    CircleIconButton(
                      icon: Icons.settings_rounded,
                      onPressed: () => pushSettings(context),
                      tooltip: 'Settings',
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: _MetricCard(
                        icon: Icons.today_rounded,
                        value: Dates.minutesLabel(today),
                        label: 'Today',
                        color: palette.accent,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: _MetricCard(
                        icon: Icons.date_range_rounded,
                        value: Dates.minutesLabel(state.weeklyStudyMinutes),
                        label: 'This week',
                        color: palette.success,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: _MetricCard(
                        icon: Icons.local_fire_department_rounded,
                        value: '${state.studyStreak}',
                        label: 'Day streak',
                        color: palette.warning,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                StudiqCard(
                  padding: const EdgeInsets.all(17),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          RingProgress(
                            value: goal == 0 ? 0 : today / goal,
                            size: 92,
                            stroke: 9,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${goal == 0 ? 0 : ((today / goal) * 100).clamp(0, 999).round()}%',
                                  style: context.text.headlineSmall?.copyWith(
                                    fontSize: 20,
                                  ),
                                ),
                                Text(
                                  'of goal',
                                  style: context.text.bodySmall?.copyWith(
                                    fontSize: 8.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CapsLabel('Daily focus'),
                                const SizedBox(height: 4),
                                Text(
                                  today >= goal && goal > 0
                                      ? 'Goal reached. Lovely.'
                                      : '${Dates.minutesLabel((goal - today).clamp(0, goal))} to go',
                                  style: context.text.headlineSmall?.copyWith(
                                    fontSize: 18,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${Dates.minutesLabel(today)} focused of a ${Dates.minutesLabel(goal)} goal.',
                                  style: context.text.bodySmall?.copyWith(
                                    fontSize: 11.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SoftDivider(),
                      const SizedBox(height: 13),
                      Row(
                        children: [
                          Expanded(
                            child: StatBlock(
                              value: Dates.hoursLabel(totalStudy),
                              label: 'Total focus',
                              icon: Icons.timelapse_rounded,
                            ),
                          ),
                          Expanded(
                            child: StatBlock(
                              value: '${state.studySessions.length}',
                              label: 'Sessions',
                              icon: Icons.timer_rounded,
                              color: palette.accent,
                            ),
                          ),
                          Expanded(
                            child: StatBlock(
                              value: '${(taskRate * 100).round()}%',
                              label: 'Tasks done',
                              icon: Icons.task_alt_rounded,
                              color: palette.success,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SectionHeader(
                  title: 'Study rhythm',
                  subtitle: 'Minutes focused across the last seven days.',
                ),
                StudiqCard(
                  padding: const EdgeInsets.fromLTRB(15, 16, 15, 13),
                  child: state.studySessions.isEmpty
                      ? const EmptyState(
                          icon: Icons.bar_chart_rounded,
                          title: 'No focus sessions yet',
                          message: 'Finish a session in Focus and your weekly rhythm will appear here.',
                          compact: true,
                        )
                      : Column(
                          children: [
                            MiniBars(
                              values: lastSeven
                                  .map((d) => d.minutes.toDouble())
                                  .toList(),
                              labels: lastSeven
                                  .map(
                                    (d) => Dates.weekdayShort(d.date.weekday),
                                  )
                                  .toList(),
                              height: 112,
                              showValues: true,
                              suffix: 'm',
                              highlightLast: true,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Text(
                                  'Best day ',
                                  style: context.text.bodySmall?.copyWith(
                                    fontSize: 10.8,
                                  ),
                                ),
                                Text(
                                  Dates.minutesLabel(
                                    lastSeven
                                        .map((d) => d.minutes)
                                        .reduce((a, b) => a > b ? a : b),
                                  ),
                                  style: context.text.labelMedium?.copyWith(
                                    fontSize: 10.8,
                                    color: palette.accent,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  'This week ',
                                  style: context.text.bodySmall?.copyWith(
                                    fontSize: 10.8,
                                  ),
                                ),
                                Text(
                                  Dates.minutesLabel(state.weeklyStudyMinutes),
                                  style: context.text.labelMedium?.copyWith(
                                    fontSize: 10.8,
                                    color: palette.success,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
                SectionHeader(
                  title: 'Consistency',
                  subtitle: 'The last 35 days at a glance.',
                ),
                StudiqCard(
                  padding: const EdgeInsets.all(15),
                  child: StudyHeatmap(days: state.lastThirtyFiveStudyDays),
                ),
                SectionHeader(
                  title: 'Four-week trend',
                  subtitle: 'Weekly focus totals, oldest to newest.',
                ),
                StudiqCard(
                  padding: const EdgeInsets.fromLTRB(15, 16, 15, 13),
                  child: MiniBars(
                    values: lastFourWeeks
                        .map((d) => d.minutes.toDouble())
                        .toList(),
                    labels: [
                      for (var i = 0; i < lastFourWeeks.length; i++)
                        i == lastFourWeeks.length - 1
                            ? 'This week'
                            : Dates.shortDate(lastFourWeeks[i].date),
                    ],
                    height: 94,
                    showValues: true,
                    suffix: 'm',
                    highlightLast: true,
                  ),
                ),
                SectionHeader(
                  title: 'Grade trend',
                  subtitle: recentGrades.isEmpty
                      ? 'No scores recorded yet.'
                      : 'Percentages across your most recent scores.',
                  actionLabel: 'Grades',
                  onAction: () => pushGrades(context),
                ),
                if (recentGrades.isEmpty)
                  EmptyState(
                    icon: Icons.grade_rounded,
                    title: 'No grades to chart',
                    message: 'Add scores to subjects and your academic trend will build itself.',
                    actionLabel: 'Open grades',
                    onAction: () => pushGrades(context),
                    compact: true,
                  )
                else
                  StudiqCard(
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: StatBlock(
                                value: overall == null
                                    ? '—'
                                    : '${overall.toStringAsFixed(1)}%',
                                label: 'Overall average',
                                icon: Icons.school_rounded,
                              ),
                            ),
                            Tag(
                              label: state.gradeCalculator.remark(overall),
                              color:
                                  overall != null &&
                                      overall >= state.gradeConfig.passingGrade
                                  ? palette.success
                                  : palette.warning,
                            ),
                          ],
                        ),
                        const SizedBox(height: 13),
                        GradeLineChart(
                          values: recentGrades,
                          lowerBound: 0,
                          upperBound: 100,
                          height: 150,
                        ),
                      ],
                    ),
                  ),
                SectionHeader(
                  title: 'Workload ahead',
                  subtitle: 'Tasks and exams due over the next seven days.',
                ),
                StudiqCard(
                  padding: const EdgeInsets.fromLTRB(15, 16, 15, 13),
                  child: Column(
                    children: [
                      MiniBars(
                        values: workload
                            .map((value) => value.toDouble())
                            .toList(),
                        labels: [
                          for (var i = 0; i < 7; i++)
                            Dates.weekdayShort(
                              Dates.startOfDay(DateTime.now())
                                  .add(Duration(days: i))
                                  .weekday,
                            ),
                        ],
                        height: 78,
                        color: workload.every((value) => value == 0)
                            ? palette.faint
                            : palette.warning,
                        highlightLast: false,
                        showValues: true,
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 14,
                            color: palette.muted,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              workload.every((value) => value == 0)
                                  ? 'Nothing due. Protect this quiet space.'
                                  : '${workload.fold<int>(0, (a, b) => a + b)} commitments need attention this week.',
                              style: context.text.bodySmall?.copyWith(
                                fontSize: 10.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SectionHeader(
                  title: 'Subject performance',
                  subtitle: state.subjects.isEmpty
                      ? 'Add subjects to compare averages.'
                      : 'Average and focus time by subject.',
                ),
                if (state.subjects.isEmpty)
                  EmptyState(
                    icon: Icons.menu_book_rounded,
                    title: 'No subjects yet',
                    message: 'Create a subject to unlock grade and focus comparisons.',
                    actionLabel: 'Add subject',
                    onAction: () => openSubjectForm(context),
                    compact: true,
                  )
                else
                  for (final subject in state.subjects)
                    _SubjectPerformance(
                      name: subject.name,
                      color: subjectColor(subject.color),
                      average: state.subjectAverage(subject.id!),
                      minutes: state.studySessions
                          .where((s) => s.subjectId == subject.id)
                          .fold<int>(
                            0,
                            (sum, session) => sum + session.minutes,
                          ),
                      passing: state.gradeConfig.passingGrade,
                    ),
                if (state.reviewers.isNotEmpty) ...[
                  SectionHeader(
                    title: 'Reviewer confidence',
                    subtitle: 'Your best score in each deck.',
                    actionLabel: 'Reviewers',
                    onAction: () => pushReviewers(context),
                  ),
                  for (final reviewer in state.reviewers)
                    _ReviewerConfidence(
                      title: reviewer.title,
                      best: state.bestScoreFor(reviewer.id!),
                      attempts: state.resultsFor(reviewer.id!).length,
                    ),
                ],
                const SizedBox(height: 10),
                PremiumBanner(
                  title: 'Patterns, not pressure',
                  message: 'Insights are meant to help you notice what works. A rest day does not erase progress.',
                  icon: Icons.spa_rounded,
                  color: palette.success,
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return StudiqCard(
      padding: const EdgeInsets.all(13),
      radius: AppRadius.panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: context.isDark ? 0.18 : 0.11),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.headlineSmall?.copyWith(fontSize: 18),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall?.copyWith(fontSize: 10.2),
          ),
        ],
      ),
    );
  }
}

class _SubjectPerformance extends StatelessWidget {
  const _SubjectPerformance({
    required this.name,
    required this.color,
    required this.average,
    required this.minutes,
    required this.passing,
  });

  final String name;
  final Color color;
  final double? average;
  final int minutes;
  final double passing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tone = average == null
        ? palette.faint
        : average! >= passing
        ? palette.success
        : palette.danger;
    return StudiqCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      radius: AppRadius.panel,
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 30,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium?.copyWith(fontSize: 13),
                ),
              ),
              if (minutes > 0) ...[
                Icon(Icons.timer_outlined, size: 12, color: palette.faint),
                const SizedBox(width: 3),
                Text(
                  Dates.minutesLabel(minutes),
                  style: context.text.bodySmall?.copyWith(fontSize: 10),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                average == null ? '—' : '${average!.round()}%',
                style: context.text.titleMedium?.copyWith(
                  fontSize: 12.5,
                  color: tone,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ProgressBar(
            value: average == null ? 0 : (average! / 100).clamp(0.0, 1.0),
            color: tone,
            height: 4,
            animate: false,
          ),
        ],
      ),
    );
  }
}

class _ReviewerConfidence extends StatelessWidget {
  const _ReviewerConfidence({
    required this.title,
    required this.best,
    required this.attempts,
  });

  final String title;
  final double? best;
  final int attempts;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tone = best == null
        ? palette.faint
        : best! >= 75
        ? palette.success
        : palette.warning;
    return StudiqCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      radius: AppRadius.panel,
      child: Row(
        children: [
          IconTile(icon: Icons.style_rounded, color: tone),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium?.copyWith(fontSize: 12.8),
                ),
                Text(
                  attempts == 0
                      ? 'Not attempted'
                      : '$attempts ${attempts == 1 ? 'attempt' : 'attempts'}',
                  style: context.text.bodySmall?.copyWith(fontSize: 10),
                ),
              ],
            ),
          ),
          Text(
            best == null ? '—' : '${best!.round()}%',
            style: context.text.titleMedium?.copyWith(
              fontSize: 13,
              color: tone,
            ),
          ),
        ],
      ),
    );
  }
}
