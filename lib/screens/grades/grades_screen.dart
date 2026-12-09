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
import 'subject_grades_screen.dart';

class GradesScreen extends StatelessWidget {
  const GradesScreen({super.key});

  Future<void> _openConfig(BuildContext context) async {
    final result = await showStudiqSheet<bool>(
      context: context,
      builder: (_) => const GradeConfigSheet(),
    );
    if (context.mounted && result == true) {
      showSnack(context, 'Grading preferences saved');
    }
  }

  Future<void> _assessmentMenu(
    BuildContext context,
    Assessment assessment,
  ) async {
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
                  '“${assessment.title}” will be removed and your averages will update.',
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
    final config = state.gradeConfig;
    final overall = state.overallAverage;
    final passing = config.passingGrade;
    final recent = state.gradeTimeline.reversed.take(8).toList();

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
                  title: 'Grades',
                  eyebrow: config.mode.label,
                  subtitle:
                      'Passing mark ${passing.round()}% · ${config.mode == GradeMode.weighted ? 'weighted by category' : 'simple average'}',
                  onBack: () => Navigator.of(context).pop(),
                  actions: [
                    CircleIconButton(
                      icon: Icons.tune_rounded,
                      onPressed: () => _openConfig(context),
                      tooltip: 'Grading settings',
                    ),
                    CircleIconButton(
                      icon: Icons.add_rounded,
                      filled: true,
                      onPressed: () => openAssessmentForm(context),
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
                          palette.accentSoft.withValues(
                            alpha: palette.isDark ? 0.55 : 0.8,
                          ),
                          palette.surface,
                        ],
                      ),
                    ),
                    child: Row(
                      children: [
                        RingProgress(
                          value: overall == null ? 0 : overall / 100,
                          size: 112,
                          stroke: 11,
                          color: overall != null && overall < passing
                              ? palette.danger
                              : palette.accent,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                overall == null
                                    ? '—'
                                    : overall.toStringAsFixed(1),
                                style: context.text.headlineLarge?.copyWith(
                                  fontSize: 27,
                                ),
                              ),
                              Text(
                                overall == null ? 'no grades' : 'average',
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
                              CapsLabel('Overall average'),
                              const SizedBox(height: 5),
                              Text(
                                state.gradeCalculator.remark(overall),
                                style: context.text.headlineSmall?.copyWith(
                                  fontSize: 19,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                overall == null
                                    ? 'Add your first score to see your standing.'
                                    : overall >= passing
                                    ? 'You are ${(overall - passing).clamp(0, 100).toStringAsFixed(1)} points above your passing mark.'
                                    : '${(passing - overall).toStringAsFixed(1)} points below your passing mark.',
                                style: context.text.bodySmall?.copyWith(
                                  fontSize: 11.4,
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  Tag(
                                    label: plural(
                                      state.assessments.length,
                                      'score',
                                    ),
                                    color: palette.accent,
                                  ),
                                  Tag(
                                    label: plural(
                                      state.subjects.length,
                                      'subject',
                                    ),
                                    color: palette.success,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SectionHeader(
                  title: 'By subject',
                  subtitle: 'Tap a subject for its full grade card.',
                  actionLabel: 'Add score',
                  onAction: () => openAssessmentForm(context),
                ),
                if (state.subjects.isEmpty)
                  EmptyState(
                    icon: Icons.menu_book_rounded,
                    title: 'No subjects yet',
                    message: 'Grades belong to subjects. Add a subject first, then record scores as they come.',
                    actionLabel: 'Add subject',
                    onAction: () => openSubjectForm(context),
                  )
                else
                  for (final subject in state.subjects)
                    _SubjectGradeRow(
                      name: subject.name,
                      color: subjectColor(subject.color),
                      average: state.subjectAverage(subject.id!),
                      passing: passing,
                      count: state.assessmentsForSubject(subject.id!).length,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              SubjectGradesScreen(subjectId: subject.id!),
                        ),
                      ),
                    ),
                if (recent.isNotEmpty) ...[
                  SectionHeader(
                    title: 'Recent scores',
                    subtitle: 'The newest entries across all subjects.',
                  ),
                  for (final assessment in recent)
                    StudiqCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(13, 12, 8, 12),
                      radius: AppRadius.panel,
                      onTap: () =>
                          openAssessmentForm(context, assessment: assessment),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: palette.accentSoft,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Center(
                              child: Text(
                                '${assessment.percentage.round()}',
                                style: context.text.titleMedium?.copyWith(
                                  fontSize: 14,
                                  color: palette.accent,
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
                                    state
                                            .subjectById(assessment.subjectId)
                                            ?.name ??
                                        'Subject',
                                    Dates.compactDate(assessment.date),
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.bodySmall?.copyWith(
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${_trim(assessment.score)}/${_trim(assessment.maxScore)}',
                            style: context.text.labelMedium?.copyWith(
                              fontSize: 11,
                              color: palette.muted,
                            ),
                          ),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _assessmentMenu(context, assessment),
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
                ],
                if (state.assessments.isEmpty)
                  EmptyState(
                    icon: Icons.grade_rounded,
                    title: 'No scores yet',
                    message: 'Record quizzes, assignments, exams and projects. STUDIQ does the averaging for you.',
                    actionLabel: 'Add your first score',
                    onAction: () => openAssessmentForm(context),
                  ),
                const SizedBox(height: 12),
                PremiumBanner(
                  title: 'Averages you can trust',
                  message: config.mode == GradeMode.weighted
                      ? 'Quiz ${config.quizWeight.round()}% · Assignment ${config.assignmentWeight.round()}% · Exam ${config.examWeight.round()}% · Project ${config.projectWeight.round()}% · Other ${config.otherWeight.round()}%. Categories with no scores are skipped and the rest are normalised.'
                      : 'Every score is combined by total points earned over total points possible — simple and transparent.',
                  icon: Icons.functions_rounded,
                  actionLabel: 'Adjust calculation',
                  onAction: () => _openConfig(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _trim(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}

class _SubjectGradeRow extends StatelessWidget {
  const _SubjectGradeRow({
    required this.name,
    required this.color,
    required this.average,
    required this.passing,
    required this.count,
    required this.onTap,
  });

  final String name;
  final Color color;
  final double? average;
  final double passing;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tone = average == null
        ? palette.faint
        : (average! >= passing ? palette.success : palette.danger);
    return StudiqCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      radius: AppRadius.panel,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 8,
            height: 38,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleMedium?.copyWith(
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    Text(
                      average == null ? '—' : '${average!.round()}%',
                      style: context.text.titleMedium?.copyWith(
                        fontSize: 13,
                        color: tone,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ProgressBar(
                  value: average == null ? 0 : average! / 100,
                  color: tone,
                  height: 5,
                ),
                const SizedBox(height: 5),
                Text(
                  count == 0
                      ? 'No scores recorded'
                      : '$count ${count == 1 ? 'score' : 'scores'} · ${average == null ? '—' : 'passing ${passing.round()}%'}',
                  style: context.text.bodySmall?.copyWith(fontSize: 10.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, size: 18, color: palette.faint),
        ],
      ),
    );
  }
}

class GradeConfigSheet extends StatefulWidget {
  const GradeConfigSheet({super.key});

  @override
  State<GradeConfigSheet> createState() => _GradeConfigSheetState();
}

class _GradeConfigSheetState extends State<GradeConfigSheet> {
  late GradeConfig _config;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _config = AppScope.read(context).gradeConfig;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final state = AppScope.read(context);
    try {
      await state.saveGradeConfig(_config);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(
          context,
          'Could not save grading settings.',
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final weighted = _config.mode == GradeMode.weighted;
    return SheetBody(
      footer: SheetActions(
        onCancel: () => Navigator.of(context).pop(),
        onSubmit: _save,
        submitLabel: 'Save preferences',
        loading: _saving,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(
            title: 'Grading preferences',
            subtitle: 'Shape the maths behind your averages.',
            icon: Icons.tune_rounded,
            onClose: () => Navigator.of(context).pop(),
          ),
          const SizedBox(height: 18),
          ToggleSegment<GradeMode>(
            values: GradeMode.values,
            selected: _config.mode,
            labelBuilder: (value) => value.label,
            onChanged: (value) =>
                setState(() => _config = _config.copyWith(mode: value)),
          ),
          const SizedBox(height: 18),
          if (weighted) ...[
            Row(
              children: [
                const Expanded(child: CapsLabel('Category weights')),
                Text(
                  '${_config.totalWeight.round()}% total',
                  style: context.text.labelMedium?.copyWith(
                    fontSize: 11,
                    color: _config.totalWeight == 100
                        ? palette.success
                        : palette.warning,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _WeightSlider(
              label: 'Quizzes',
              value: _config.quizWeight,
              onChanged: (value) =>
                  setState(() => _config = _config.copyWith(quizWeight: value)),
            ),
            _WeightSlider(
              label: 'Assignments',
              value: _config.assignmentWeight,
              onChanged: (value) => setState(
                () => _config = _config.copyWith(assignmentWeight: value),
              ),
            ),
            _WeightSlider(
              label: 'Exams',
              value: _config.examWeight,
              onChanged: (value) =>
                  setState(() => _config = _config.copyWith(examWeight: value)),
            ),
            _WeightSlider(
              label: 'Projects',
              value: _config.projectWeight,
              onChanged: (value) => setState(
                () => _config = _config.copyWith(projectWeight: value),
              ),
            ),
            _WeightSlider(
              label: 'Other',
              value: _config.otherWeight,
              onChanged: (value) => setState(
                () => _config = _config.copyWith(otherWeight: value),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'If the weights do not total 100, STUDIQ normalises across the categories that actually have scores.',
              style: context.text.bodySmall?.copyWith(fontSize: 11),
            ),
          ] else
            PremiumBanner(
              title: 'Simple average',
              message: 'Each score contributes by points earned over points possible. Ideal when every assessment is equally important.',
              icon: Icons.functions_rounded,
            ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: CapsLabel('Passing grade')),
              Text(
                '${_config.passingGrade.round()}%',
                style: context.text.labelMedium?.copyWith(
                  fontSize: 12,
                  color: palette.accent,
                ),
              ),
            ],
          ),
          Slider(
            value: _config.passingGrade,
            min: 50,
            max: 100,
            divisions: 50,
            label: '${_config.passingGrade.round()}%',
            onChanged: (value) =>
                setState(() => _config = _config.copyWith(passingGrade: value)),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.surfaceMuted.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 17,
                  color: palette.accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Changing weights recalculates every subject instantly. Your raw scores are never altered.',
                    style: context.text.bodySmall?.copyWith(fontSize: 11.2),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _WeightSlider extends StatelessWidget {
  const _WeightSlider({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 88,
          child: Text(
            label,
            style: context.text.bodySmall?.copyWith(
              fontSize: 12,
              color: context.palette.ink,
            ),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(0, 100),
            max: 100,
            divisions: 20,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 38,
          child: Text(
            '${value.round()}%',
            textAlign: TextAlign.right,
            style: context.text.labelMedium?.copyWith(fontSize: 10.8),
          ),
        ),
      ],
    );
  }
}
