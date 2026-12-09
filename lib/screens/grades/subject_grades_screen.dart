import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../data/models/assessment.dart';
import '../../data/models/grade_config.dart';
import '../../navigation.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/surfaces.dart';

class SubjectGradesScreen extends StatelessWidget {
  const SubjectGradesScreen({super.key, required this.subjectId});

  final int subjectId;

  Future<void> _menu(BuildContext context, Assessment assessment) async {
    final state = AppScope.read(context);
    await showActionMenu(
      context,
      title: assessment.title,
      items: [
        ActionMenuItem(
          label: 'Edit score',
          icon: Icons.edit_rounded,
          onTap: () => openAssessmentForm(context, assessment: assessment),
        ),
        ActionMenuItem(
          label: 'Delete score',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () async {
            final confirmed = await confirmDialog(
              context,
              title: 'Delete this score?',
              message:
                  '“${assessment.title}” will be removed and this subject average will update.',
              icon: Icons.delete_outline_rounded,
            );
            if (confirmed) await state.deleteAssessment(assessment.id!);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final subject = state.subjectById(subjectId);
    if (subject == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Atmosphere(
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const EmptyState(
                      icon: Icons.grade_rounded,
                      title: 'Subject not found',
                      message: 'This grade card may have been deleted.',
                    ),
                    const SizedBox(height: 12),
                    SecondaryButton(
                      label: 'Go back',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final assessments = state.assessmentsForSubject(subjectId)
      ..sort((a, b) => a.date.compareTo(b.date));
    final average = state.subjectAverage(subjectId);
    final passing = state.gradeConfig.passingGrade;
    final config = state.gradeConfig;
    final weighted = config.mode == GradeMode.weighted;
    final breakdown = state.gradeCalculator.categoryAverages(assessments);
    final color = subjectColor(subject.color);
    final percentages = assessments.map((a) => a.percentage).toList();
    final best = assessments.isEmpty
        ? null
        : assessments.map((a) => a.percentage).reduce((a, b) => a > b ? a : b);
    final latest = assessments.isEmpty ? null : assessments.last.percentage;
    final passed = average != null && average >= passing;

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
                  title: 'Grade card',
                  eyebrow: subject.name,
                  subtitle: assessments.isEmpty
                      ? 'No scores yet for this subject.'
                      : '${assessments.length} ${assessments.length == 1 ? 'score' : 'scores'} · updated as you record them',
                  onBack: () => Navigator.of(context).pop(),
                  actions: [
                    CircleIconButton(
                      icon: Icons.add_rounded,
                      filled: true,
                      onPressed: () =>
                          openAssessmentForm(context, subjectId: subjectId),
                      tooltip: 'Add score',
                    ),
                  ],
                ),
                StudiqCard(
                  padding: EdgeInsets.zero,
                  clip: true,
                  child: Container(
                    padding: const EdgeInsets.all(18),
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
                    child: Column(
                      children: [
                        Row(
                          children: [
                            RingProgress(
                              value: average == null ? 0 : average / 100,
                              size: 112,
                              stroke: 11,
                              color: average == null
                                  ? palette.faint
                                  : (passed ? palette.success : palette.danger),
                              gradientEnd: average == null
                                  ? palette.faint
                                  : (passed ? palette.success : palette.danger),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    average == null
                                        ? '—'
                                        : average.toStringAsFixed(1),
                                    style: context.text.headlineLarge?.copyWith(
                                      fontSize: 27,
                                    ),
                                  ),
                                  Text(
                                    average == null ? 'no grades' : 'average',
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
                                  CapsLabel(
                                    weighted
                                        ? 'Category weighted'
                                        : 'Simple average',
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    state.gradeCalculator.remark(average),
                                    style: context.text.headlineSmall?.copyWith(
                                      fontSize: 20,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    average == null
                                        ? 'Add a quiz, assignment or exam to begin.'
                                        : passed
                                        ? '${(average - passing).toStringAsFixed(1)} points above the ${passing.round()}% passing mark.'
                                        : '${(passing - average).toStringAsFixed(1)} points below the ${passing.round()}% passing mark.',
                                    style: context.text.bodySmall?.copyWith(
                                      fontSize: 11.4,
                                      height: 1.45,
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      Tag(
                                        label: passed
                                            ? 'Passing'
                                            : (average == null
                                                  ? 'No average'
                                                  : 'Below pass'),
                                        color: average == null
                                            ? palette.muted
                                            : (passed
                                                  ? palette.success
                                                  : palette.danger),
                                      ),
                                      if (subject.code.isNotEmpty)
                                        Tag(label: subject.code, color: color),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (assessments.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          SoftDivider(),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: StatBlock(
                                  value: best == null
                                      ? '—'
                                      : '${best.round()}%',
                                  label: 'Best score',
                                  icon: Icons.emoji_events_outlined,
                                  color: palette.success,
                                ),
                              ),
                              Expanded(
                                child: StatBlock(
                                  value: latest == null
                                      ? '—'
                                      : '${latest.round()}%',
                                  label: 'Most recent',
                                  icon: Icons.schedule_rounded,
                                  color: palette.accent,
                                ),
                              ),
                              Expanded(
                                child: StatBlock(
                                  value: '${assessments.length}',
                                  label: 'Recorded',
                                  icon: Icons.fact_check_outlined,
                                  color: palette.warning,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SectionHeader(
                  title: 'Category breakdown',
                  subtitle: weighted
                      ? 'Each category is weighted by your grading preferences.'
                      : 'Every point counts the same in a simple average.',
                  actionLabel: 'Adjust',
                  onAction: () => openGradeConfig(context),
                ),
                StudiqCard(
                  padding: const EdgeInsets.all(16),
                  child: assessments.isEmpty
                      ? Row(
                          children: [
                            const IconTile(icon: Icons.grade_rounded),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Record your first score for ${subject.name} to build an honest picture.',
                                style: context.text.bodySmall,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            for (final category in AssessmentCategory.values)
                              if (breakdown[category] != null) ...[
                                _CategoryRow(
                                  category: category,
                                  average: breakdown[category]!,
                                  weight: weighted
                                      ? config.weightFor(category)
                                      : null,
                                  count: assessments
                                      .where((a) => a.category == category)
                                      .length,
                                ),
                                const SizedBox(height: 11),
                              ],
                            if (weighted && config.totalWeight != 100)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      size: 15,
                                      color: palette.warning,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Weights total ${config.totalWeight.round()}%. STUDIQ normalises across available categories.',
                                        style: context.text.bodySmall?.copyWith(
                                          fontSize: 10.8,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                ),
                SectionHeader(
                  title: 'Score timeline',
                  subtitle: assessments.length < 2
                      ? 'Add another score to see the trend.'
                      : 'How your percentages have moved over time.',
                ),
                if (assessments.length >= 2)
                  StudiqCard(
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
                    child: GradeLineChart(
                      values: percentages,
                      lowerBound: 0,
                      upperBound: 100,
                      height: 156,
                      labels: [
                        Dates.shortDate(assessments.first.date),
                        Dates.shortDate(assessments.last.date),
                      ],
                    ),
                  )
                else
                  EmptyState(
                    icon: Icons.show_chart_rounded,
                    title: 'Not enough data yet',
                    message: 'Two or more scores reveal a trend line for this subject.',
                    compact: true,
                    actionLabel: 'Add another score',
                    onAction: () =>
                        openAssessmentForm(context, subjectId: subjectId),
                  ),
                SectionHeader(
                  title: 'All scores',
                  subtitle: assessments.isEmpty
                      ? 'Your score history will collect here.'
                      : 'Tap a score to edit it.',
                  actionLabel: 'Add score',
                  onAction: () =>
                      openAssessmentForm(context, subjectId: subjectId),
                ),
                if (assessments.isEmpty)
                  EmptyState(
                    icon: Icons.grade_rounded,
                    title: 'No scores yet',
                    message: 'Quizzes, assignments, exams and projects all live here.',
                    actionLabel: 'Add the first score',
                    onAction: () =>
                        openAssessmentForm(context, subjectId: subjectId),
                  )
                else
                  for (final assessment in assessments.reversed)
                    StudiqCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(13, 12, 8, 12),
                      radius: AppRadius.panel,
                      onTap: () => openAssessmentForm(
                        context,
                        subjectId: subjectId,
                        assessment: assessment,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: _scoreColor(
                                context,
                                assessment.percentage,
                              ).withValues(alpha: palette.isDark ? 0.18 : 0.11),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Center(
                              child: Text(
                                assessment.percentage.round().toString(),
                                style: context.text.titleMedium?.copyWith(
                                  fontSize: 14,
                                  color: _scoreColor(
                                    context,
                                    assessment.percentage,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  assessment.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.titleMedium?.copyWith(
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    assessment.category.label,
                                    Dates.compactDate(assessment.date),
                                  ].join(' · '),
                                  style: context.text.bodySmall?.copyWith(
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${_trim(assessment.score)}/${_trim(assessment.maxScore)}',
                            style: context.text.labelMedium?.copyWith(
                              fontSize: 11,
                              color: palette.muted,
                            ),
                          ),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _menu(context, assessment),
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                Icons.more_vert_rounded,
                                size: 17,
                                color: palette.faint,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                const SizedBox(height: 10),
                PremiumBanner(
                  title: 'How this average is built',
                  message: weighted
                      ? 'Quizzes ${config.quizWeight.round()}% · Assignments ${config.assignmentWeight.round()}% · Exams ${config.examWeight.round()}% · Projects ${config.projectWeight.round()}% · Other ${config.otherWeight.round()}%.'
                      : 'Total points earned divided by total points possible. Change this anytime in grading preferences.',
                  icon: Icons.functions_rounded,
                  color: color,
                  actionLabel: 'Grading preferences',
                  onAction: () => openGradeConfig(context),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _scoreColor(BuildContext context, double percentage) {
    final palette = context.palette;
    final passing = AppScope.read(context).gradeConfig.passingGrade;
    if (percentage >= passing) return palette.success;
    return palette.danger;
  }

  String _trim(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.average,
    required this.count,
    this.weight,
  });

  final AssessmentCategory category;
  final double average;
  final int count;
  final double? weight;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      children: [
        Row(
          children: [
            SizedBox(
              width: 92,
              child: Text(
                category.label,
                style: context.text.bodySmall?.copyWith(
                  fontSize: 11.6,
                  color: palette.ink,
                ),
              ),
            ),
            Expanded(
              child: ProgressBar(
                value: (average / 100).clamp(0.0, 1.0),
                height: 6,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 38,
              child: Text(
                '${average.round()}%',
                textAlign: TextAlign.right,
                style: context.text.labelMedium?.copyWith(fontSize: 10.6),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const SizedBox(width: 92),
            Text(
              '$count ${count == 1 ? 'score' : 'scores'}',
              style: context.text.bodySmall?.copyWith(fontSize: 9.8),
            ),
            const Spacer(),
            if (weight != null)
              Text(
                '${weight!.round()}% weight',
                style: context.text.bodySmall?.copyWith(fontSize: 9.8),
              ),
          ],
        ),
      ],
    );
  }
}
