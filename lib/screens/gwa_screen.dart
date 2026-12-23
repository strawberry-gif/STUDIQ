import 'package:flutter/material.dart';

import '../core/design.dart';
import '../data/models.dart';
import '../services/gwa_target_calculator.dart';
import '../state/app_controller.dart';
import '../widgets/ui.dart';

class _SubjectOverview {
  const _SubjectOverview({required this.period, required this.snapshot});

  final GradingPeriod period;
  final GradeSnapshot snapshot;
}

class _GwaData {
  const _GwaData({
    required this.semesters,
    required this.subjects,
    required this.overviews,
  });

  final List<Semester> semesters;
  final List<GradedSubject> subjects;
  final Map<int, _SubjectOverview> overviews;

  List<GradedSubject> forSemester(int id) =>
      subjects.where((s) => s.semesterId == id).toList();

  _SubjectOverview? overviewFor(int subjectId) => overviews[subjectId];
}

String _gwaNum(double v) => v == v.roundToDouble() && v.abs() >= 10
    ? v.toInt().toString()
    : v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2);

double? _parseDecimal(String? value) {
  final parsed = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
  return parsed != null && parsed.isFinite ? parsed : null;
}

Future<_GwaData> _loadGwaData(AppController c) async {
  await c.repo.syncAutoGrades(c.transmutationTable);
  final semesters = await c.repo.listSemesters();
  final subjects = await c.repo.allSubjects();
  final overviews = <int, _SubjectOverview>{};
  for (final subject in subjects) {
    final periods = await c.repo.periodsForSubject(subject.id!);
    if (periods.isEmpty) continue;
    final period = periods.firstWhere(
      (p) => p.isCurrent,
      orElse: () => periods.first,
    );
    final categories = await c.repo.categoriesForPeriod(period.id!);
    final grades = <CategoryGrade>[
      for (final category in categories)
        CategoryGrade(
          category: category,
          assessments: await c.repo.assessmentsForCategory(category.id!),
        ),
    ];
    overviews[subject.id!] = _SubjectOverview(
      period: period,
      snapshot: GradeSnapshot.from(grades),
    );
  }
  return _GwaData(
    semesters: semesters,
    subjects: subjects,
    overviews: overviews,
  );
}

class GwaScreen extends StatefulWidget {
  const GwaScreen({super.key, this.onProfile});

  final VoidCallback? onProfile;

  @override
  State<GwaScreen> createState() => _GwaScreenState();
}

class _GwaScreenState extends State<GwaScreen> {
  int? _selectedId;

  static double? _parse(String? value) => _parseDecimal(value);

  String _num(double v) => _gwaNum(v);

  Future<void> _addSemester(AppController c) async {
    final name = await promptText(
      context,
      title: 'New term',
      hint: 'e.g. 1st Semester 2026-2027',
      confirmLabel: 'Add',
    );
    if (name == null || name.isEmpty) return;
    final id = await c.repo.addSemester(name);
    c.bump();
    if (mounted) setState(() => _selectedId = id);
  }

  Future<void> _semesterMenu(
    String action,
    Semester semester,
    AppController c,
  ) async {
    switch (action) {
      case 'rename':
        final name = await promptText(
          context,
          title: 'Rename term',
          initial: semester.name,
        );
        if (name != null && name.isNotEmpty) {
          await c.repo.renameSemester(semester.id!, name);
          c.bump();
        }
      case 'current':
        await c.repo.setCurrentSemester(semester.id!);
        c.bump();
      case 'delete':
        final ok = await confirmAction(
          context,
          title: 'Delete term?',
          message:
              'All subjects, grading periods and scores in "${semester.name}" '
              'will be removed. This cannot be undone.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (!ok) return;
        await c.repo.deleteSemester(semester.id!);
        if (mounted) setState(() => _selectedId = null);
        c.bump();
    }
  }

  Future<void> _editSubject(
    AppController c,
    int semesterId, {
    GradedSubject? subject,
  }) async {
    final scale = c.gradeScale;
    final name = TextEditingController(text: subject?.name ?? '');
    final firstPeriod = TextEditingController(text: 'General');
    final units = TextEditingController(
      text: subject == null ? '' : _num(subject.units),
    );
    final grade = TextEditingController(
      text: subject?.grade == null ? '' : _num(subject!.grade!),
    );
    final target = TextEditingController(
      text: subject?.targetPercentage == null
          ? ''
          : _num(subject!.targetPercentage!),
    );
    var automatic = subject?.autoGrade ?? false;
    final formKey = GlobalKey<FormState>();
    final saved = await showClaySheet<bool>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subject == null ? 'Add subject' : 'Edit subject',
                    style: ctx.text.titleLarge?.copyWith(fontSize: 16),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    scale.name,
                    style: ctx.text.bodySmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: ctx.palette.muted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Subject name',
                      hintText: 'e.g. General Biology',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Enter a subject name'
                        : null,
                  ),
                  if (subject == null) ...[
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: firstPeriod,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'First grading period',
                        helperText:
                            'You can add Prelim, Midterm, Final or any custom names later.',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter a period name'
                          : null,
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Compute grade from criteria',
                          style: ctx.text.titleSmall?.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ClaySwitch(
                        value: automatic,
                        onChanged: (v) => setSheet(() => automatic = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Uses the current grading period and your transmutation table.',
                    style: ctx.text.bodySmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: ctx.palette.muted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: units,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: 'Units'),
                          validator: (v) {
                            final n = _parse(v);
                            if (n == null) return 'Enter units';
                            if (n <= 0 || n > 12) return '0 to 12';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: target,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Target % (optional)',
                          ),
                          validator: (v) {
                            if ((v ?? '').trim().isEmpty) return null;
                            final n = _parse(v);
                            if (n == null || n < 0 || n > 100) {
                              return '0 to 100';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  if (!automatic) ...[
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: grade,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Current grade (optional)',
                        helperText:
                            'Leave blank until a grade is available. '
                            '${_num(scale.min)} to ${_num(scale.max)}',
                      ),
                      validator: (v) {
                        if ((v ?? '').trim().isEmpty) return null;
                        final n = _parse(v);
                        if (n == null) return 'Enter a number';
                        if (!scale.isValid(n)) {
                          return '${_num(scale.min)} to ${_num(scale.max)}';
                        }
                        return null;
                      },
                    ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        c.transmutationTable.isEmpty
                            ? 'Add a percentage transmutation table in Profile '
                                  'so the weighted percentage can become a grade.'
                            : 'The saved grade comes from the current period’s '
                                  'weighted percentage.',
                        style: ctx.text.bodySmall?.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: ctx.palette.muted,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  ClayButton(
                    label: subject == null ? 'Add subject' : 'Save subject',
                    onTap: () {
                      if (formKey.currentState!.validate()) {
                        Navigator.pop(ctx, true);
                      }
                    },
                  ),
                  if (subject != null) ...[
                    const SizedBox(height: 4),
                    Center(
                      child: ClayLink(
                        label: 'Delete subject',
                        icon: Icons.delete_outline_rounded,
                        color: ctx.palette.danger,
                        onTap: () => Navigator.pop(ctx, false),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (saved == true) {
      final id = await c.repo.saveSubject(
        GradedSubject(
          id: subject?.id,
          semesterId: semesterId,
          name: name.text.trim(),
          units: _parse(units.text)!,
          grade: automatic ? subject?.grade : _parse(grade.text),
          autoGrade: automatic,
          targetPercentage: _parse(target.text),
        ),
        firstPeriodName: firstPeriod.text.trim(),
      );
      await c.repo.syncAutoGrades(c.transmutationTable, subjectId: id);
      c.bump();
    } else if (saved == false && subject != null) {
      if (!mounted) return;
      await _deleteSubject(subject, c);
    }
    name.dispose();
    firstPeriod.dispose();
    units.dispose();
    grade.dispose();
    target.dispose();
  }

  Future<void> _deleteSubject(GradedSubject subject, AppController c) async {
    final ok = await confirmAction(
      context,
      title: 'Delete subject?',
      message:
          'Remove ${subject.name} together with every grading period, '
          'criterion and recorded score? This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await c.repo.deleteSubject(subject.id!);
    c.bump();
  }

  Future<void> _openTarget(AppController c, Semester semester) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _TargetGwaScreen(controller: c, semester: semester),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final p = context.palette;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(onProfile: widget.onProfile),
            Expanded(
              child: Loader<_GwaData>(
                load: () => _loadGwaData(c),
                builder: (context, data) {
                  Semester? selected;
                  for (final s in data.semesters) {
                    if (s.id == _selectedId) selected = s;
                  }
                  if (selected == null) {
                    for (final s in data.semesters) {
                      if (s.isCurrent) selected = s;
                    }
                  }
                  selected ??= data.semesters.isEmpty
                      ? null
                      : data.semesters.first;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 110),
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'GWA',
                                  style: context.text.headlineLarge?.copyWith(
                                    fontSize: 28,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Weighted by units, your way.',
                                  style: context.text.bodyMedium?.copyWith(
                                    fontSize: 13.5,
                                    color: p.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (selected != null)
                            ClayIconButton(
                              icon: Icons.track_changes_rounded,
                              tooltip: 'Target GWA',
                              onTap: () => _openTarget(c, selected!),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (selected == null)
                        AppCard(
                          child: EmptyState(
                            icon: Icons.pie_chart_outline_rounded,
                            title: 'Track your GWA',
                            message:
                                'Add a term, then create subjects. Each subject '
                                'can have its own grading periods, criteria and '
                                'scores.',
                            actionLabel: 'Add term',
                            onAction: () => _addSemester(c),
                          ),
                        )
                      else
                        ..._content(context, c, data, selected),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    AppController c,
    _GwaData data,
    Semester selected,
  ) {
    final p = context.palette;
    final scale = c.gradeScale;
    final subjects = data.forSemester(selected.id!);
    final gwa = GwaCalculator.gwa(subjects);
    final graded = GwaCalculator.eligible(subjects);
    final gradedUnits = GwaCalculator.totalUnits(graded);
    final excluded = subjects.length - graded.length;
    GradedSubject? best;
    GradedSubject? worst;
    for (final s in graded) {
      if (best == null || scale.isBetter(s.grade!, best.grade!)) best = s;
      if (worst == null || scale.isBetter(worst.grade!, s.grade!)) worst = s;
    }

    final perSemester = <Semester, double?>{
      for (final s in data.semesters)
        s: GwaCalculator.gwa(data.forSemester(s.id!)),
    };
    final cumulative = GwaCalculator.gwa(data.subjects);
    final cumulativeUnits = GwaCalculator.totalUnits(data.subjects);
    Semester? bestSemester;
    for (final entry in perSemester.entries) {
      if (entry.value == null) continue;
      if (bestSemester == null ||
          scale.isBetter(entry.value!, perSemester[bestSemester]!)) {
        bestSemester = entry.key;
      }
    }
    final chronological = data.semesters.reversed.toList();
    final target = c.targetGwa;
    final targetLabel = gwa == null
        ? '—'
        : (scale.isBetter(target, gwa) ? 'Needs work' : 'On track');

    return [
      _GwaHero(
        semesterName: selected.name,
        gwa: gwa,
        units: gradedUnits,
        subjectCount: graded.length,
        target: target,
        targetLabel: targetLabel,
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 52,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: p.surfaceMuted,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2B1C2E).withValues(
                      alpha: p.isDark ? 0.24 : 0.13,
                    ),
                    offset: const Offset(2, 3),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final s in data.semesters)
                    _TermChip(
                      label: s.isCurrent ? '${s.name} (current)' : s.name,
                      selected: s.id == selected.id,
                      onTap: () => setState(() => _selectedId = s.id),
                    ),
                  _TermChip(
                    label: 'Term',
                    icon: Icons.add_rounded,
                    onTap: () => _addSemester(c),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      SectionLabel(
        'Subjects',
        trailing: PopupMenuButton<String>(
          tooltip: 'Term options',
          padding: EdgeInsets.zero,
          icon: Icon(Icons.more_horiz_rounded, color: p.muted, size: 22),
          onSelected: (v) => _semesterMenu(v, selected, c),
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'rename', child: Text('Rename term')),
            if (!selected.isCurrent)
              const PopupMenuItem(
                value: 'current',
                child: Text('Set as current'),
              ),
            const PopupMenuItem(value: 'delete', child: Text('Delete term')),
          ],
        ),
      ),
      if (subjects.isEmpty)
        AppCard(
          child: EmptyState(
            icon: Icons.pie_chart_outline_rounded,
            title: 'No subjects yet',
            message: 'Add your subjects and units to compute your GWA.',
          ),
        )
      else ...[
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(
            children: [
              for (var i = 0; i < subjects.length; i++)
                _SubjectRow(
                  subject: subjects[i],
                  colorIndex: i,
                  scale: scale,
                  overview: data.overviewFor(subjects[i].id!),
                  showDivider: i < subjects.length - 1,
                  onTap: () => Navigator.of(context)
                      .push(
                        MaterialPageRoute<void>(
                          builder: (_) => _SubjectGradebook(
                            controller: c,
                            subject: subjects[i],
                          ),
                        ),
                      )
                      .then((_) => c.bump()),
                  onEdit: () =>
                      _editSubject(c, subjects[i].semesterId, subject: subjects[i]),
                  onDelete: () => _deleteSubject(subjects[i], c),
                ),
            ],
          ),
        ),
        if (graded.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${graded.length} ${graded.length == 1 ? 'subject' : 'subjects'}',
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: p.muted,
                    ),
                  ),
                ),
                Text(
                  '${_num(gradedUnits)} units',
                  style: context.text.bodySmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: p.muted,
                  ),
                ),
              ],
            ),
          ),
        if (excluded > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              '$excluded subject(s) have no final grade yet and are left out '
              'of the GWA. Open a subject to finish its criteria and current '
              'period.',
              style: context.text.bodySmall?.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                height: 1.5,
                color: p.muted,
              ),
            ),
          ),
      ],
      const SizedBox(height: 12),
      ClayButton(
        label: 'Add subject',
        icon: Icons.add_rounded,
        style: ClayButtonStyle.ghost,
        onTap: () => _editSubject(c, selected.id!),
      ),
      const SectionLabel('Plan ahead'),
      AppCard(
        onTap: () => _openTarget(c, selected),
        child: Row(
          children: [
            const IconTile(
              icon: Icons.track_changes_rounded,
              gradient: AppGradients.gold,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Target GWA calculator',
                    style: context.text.titleSmall?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'See the average you need in remaining units',
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: p.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: p.muted, size: 22),
          ],
        ),
      ),
      const SectionLabel('Performance summary'),
      AppCard(
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _Summary(
                    label: 'Cumulative GWA',
                    value: cumulative == null ? '--' : scale.format(cumulative),
                  ),
                ),
                Expanded(
                  child: _Summary(
                    label: 'Total units',
                    value: _num(cumulativeUnits),
                  ),
                ),
              ],
            ),
            if (best != null && worst != null && graded.length > 1) ...[
              const SizedBox(height: 12),
              Text(
                'Best: ${best.name} (${scale.format(best.grade!)})   ·   '
                'Lowest: ${worst.name} (${scale.format(worst.grade!)})',
                style: context.text.bodySmall?.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: p.muted,
                ),
              ),
            ],
            if (bestSemester != null) ...[
              const SizedBox(height: 6),
              Text(
                'Best term: ${bestSemester.name} '
                '(${scale.format(perSemester[bestSemester]!)})',
                style: context.text.bodySmall?.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: p.muted,
                ),
              ),
            ],
          ],
        ),
      ),
      const SectionLabel('All terms'),
      for (var i = 0; i < chronological.length; i++)
        Builder(
          builder: (context) {
            final s = chronological[i];
            final value = perSemester[s];
            double? previous;
            for (var j = i - 1; j >= 0; j--) {
              final v = perSemester[chronological[j]];
              if (v != null) {
                previous = v;
                break;
              }
            }
            IconData? trend;
            Color? trendColor;
            if (value != null && previous != null && value != previous) {
              final better = scale.isBetter(value, previous);
              trend = better
                  ? Icons.trending_up_rounded
                  : Icons.trending_down_rounded;
              trendColor = better ? p.success : p.danger;
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                onTap: () => setState(() => _selectedId = s.id),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.name,
                        style: context.text.titleSmall?.copyWith(fontSize: 14),
                      ),
                    ),
                    if (trend != null) Icon(trend, color: trendColor, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      value == null ? '--' : scale.format(value),
                      style: context.text.titleMedium?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
    ];
  }
}

class _GwaHero extends StatelessWidget {
  const _GwaHero({
    required this.semesterName,
    required this.gwa,
    required this.units,
    required this.subjectCount,
    required this.target,
    required this.targetLabel,
  });

  final String semesterName;
  final double? gwa;
  final double units;
  final int subjectCount;
  final double target;
  final String targetLabel;

  @override
  Widget build(BuildContext context) {
    final metaStyle = TextStyle(
      fontFamily: AppTheme.font,
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: const Color(0xFFF3DDF7),
    );
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        gradient: AppGradients.heroDark,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2B1C2E).withValues(alpha: 0.36),
            offset: const Offset(10, 16),
            blurRadius: 26,
            spreadRadius: -8,
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.28),
            offset: const Offset(1, 2),
            blurRadius: 1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Caption(
            'Current GWA',
            color: Colors.white.withValues(alpha: 0.62),
          ),
          const SizedBox(height: 2),
          Text(
            gwa == null ? '—' : gwa!.toStringAsFixed(2),
            style: const TextStyle(
              fontFamily: AppTheme.font,
              fontSize: 72,
              height: 1,
              fontWeight: FontWeight.w800,
              letterSpacing: -2.5,
              color: Colors.white,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  semesterName,
                  style: const TextStyle(
                    fontFamily: AppTheme.font,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFFBEAF9),
                  ),
                ),
              ),
              Text(
                '${_gwaNum(units)} units · $subjectCount '
                '${subjectCount == 1 ? 'subject' : 'subjects'}',
                style: metaStyle,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Target ${target.toStringAsFixed(2)}',
                  style: metaStyle,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  targetLabel,
                  style: const TextStyle(
                    fontFamily: AppTheme.font,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFFBEAF9),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TermChip extends StatelessWidget {
  const _TermChip({
    required this.label,
    required this.onTap,
    this.selected = false,
    this.icon,
  });

  final String label;
  final VoidCallback onTap;
  final bool selected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(
          color: selected ? p.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: OrchidPalette.primaryDark,
                    offset: Offset(0, 4),
                    blurRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 17,
                color: selected ? OrchidPalette.lightInk : p.muted,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTheme.font,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected ? OrchidPalette.lightInk : p.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({
    required this.subject,
    required this.colorIndex,
    required this.scale,
    required this.overview,
    required this.showDivider,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final GradedSubject subject;
  final int colorIndex;
  final GradeScale scale;
  final _SubjectOverview? overview;
  final bool showDivider;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final grade = subject.grade;
    final percent = overview?.snapshot.finalPercentage;
    final meta = [
      '${_gwaNum(subject.units)} units',
      if (percent != null) '${_gwaNum(percent)}%',
    ].join('  ·  ');
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: showDivider
              ? Border(bottom: BorderSide(color: p.border))
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: subjectColor(colorIndex),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subject.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: p.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (grade != null)
              Text(
                scale.format(grade),
                style: TextStyle(
                  fontFamily: AppTheme.font,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: scale.isPassing(grade) ? p.ink : p.danger,
                ),
              )
            else
              Text(
                'No grade',
                style: context.text.bodySmall?.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: p.muted,
                ),
              ),
            const SizedBox(width: 2),
            Icon(Icons.chevron_right_rounded, color: p.muted, size: 22),
            PopupMenuButton<String>(
              tooltip: 'Subject options',
              padding: EdgeInsets.zero,
              iconSize: 20,
              constraints: const BoxConstraints(minWidth: 140),
              icon: Icon(Icons.more_vert_rounded, color: p.faint, size: 20),
              onSelected: (v) {
                if (v == 'edit') onEdit();
                if (v == 'delete') onDelete();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit subject')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: context.text.headlineMedium),
        const SizedBox(height: 2),
        Text(
          label,
          style: context.text.bodySmall?.copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: context.palette.muted,
          ),
        ),
      ],
    );
  }
}

class _TargetGwaScreen extends StatefulWidget {
  const _TargetGwaScreen({required this.controller, required this.semester});

  final AppController controller;
  final Semester semester;

  @override
  State<_TargetGwaScreen> createState() => _TargetGwaScreenState();
}

class _TargetGwaScreenState extends State<_TargetGwaScreen> {
  final TextEditingController _target = TextEditingController();
  final TextEditingController _remaining = TextEditingController(text: '6');
  double? _currentGwa;
  double _completedUnits = 0;
  bool _initialized = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _target.text = widget.controller.targetGwa.toStringAsFixed(2);
    _target.addListener(_refresh);
    _remaining.addListener(_refresh);
    _load();
  }

  GradeScale get _scale => widget.controller.gradeScale;

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final c = widget.controller;
    await c.repo.syncAutoGrades(c.transmutationTable);
    final subjects = GwaCalculator.eligible(
      (await c.repo.allSubjects()).where(
        (s) => s.semesterId == widget.semester.id,
      ),
    );
    if (!mounted) return;
    setState(() {
      _currentGwa = GwaCalculator.gwa(subjects);
      _completedUnits = GwaCalculator.totalUnits(subjects);
    });
  }

  @override
  void dispose() {
    _target.removeListener(_refresh);
    _remaining.removeListener(_refresh);
    _target.dispose();
    _remaining.dispose();
    super.dispose();
  }

  _TargetOutcome? _outcome() {
    final scale = _scale;
    final gwa = _currentGwa;
    final target = _parseDecimal(_target.text);
    final remaining = _parseDecimal(_remaining.text);
    if (gwa == null ||
        target == null ||
        remaining == null ||
        !gwa.isFinite ||
        !target.isFinite ||
        !remaining.isFinite ||
        remaining <= 0 ||
        !scale.isValid(target)) {
      return null;
    }
    if (!scale.isBetter(target, gwa)) {
      return _TargetOutcome(
        remaining: remaining,
        need: gwa,
        scale: scale,
        target: target,
        current: gwa,
        achieved: true,
        impossible: false,
      );
    }
    final need =
        ((target * (_completedUnits + remaining)) - (gwa * _completedUnits)) /
        remaining;
    if (!need.isFinite) return null;
    final betterThanBest = scale.isBetter(need, scale.best);
    final outside = betterThanBest &&
        (scale.higherIsBetter
            ? need > scale.best + 0.000000001
            : need < scale.best - 0.000000001);
    return _TargetOutcome(
      remaining: remaining,
      need: need,
      scale: scale,
      target: target,
      current: gwa,
      achieved: false,
      impossible: outside,
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final scale = _scale;
    final value = _parseDecimal(_target.text);
    if (value == null || !scale.isValid(value)) {
      showMessage(
        context,
        'Enter a target between ${scale.format(scale.min)} and '
        '${scale.format(scale.max)}',
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.controller.setTargetGwa(value);
    } on ArgumentError catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, e.message.toString());
      return;
    }
    if (!mounted) return;
    showMessage(context, 'Target updated');
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final scale = _scale;
    final outcome = _outcome();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Backdrop(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              SubHeader(
                title: 'Target GWA',
                subtitle: widget.semester.name,
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
                  children: [
                    AppCard(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Caption(
                                  'Current GWA',
                                  color: p.muted,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _currentGwa == null
                                      ? '—'
                                      : _currentGwa!.toStringAsFixed(2),
                                  style: TextStyle(
                                    fontFamily: AppTheme.font,
                                    fontSize: 32,
                                    height: 1.1,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -1,
                                    color: p.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Caption('Completed', color: p.muted),
                              const SizedBox(height: 4),
                              Text(
                                '${_gwaNum(_completedUnits)} units',
                                style: context.text.titleLarge?.copyWith(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Target GWA',
                            style: context.text.bodySmall?.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: p.muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _target,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              hintText: scale.format(scale.defaultTarget),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Remaining units this semester',
                            style: context.text.bodySmall?.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: p.muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _remaining,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.done,
                            decoration: const InputDecoration(hintText: '6'),
                          ),
                          if (outcome != null) ...[
                            const SizedBox(height: 14),
                            _TargetResultCard(outcome: outcome),
                          ],
                          const SizedBox(height: 12),
                          ClayButton(
                            label: 'Set as my target',
                            onTap: _save,
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 0, 2, 0),
                      child: Text(
                        '${scale.higherIsBetter ? 'Higher' : 'Lower'} is better '
                        'in ${scale.name}. ${scale.format(scale.best)} is the '
                        'highest grade; ${scale.format(scale.passing)} is '
                        'passing.',
                        style: context.text.bodySmall?.copyWith(
                          fontSize: 11,
                          height: 1.5,
                          fontWeight: FontWeight.w500,
                          color: p.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TargetOutcome {
  const _TargetOutcome({
    required this.remaining,
    required this.need,
    required this.scale,
    required this.target,
    required this.current,
    required this.achieved,
    required this.impossible,
  });

  final double remaining;
  final double need;
  final GradeScale scale;
  final double target;
  final double current;
  final bool achieved;
  final bool impossible;
}

class _TargetResultCard extends StatelessWidget {
  const _TargetResultCard({required this.outcome});

  final _TargetOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final scale = outcome.scale;
    final need = outcome.need;
    final String value;
    final String detail;
    final double valueSize;
    if (outcome.achieved) {
      value = scale.format(outcome.current);
      valueSize = 28;
      detail =
          'Target ${scale.format(outcome.target)} already reached. Keep it '
          'steady.';
    } else if (outcome.impossible) {
      value = scale.format(need);
      valueSize = 34;
      detail =
          'Outside the ${scale.format(scale.min)}–${scale.format(scale.max)} '
          'scale — out of reach this term.';
    } else {
      value = scale.format(need);
      valueSize = 34;
      final span = scale.best - scale.passing;
      final strictness = span.abs() < 0.000000001
          ? 1.0
          : ((need - scale.passing) / span).clamp(-1.0, 1.0).toDouble();
      detail = strictness >= 0.7
          ? 'Very competitive'
          : strictness >= 0.4
          ? 'Comfortably achievable'
          : strictness >= 0
          ? 'Within reach'
          : 'Needs a strong finish';
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        gradient: AppGradients.heroDark,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2B1C2E).withValues(alpha: 0.27),
            offset: const Offset(8, 14),
            blurRadius: 22,
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.28),
            offset: const Offset(1, 2),
            blurRadius: 1,
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            'Average needed in ${_gwaNum(outcome.remaining)} remaining units',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppTheme.font,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.3,
              color: Color(0xE6FFFFFF),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTheme.font,
              fontSize: valueSize,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
              height: 1.1,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppTheme.font,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              height: 1.4,
              color: Color(0xF2FFFFFF),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubjectGradebook extends StatefulWidget {
  const _SubjectGradebook({required this.controller, required this.subject});
  final AppController controller;
  final GradedSubject subject;
  @override
  State<_SubjectGradebook> createState() => _SubjectGradebookState();
}

class _SubjectGradebookState extends State<_SubjectGradebook> {
  bool _loading = true;
  List<GradingPeriod> _periods = [];
  int? _periodId;
  List<GradeCategory> _categories = [];
  Map<int, List<GradeAssessment>> _records = {};
  GradeSnapshot _snapshot = const GradeSnapshot(
    categories: [],
    weightTotal: 0,
    completedWeight: 0,
    remainingWeight: 0,
    scoredCount: 0,
    state: GradeState.empty,
    knownContribution: 0,
    finalPercentage: null,
  );
  double? _target;

  GradingPeriod? get _period {
    for (final p in _periods) {
      if (p.id == _periodId) return p;
    }
    return _periods.isEmpty ? null : _periods.first;
  }

  @override
  void initState() {
    super.initState();
    _target = widget.subject.targetPercentage;
    _load();
  }

  static double? _parse(String? value) {
    final parsed = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
    return parsed != null && parsed.isFinite ? parsed : null;
  }

  String _num(double n) => n.toStringAsFixed(n == n.roundToDouble() ? 0 : 2);

  Future<void> _load() async {
    final repo = widget.controller.repo;
    final subjectId = widget.subject.id!;
    var periods = await repo.periodsForSubject(subjectId);
    if (periods.isEmpty) {
      await repo.addPeriod(subjectId, 'General');
      periods = await repo.periodsForSubject(subjectId);
    }
    GradingPeriod? selected;
    for (final p in periods) {
      if (p.id == _periodId) selected = p;
    }
    if (selected == null) {
      for (final p in periods) {
        if (p.isCurrent) {
          selected = p;
          break;
        }
      }
    }
    selected ??= periods.isEmpty ? null : periods.first;
    final categories = selected == null
        ? <GradeCategory>[]
        : await repo.categoriesForPeriod(selected.id!);
    final records = <int, List<GradeAssessment>>{};
    final grades = <CategoryGrade>[];
    for (final cat in categories) {
      final list = await repo.assessmentsForCategory(cat.id!);
      records[cat.id!] = list;
      grades.add(CategoryGrade(category: cat, assessments: list));
    }
    final snapshot = GradeSnapshot.from(grades);
    await repo.syncAutoGrades(
      widget.controller.transmutationTable,
      subjectId: widget.subject.id,
    );
    widget.controller.bump();
    if (!mounted) return;
    setState(() {
      _periods = periods;
      _periodId = selected?.id;
      _categories = categories;
      _records = records;
      _snapshot = snapshot;
      _loading = false;
    });
  }

  Future<void> _selectPeriod(GradingPeriod period) async {
    setState(() => _periodId = period.id);
    await _load();
  }

  Future<void> _addPeriod() async {
    final name = await promptText(
      context,
      title: 'New grading period',
      hint: 'e.g. Prelim, Midterm, Final',
      confirmLabel: 'Add',
    );
    if (name == null || name.isEmpty) return;
    final id = await widget.controller.repo.addPeriod(widget.subject.id!, name);
    setState(() => _periodId = id);
    await _load();
  }

  Future<void> _renamePeriod(GradingPeriod period) async {
    final name = await promptText(
      context,
      title: 'Rename grading period',
      initial: period.name,
    );
    if (name == null || name.isEmpty) return;
    await widget.controller.repo.renamePeriod(period.id!, name);
    await _load();
  }

  Future<void> _setCurrentPeriod(GradingPeriod period) async {
    await widget.controller.repo.setCurrentPeriod(
      widget.subject.id!,
      period.id!,
    );
    setState(() => _periodId = period.id);
    await _load();
  }

  Future<void> _deletePeriod(GradingPeriod period) async {
    if (_periods.length <= 1) {
      showMessage(context, 'Keep at least one grading period.');
      return;
    }
    final ok = await confirmAction(
      context,
      title: 'Delete ${period.name}?',
      message:
          'Every criterion and score recorded in this grading period will be '
          'removed. Other periods are not affected.',
      confirmLabel: 'Delete period',
      destructive: true,
    );
    if (!ok) return;
    await widget.controller.repo.deletePeriod(widget.subject.id!, period.id!);
    if (_periodId == period.id) _periodId = null;
    await _load();
  }

  Future<void> _managePeriods() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Grading periods', style: ctx.text.titleLarge),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                'Each period keeps its own criteria and scores. The current '
                'period supplies this subject’s GWA grade.',
                style: ctx.text.bodySmall?.copyWith(color: ctx.palette.muted),
              ),
            ),
            for (final p in _periods)
              ListTile(
                leading: Icon(
                  p.isCurrent
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  color: p.isCurrent ? ctx.palette.accent : ctx.palette.faint,
                ),
                title: Text(p.name),
                subtitle: Text(
                  p.isCurrent
                      ? 'Current · used for GWA'
                      : 'Tap to make current',
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _setCurrentPeriod(p);
                },
                trailing: PopupMenuButton<String>(
                  onSelected: (v) async {
                    Navigator.pop(ctx);
                    if (v == 'rename') await _renamePeriod(p);
                    if (v == 'delete') await _deletePeriod(p);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Rename')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ),
            ListTile(
              leading: Icon(Icons.add_rounded, color: ctx.palette.accent),
              title: const Text('Add grading period'),
              onTap: () {
                Navigator.pop(ctx);
                _addPeriod();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editCategory(GradeCategory? category) async {
    final period = _period;
    if (period == null) {
      showMessage(context, 'Add a grading period first.');
      return;
    }
    final name = TextEditingController(text: category?.name ?? '');
    final weight = TextEditingController(
      text: category == null ? '' : _num(category.weight),
    );
    final form = GlobalKey<FormState>();
    final otherWeight = _categories
        .where((c) => c.id != category?.id)
        .fold<double>(
          0,
          (sum, c) =>
              sum + (c.weight.isFinite && c.weight >= 0 ? c.weight : 0),
        );
    final rawRemaining = 100 - otherWeight;
    final allowance =
        (rawRemaining < 0 ? (category?.weight ?? 0) : rawRemaining)
            .clamp(0, 100)
            .toDouble();
    String nameKey(String value) =>
        value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          category == null ? 'Add grading criterion' : 'Edit criterion',
        ),
        content: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Criterion name',
                    hintText: 'Quizzes, Laboratory, Projects...',
                  ),
                  validator: (v) {
                    final key = nameKey(v ?? '');
                    if (key.isEmpty) return 'Required';
                    final duplicate = _categories.any(
                      (c) => c.id != category?.id && nameKey(c.name) == key,
                    );
                    if (duplicate) return 'Name already used';
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: weight,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Weight (%)',
                    helperText:
                        'Remaining allowance: '
                        '${_num(allowance)}% '
                        'of 100%',
                  ),
                  validator: (v) {
                    final n = _parse(v);
                    if (n == null || n < 0) return 'Enter 0 or more';
                    if (n > 100) return 'Weight cannot exceed 100%';
                    if (n > allowance + 0.000001) {
                      return 'Total weight cannot exceed 100%';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Other criteria use ${_num(otherWeight)}%. Editing a '
                    'weight never removes existing scores.',
                    style: ctx.text.bodySmall?.copyWith(
                      color: ctx.palette.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final item = GradeCategory(
        id: category?.id,
        subjectId: widget.subject.id!,
        periodId: period.id,
        name: name.text.trim(),
        weight: _parse(weight.text)!,
        sortOrder: category?.sortOrder ?? _categories.length,
      );
      if (category == null) {
        await widget.controller.repo.addGradeCategory(item);
      } else {
        await widget.controller.repo.updateGradeCategory(item);
      }
      await _load();
    }
    name.dispose();
    weight.dispose();
  }

  Future<void> _addAssessment(
    GradeCategory category, [
    GradeAssessment? old,
  ]) async {
    final title = TextEditingController(text: old?.title ?? '');
    final score = TextEditingController(
      text: old == null ? '' : _num(old.score),
    );
    final total = TextEditingController(
      text: old == null ? '' : _num(old.total),
    );
    final notes = TextEditingController(text: old?.notes ?? '');
    final form = GlobalKey<FormState>();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  old == null ? 'Record ${category.name}' : 'Edit score',
                  style: ctx.text.titleLarge,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: title,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Assessment name (e.g. Quiz 1)',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: score,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Score earned',
                        ),
                        validator: (v) {
                          final n = _parse(v);
                          final t = _parse(total.text);
                          if (n == null || n < 0) return 'Cannot be negative';
                          if (t != null && n > t) return 'Exceeds total';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: total,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Maximum points',
                        ),
                        validator: (v) {
                          final n = _parse(v);
                          final s = _parse(score.text);
                          if (n == null || n <= 0) return 'Above 0 required';
                          if (s != null && s > n) return 'Below score';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: notes,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      if (form.currentState!.validate()) {
                        Navigator.pop(ctx, true);
                      }
                    },
                    child: const Text('Save score'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok == true) {
      final item = GradeAssessment(
        id: old?.id,
        categoryId: category.id!,
        title: title.text.trim(),
        score: _parse(score.text)!,
        total: _parse(total.text)!,
        notes: notes.text.trim(),
        recordedAt: old?.recordedAt ?? DateTime.now(),
      );
      if (old == null) {
        await widget.controller.repo.addGradeAssessment(item);
      } else {
        await widget.controller.repo.updateGradeAssessment(item);
      }
      await _load();
    }
    title.dispose();
    score.dispose();
    total.dispose();
    notes.dispose();
  }

  Future<void> _deleteAssessment(GradeAssessment assessment) async {
    final ok = await confirmAction(
      context,
      title: 'Delete this score?',
      message:
          '${assessment.title} (${_num(assessment.score)}/'
          '${_num(assessment.total)}) will be removed.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await widget.controller.repo.deleteGradeAssessment(assessment.id!);
    await _load();
  }

  Future<void> _targetScore(GradeCategory category) async {
    final records = _records[category.id!] ?? [];
    final earned = records.fold<double>(0, (sum, a) => sum + a.score);
    final possible = records.fold<double>(0, (sum, a) => sum + a.total);
    final nextTotal = TextEditingController(text: '100');
    final target = TextEditingController(text: '85');
    final form = GlobalKey<FormState>();
    double? neededScore;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: Text('Target score · ${category.name}'),
          content: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Current record: ${_num(earned)} / ${_num(possible)} points',
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nextTotal,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Upcoming assessment total points',
                    ),
                    validator: (v) {
                      final n = _parse(v);
                      return n == null || n <= 0
                          ? 'Enter a value above 0'
                          : null;
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: target,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Target criterion percentage',
                    ),
                    validator: (v) {
                      final n = _parse(v);
                      return n == null || n < 0 || n > 100
                          ? 'Enter 0-100'
                          : null;
                    },
                  ),
                  if (neededScore != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      neededScore!.isNaN
                          ? 'The target cannot be reached with this assessment.'
                          : 'You need ${neededScore!.toStringAsFixed(1)} / '
                                '${(_parse(nextTotal.text) ?? 0).toStringAsFixed(1)} '
                                'points.',
                      style: ctx.text.titleSmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () {
                if (!form.currentState!.validate()) return;
                final result = GwaTargetCalculator.requiredScore(
                  currentEarned: earned,
                  currentPossible: possible,
                  nextPossible: _parse(nextTotal.text)!,
                  targetPercent: _parse(target.text)!,
                );
                refresh(() => neededScore = result ?? double.nan);
              },
              child: const Text('Calculate'),
            ),
          ],
        ),
      ),
    );
    nextTotal.dispose();
    target.dispose();
  }

  Future<void> _editTarget() async {
    final controller = TextEditingController(
      text: _target == null ? '' : _num(_target!),
    );
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Subject target'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Target percentage',
                  helperText:
                      'Ungraded criteria are not treated as zero. The planner '
                      'reports the average still needed.',
                ),
                validator: (v) {
                  if ((v ?? '').trim().isEmpty) return null;
                  final n = _parse(v);
                  if (n == null || n < 0 || n > 100) return 'Enter 0-100';
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              controller.clear();
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Clear target'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final parsed = _parse(controller.text);
      final updated = widget.subject.copyWith(
        targetPercentage: parsed,
        clearTarget: parsed == null,
      );
      await widget.controller.repo.saveSubject(updated);
      if (mounted) setState(() => _target = parsed);
      await _load();
    }
    controller.dispose();
  }

  Future<void> _deleteCategory(GradeCategory category) async {
    final ok = await confirmAction(
      context,
      title: 'Delete criterion?',
      message: 'All recorded ${category.name} scores will be removed.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await widget.controller.repo.deleteGradeCategory(category.id!);
    await _load();
  }

  Future<void> _moveCategory(int from, int to) async {
    final ordered = [..._categories];
    ordered.insert(to, ordered.removeAt(from));
    for (var i = 0; i < ordered.length; i++) {
      final c = ordered[i];
      await widget.controller.repo.updateGradeCategory(
        GradeCategory(
          id: c.id,
          subjectId: c.subjectId,
          periodId: c.periodId,
          name: c.name,
          weight: c.weight,
          sortOrder: i,
        ),
      );
    }
    await _load();
  }

  String _stateLabel(GradeSnapshot snapshot) => switch (snapshot.state) {
    GradeState.empty => 'No criteria yet',
    GradeState.noScores => 'No scores entered',
    GradeState.inProgress =>
      '${snapshot.scoredCount}/${snapshot.categories.length} criteria graded',
    GradeState.complete => 'Complete',
    GradeState.invalidWeights => 'Fix weights',
    GradeState.invalidScores => 'Fix invalid scores',
  };

  Color _stateColor(BuildContext context, GradeSnapshot snapshot) {
    final p = context.palette;
    return switch (snapshot.state) {
      GradeState.complete => p.success,
      GradeState.noScores => p.muted,
      GradeState.inProgress => p.warning,
      GradeState.invalidScores || GradeState.invalidWeights => p.danger,
      GradeState.empty => p.muted,
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final scale = widget.controller.gradeScale;
    final period = _period;
    final finalPercentage = _snapshot.finalPercentage;
    final shownPercentage =
        finalPercentage ??
        (_snapshot.scoredCount > 0 &&
                _snapshot.state != GradeState.invalidScores &&
                _snapshot.state != GradeState.invalidWeights
            ? _snapshot.knownContribution
            : null);
    final converted = finalPercentage == null
        ? null
        : GradeScale.convertPercentage(
            finalPercentage,
            widget.controller.transmutationTable,
          );
    final targetResult = _target == null
        ? null
        : GwaTargetCalculator.subjectTarget(
            target: _target!,
            snapshot: _snapshot,
          );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.subject.name),
        actions: [
          IconButton(
            tooltip: 'Add criterion',
            onPressed: () => _editCategory(null),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final item in _periods)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: PillChip(
                                  label: item.isCurrent
                                      ? '${item.name} · current'
                                      : item.name,
                                  selected: item.id == _periodId,
                                  onTap: () => _selectPeriod(item),
                                ),
                              ),
                            PillChip(
                              icon: Icons.add_rounded,
                              label: 'Period',
                              onTap: _addPeriod,
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Manage grading periods',
                      onPressed: _managePeriods,
                      icon: const Icon(Icons.more_horiz_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                HeroCard(
                  builder: (context) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        period == null
                            ? 'Weighted grade'
                            : '${period.name} weighted grade',
                        style: context.text.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        shownPercentage == null
                            ? '--'
                            : '${shownPercentage.toStringAsFixed(2)}%',
                        style: context.text.displayMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _gradeExplanation(_snapshot, finalPercentage),
                        style: context.text.bodySmall?.copyWith(
                          color: context.palette.muted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Pill(
                            _snapshot.weightsComplete
                                ? 'Weights: 100%'
                                : _snapshot.unallocatedWeight >= 0
                                ? 'Weights: ${_num(_snapshot.weightTotal)}% · '
                                      '${_num(_snapshot.unallocatedWeight)}% unallocated'
                                : 'Weights: ${_num(_snapshot.weightTotal)}% · '
                                      'over by ${_num(-_snapshot.unallocatedWeight)}%',
                            color: _snapshot.weightsComplete
                                ? p.success
                                : p.warning,
                            background: _snapshot.weightsComplete
                                ? p.successSoft
                                : p.warningSoft,
                          ),
                          Pill(
                            _stateLabel(_snapshot),
                            color: _stateColor(context, _snapshot),
                          ),
                          if (converted != null)
                            Pill(
                              'Institutional: ${converted.toStringAsFixed(2)}',
                              color: p.accentDeep,
                              background: p.accentSoft,
                            )
                          else if (finalPercentage != null)
                            Pill(
                              'Add a transmutation table in Profile',
                              color: p.warning,
                              background: p.warningSoft,
                            ),
                        ],
                      ),
                      if (finalPercentage != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Final weighted percentage: '
                          '${finalPercentage.toStringAsFixed(2)}%  ·  '
                          'Grade scale: ${scale.name}',
                          style: context.text.bodySmall?.copyWith(
                            color: p.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _targetCard(context, targetResult),
                const SectionLabel('Grading criteria'),
                if (_snapshot.state == GradeState.invalidWeights)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _snapshot.hasBlankCriterionNames
                          ? 'Configuration invalid: every criterion needs a '
                                'name. Final grade calculation is paused.'
                          : _snapshot.hasDuplicateCriterionNames
                          ? 'Configuration invalid: criterion names must be '
                                'unique. Final grade calculation is paused.'
                          : 'Configuration invalid: weights must each stay '
                                'within 0–100% and total exactly 100%. Final '
                                'grade calculation is paused until they do.',
                      style: context.text.bodySmall?.copyWith(color: p.warning),
                    ),
                  ),
                if (_snapshot.state == GradeState.invalidScores)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'One or more scores are invalid. Fix them before the '
                      'weighted grade can be calculated.',
                      style: context.text.bodySmall?.copyWith(color: p.danger),
                    ),
                  ),
                if (_snapshot.scoredCount > 0 &&
                    _snapshot.scoredCount < _snapshot.categories.length)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'In progress: ${_snapshot.categories.where((c) => !c.isGraded).map((c) => c.category.name).join(', ')} still have no scores. '
                      'They are not counted as zero.',
                      style: context.text.bodySmall?.copyWith(color: p.muted),
                    ),
                  ),
                if (_categories.isEmpty)
                  EmptyState(
                    icon: Icons.tune_rounded,
                    title: 'Set up this period',
                    message:
                        'Add your own criteria and percentage weights. Nothing '
                        'is pre-filled and the total cannot exceed 100%.',
                    actionLabel: 'Add first criterion',
                    onAction: () => _editCategory(null),
                  ),
                for (final cat in _categories) _categoryCard(context, cat),
                const SizedBox(height: 8),
                Text(
                  'A final grade appears only when the weights total exactly '
                  '100% and every criterion has at least one valid score. '
                  'Missing scores stay missing, not zero.',
                  style: context.text.bodySmall?.copyWith(color: p.muted),
                ),
              ],
            ),
    );
  }

  String _gradeExplanation(GradeSnapshot snapshot, double? finalPercentage) {
    if (snapshot.state == GradeState.empty) {
      return 'Add grading criteria for this period.';
    }
    if (snapshot.state == GradeState.invalidWeights) {
      if (snapshot.hasBlankCriterionNames) {
        return 'Configuration invalid: give every criterion a name before the '
            'final weighted grade can be calculated.';
      }
      if (snapshot.hasDuplicateCriterionNames) {
        return 'Configuration invalid: criterion names must be unique before '
            'the final weighted grade can be calculated.';
      }
      return 'Weights total ${_num(snapshot.weightTotal)}%. Make each weight '
          'stay within 0–100% and the total exactly 100% to unlock the final '
          'weighted grade.';
    }
    if (snapshot.state == GradeState.invalidScores) {
      return 'Some scores are invalid. The weighted grade is paused.';
    }
    if (snapshot.state == GradeState.noScores) {
      return 'No scores recorded in this period yet.';
    }
    if (finalPercentage != null) {
      return 'Final: complete. Every criterion has a valid score and the '
          'weights total 100%.';
    }
    final projected = snapshot.projectedPercentage;
    if (projected != null) {
      return 'In progress: known contribution '
          '${snapshot.knownContribution.toStringAsFixed(2)}% from graded '
          'criteria; projected ${projected.toStringAsFixed(2)}% if current '
          'performance continues. Remaining weight: '
          '${_num(snapshot.remainingWeight)}%.';
    }
    return 'Incomplete: known contribution '
        '${snapshot.knownContribution.toStringAsFixed(2)}%. Remaining weight: '
        '${_num(snapshot.remainingWeight)}%.';
  }

  Widget _targetCard(BuildContext context, SubjectTargetResult? result) {
    final p = context.palette;
    final target = _target;
    final color = result == null
        ? p.muted
        : switch (result.feasibility) {
            TargetFeasibility.achieved ||
            TargetFeasibility.achievable => p.success,
            TargetFeasibility.difficult => p.warning,
            TargetFeasibility.impossible => p.danger,
            TargetFeasibility.incomplete => p.muted,
          };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.flag_outlined, color: p.accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  target == null
                      ? 'Target grade'
                      : 'Target: ${target.toStringAsFixed(1)}%',
                  style: context.text.titleSmall,
                ),
              ),
              TextButton(
                onPressed: _editTarget,
                child: Text(target == null ? 'Set target' : 'Edit'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            result == null
                ? 'Set a target to see what average is still needed on the '
                      'remaining, ungraded criteria.'
                : result.message,
            style: context.text.bodySmall?.copyWith(color: color),
          ),
          if (result != null && target != null) ...[
            const SizedBox(height: 10),
            SlimProgress(
              value: result.currentPercentage / target.clamp(0.01, 100),
              color: color,
            ),
            const SizedBox(height: 6),
            Text(
              'Current known ${_num(result.currentPercentage)}%  ·  '
              'remaining weight ${_num(result.remainingWeight)}%  ·  '
              'maximum reachable ${_num(result.maximumPercentage)}%',
              style: context.text.bodySmall?.copyWith(color: p.muted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _categoryCard(BuildContext context, GradeCategory cat) {
    final position = _categories.indexOf(cat);
    final p = context.palette;
    final records = _records[cat.id!] ?? const <GradeAssessment>[];
    final grade = CategoryGrade(category: cat, assessments: records);
    final contribution = grade.isGraded && grade.hasValidScores
        ? grade.percentage * cat.weight / 100
        : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(cat.name, style: context.text.titleSmall)),
                IconButton(
                  tooltip: 'Move up',
                  icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                  onPressed: position > 0
                      ? () => _moveCategory(position, position - 1)
                      : null,
                ),
                IconButton(
                  tooltip: 'Move down',
                  icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                  onPressed: position < _categories.length - 1
                      ? () => _moveCategory(position, position + 1)
                      : null,
                ),
                Text('${_num(cat.weight)}%', style: context.text.titleSmall),
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'edit') await _editCategory(cat);
                    if (v == 'delete') await _deleteCategory(cat);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
            if (records.isEmpty)
              Text(
                'No scores yet · this criterion is not counted as zero.',
                style: context.text.bodySmall?.copyWith(color: p.muted),
              )
            else ...[
              Text(
                '${_num(grade.earned)} / ${_num(grade.possible)} points  ·  '
                '${grade.percentage.toStringAsFixed(1)}%  ·  '
                'contributes ${contribution.toStringAsFixed(2)}% of final',
                style: context.text.bodySmall?.copyWith(color: p.muted),
              ),
              const SizedBox(height: 8),
              SlimProgress(
                value: (grade.percentage / 100).clamp(0, 1).toDouble(),
                color: grade.hasValidScores ? p.accent : p.danger,
              ),
            ],
            const SizedBox(height: 4),
            for (final a in records)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(a.title),
                subtitle: Text(
                  '${_num(a.score)} / ${_num(a.total)} · '
                  '${a.percentage.toStringAsFixed(1)}%'
                  ' · ${a.recordedAt.toLocal().toString().split(' ').first}'
                  '${a.notes.isEmpty ? '' : ' · ${a.notes}'}',
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'edit') await _addAssessment(cat, a);
                    if (v == 'delete') await _deleteAssessment(a);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: () => _addAssessment(cat),
                  icon: const Icon(Icons.add_rounded),
                  label: Text('Add ${cat.name} score'),
                ),
                TextButton.icon(
                  onPressed: () => _targetScore(cat),
                  icon: const Icon(Icons.flag_outlined),
                  label: const Text('Target score'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
