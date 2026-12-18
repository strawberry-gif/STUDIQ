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

class GwaScreen extends StatefulWidget {
  const GwaScreen({super.key});

  @override
  State<GwaScreen> createState() => _GwaScreenState();
}

class _GwaScreenState extends State<GwaScreen> {
  int? _selectedId;

  static double? _parse(String? value) {
    final parsed = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
    return parsed != null && parsed.isFinite ? parsed : null;
  }

  String _num(double v) => v == v.roundToDouble() && v.abs() >= 10
      ? v.toInt().toString()
      : v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2);

  Future<_GwaData> _load(AppController c) async {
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
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subject == null ? 'Add subject' : 'Edit subject',
                    style: ctx.text.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Subject name',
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
                      decoration: const InputDecoration(
                        labelText: 'First grading period',
                        helperText: 'You can add Prelim, Midterm, Final or any custom names later.',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter a period name'
                          : null,
                    ),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Compute grade from criteria'),
                    subtitle: const Text(
                      'Uses the current grading period and your transmutation table.',
                    ),
                    value: automatic,
                    onChanged: (v) => setSheet(() => automatic = v),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: units,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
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
                          color: ctx.palette.muted,
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        if (formKey.currentState!.validate()) {
                          Navigator.pop(ctx, true);
                        }
                      },
                      child: const Text('Save subject'),
                    ),
                  ),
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

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    return Loader<_GwaData>(
      load: () => _load(c),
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
        selected ??= data.semesters.isEmpty ? null : data.semesters.first;
        return PageScaffold(
          title: 'GWA',
          subtitle: '${c.gradeScale.name} · custom weights and periods',
          floating: selected == null
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _editSubject(c, selected!.id!),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Subject'),
                ),
          children: selected == null
              ? [
                  AppCard(
                    child: EmptyState(
                      icon: Icons.calculate_rounded,
                      title: 'Track your GWA',
                      message:
                          'Add a term, then create subjects. Each subject can '
                          'have its own grading periods, criteria and scores.',
                      actionLabel: 'Add term',
                      onAction: () => _addSemester(c),
                    ),
                  ),
                ]
              : _content(context, c, data, selected),
        );
      },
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
    final units = subjects.fold<double>(0, (sum, s) => sum + s.units);
    final passing = gwa != null && scale.isPassing(gwa);
    GradedSubject? best;
    GradedSubject? worst;
    final graded = subjects.where((s) => s.grade != null).toList();
    for (final s in graded) {
      if (best == null || scale.isBetter(s.grade!, best.grade!)) best = s;
      if (worst == null || scale.isBetter(worst.grade!, s.grade!)) worst = s;
    }
    final failed = graded.where((s) => !scale.isPassing(s.grade!)).length;
    final excluded = subjects.length - graded.length;

    final perSemester = <Semester, double?>{
      for (final s in data.semesters)
        s: GwaCalculator.gwa(data.forSemester(s.id!)),
    };
    final cumulative = GwaCalculator.gwa(data.subjects);
    final cumulativeUnits = data.subjects.fold<double>(
      0,
      (sum, s) => sum + s.units,
    );
    Semester? bestSemester;
    for (final entry in perSemester.entries) {
      if (entry.value == null) continue;
      if (bestSemester == null ||
          scale.isBetter(entry.value!, perSemester[bestSemester]!)) {
        bestSemester = entry.key;
      }
    }
    final chronological = data.semesters.reversed.toList();

    return [
      SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final s in data.semesters)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: PillChip(
                  label: s.isCurrent ? '${s.name} (current)' : s.name,
                  selected: s.id == selected.id,
                  onTap: () => setState(() => _selectedId = s.id),
                ),
              ),
            PillChip(
              icon: Icons.add_rounded,
              label: 'Term',
              onTap: () => _addSemester(c),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      HeroCard(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    selected.name,
                    style: context.text.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) => _semesterMenu(v, selected, c),
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'rename', child: Text('Rename')),
                    if (!selected.isCurrent)
                      const PopupMenuItem(
                        value: 'current',
                        child: Text('Set as current'),
                      ),
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
            Text(
              gwa == null ? '--' : scale.format(gwa),
              style: context.text.displayLarge,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Pill('${_num(units)} units'),
                Pill('${subjects.length} subjects'),
                if (gwa != null)
                  Pill(
                    passing ? 'Passing' : 'Below passing',
                    color: passing ? p.success : p.danger,
                    background: passing ? p.successSoft : p.dangerSoft,
                  ),
                if (failed > 0)
                  Pill(
                    '$failed below passing',
                    color: p.warning,
                    background: p.warningSoft,
                  ),
              ],
            ),
            if (best != null && worst != null && graded.length > 1) ...[
              const SizedBox(height: 12),
              Text(
                'Best: ${best.name} (${scale.format(best.grade!)})   ·   '
                'Lowest: ${worst.name} (${scale.format(worst.grade!)})',
                style: context.text.bodySmall?.copyWith(
                  color: context.palette.muted,
                ),
              ),
            ],
          ],
        ),
      ),
      const SectionLabel('Subjects'),
      if (excluded > 0)
        Text(
          '$excluded subject(s) have no final grade yet and are left out of '
          'the GWA. Open a subject to finish its criteria and current period.',
          style: context.text.bodySmall?.copyWith(color: p.muted),
        ),
      if (subjects.isEmpty)
        AppCard(
          child: Text(
            'No subjects in this term yet. Tap Subject to add one.',
            style: context.text.bodyMedium?.copyWith(color: p.muted),
          ),
        )
      else
        for (final s in subjects)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              onTap: () => Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) =>
                          _SubjectGradebook(controller: c, subject: s),
                    ),
                  )
                  .then((_) => c.bump()),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.school_outlined,
                      size: 20,
                      color: p.accent,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.name, style: context.text.titleSmall),
                        const SizedBox(height: 2),
                        Text(
                          _subjectSubtitle(data.overviewFor(s.id!)),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall?.copyWith(
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        s.grade == null ? 'No grade' : scale.format(s.grade!),
                        style: context.text.titleLarge?.copyWith(
                          color: s.grade == null || scale.isPassing(s.grade!)
                              ? p.ink
                              : p.danger,
                        ),
                      ),
                      if (data.overviewFor(s.id!)?.snapshot.finalPercentage !=
                          null)
                        Text(
                          '${_num(data.overviewFor(s.id!)!.snapshot.finalPercentage!)}%',
                          style: context.text.bodySmall?.copyWith(
                            color: p.muted,
                          ),
                        ),
                    ],
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'edit') {
                        await _editSubject(c, s.semesterId, subject: s);
                      }
                      if (v == 'delete') await _deleteSubject(s, c);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit subject')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ],
              ),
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
            if (bestSemester != null) ...[
              const SizedBox(height: 12),
              Text(
                'Best term: ${bestSemester.name} '
                '(${scale.format(perSemester[bestSemester]!)})',
                style: context.text.bodySmall?.copyWith(color: p.muted),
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
                      child: Text(s.name, style: context.text.titleSmall),
                    ),
                    if (trend != null) Icon(trend, color: trendColor, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      value == null ? '--' : scale.format(value),
                      style: context.text.titleMedium,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
    ];
  }

  String _subjectSubtitle(_SubjectOverview? overview) {
    if (overview == null) return 'Set up grading periods';
    final snapshot = overview.snapshot;
    final parts = <String>[
      overview.period.name,
      '${_num(snapshot.weightTotal)}% weight',
    ];
    if (snapshot.state == GradeState.complete) {
      parts.add('complete');
    } else if (snapshot.state == GradeState.noScores) {
      parts.add('no scores yet');
    } else if (snapshot.state == GradeState.empty) {
      parts.add('no criteria');
    } else {
      parts.add('${snapshot.scoredCount}/${snapshot.categories.length} graded');
    }
    return parts.join('  ·  ');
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
          style: context.text.bodySmall?.copyWith(color: context.palette.muted),
        ),
      ],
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
        .fold<double>(0, (sum, c) => sum + c.weight);
    final rawRemaining = 100 - otherWeight;
    final allowance = rawRemaining < 0 ? (category?.weight ?? 0) : rawRemaining;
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
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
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
                        '${_num(allowance.clamp(0, 100).toDouble())}% '
                        'of 100%',
                  ),
                  validator: (v) {
                    final n = _parse(v);
                    if (n == null || n < 0) return 'Enter 0 or more';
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
                _snapshot.state != GradeState.invalidScores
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
                      'Configuration invalid: weights must total exactly 100%. '
                      'Final grade calculation is paused until they do.',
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
      return 'Weights total ${_num(snapshot.weightTotal)}%. Make them total '
          '100% to unlock the final weighted grade.';
    }
    if (snapshot.state == GradeState.invalidScores) {
      return 'Some scores are invalid. The weighted grade is paused.';
    }
    if (snapshot.state == GradeState.noScores) {
      return 'No scores recorded in this period yet.';
    }
    if (finalPercentage != null) {
      return 'Complete: every criterion has a valid score and the weights '
          'total 100%.';
    }
    return 'Known contribution so far: '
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
