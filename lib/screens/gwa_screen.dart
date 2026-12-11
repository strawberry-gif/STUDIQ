import 'package:flutter/material.dart';

import '../core/design.dart';
import '../data/models.dart';
import '../state/app_controller.dart';
import '../services/gwa_target_calculator.dart';
import '../widgets/ui.dart';

class _GwaData {
  const _GwaData({required this.semesters, required this.subjects});

  final List<Semester> semesters;
  final List<GradedSubject> subjects;

  List<GradedSubject> forSemester(int id) =>
      subjects.where((s) => s.semesterId == id).toList();
}

class GwaScreen extends StatefulWidget {
  const GwaScreen({super.key});

  @override
  State<GwaScreen> createState() => _GwaScreenState();
}

class _GwaScreenState extends State<GwaScreen> {
  int? _selectedId;

  Future<_GwaData> _load(AppController c) async => _GwaData(
    semesters: await c.repo.listSemesters(),
    subjects: await c.repo.allSubjects(),
  );

  Future<void> _addSemester(AppController c) async {
    final name = await promptText(
      context,
      title: 'New semester',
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
          title: 'Rename semester',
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
          title: 'Delete semester?',
          message: 'All subjects in "${semester.name}" will be removed.',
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
    final units = TextEditingController(
      text: subject == null ? '' : _num(subject.units),
    );
    final grade = TextEditingController(
      text: subject?.grade == null ? '' : _num(subject!.grade!),
    );
    var automatic = subject?.autoGrade ?? false;
    final formKey = GlobalKey<FormState>();
    double? parse(String? v) =>
        double.tryParse((v ?? '').trim().replaceAll(',', '.'));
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
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Compute grade from criteria'),
                    subtitle: const Text(
                      'Needs a transmutation table in Profile',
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
                            final n = parse(v);
                            if (n == null) return 'Enter units';
                            if (n <= 0 || n > 12) return '0 to 12';
                            return null;
                          },
                        ),
                      ),
                      if (!automatic) const SizedBox(width: 12),
                      if (!automatic)
                        Expanded(
                          child: TextFormField(
                            controller: grade,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Grade',
                              helperText:
                                  '${_num(scale.min)} to ${_num(scale.max)}',
                            ),
                            validator: (v) {
                              final n = parse(v);
                              if (n == null) return 'Enter grade';
                              if (!scale.isValid(n)) {
                                return '${_num(scale.min)} to ${_num(scale.max)}';
                              }
                              return null;
                            },
                          ),
                        ),
                    ],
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
                      child: const Text('Save'),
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
      await c.repo.saveSubject(
        GradedSubject(
          id: subject?.id,
          semesterId: semesterId,
          name: name.text.trim(),
          units: parse(units.text)!,
          grade: automatic ? subject?.grade : parse(grade.text),
          autoGrade: automatic,
        ),
      );
      await c.repo.syncAutoGrades(c.transmutationTable);
      c.bump();
    }
    name.dispose();
    units.dispose();
    grade.dispose();
  }

  String _num(double v) => v == v.roundToDouble() && v.abs() >= 10
      ? v.toInt().toString()
      : v.toString();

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
          subtitle: c.gradeScale.name,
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
                      message: 'Add a semester, then enter your subjects, units and grades.',
                      actionLabel: 'Add semester',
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
    final units = GwaCalculator.totalUnits(subjects);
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
              label: 'Semester',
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
                'Best: ${best.name} (${scale.format(best.grade!)})   ·   Lowest: ${worst.name} (${scale.format(worst.grade!)})',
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
          '$excluded incomplete subject(s) are left out of GWA. Each needs weights totaling 100%, a score in every criterion and a transmutation table.',
          style: context.text.bodySmall?.copyWith(color: p.muted),
        ),
      if (subjects.isEmpty)
        AppCard(
          child: Text(
            'No subjects in this semester yet. Tap Subject to add one.',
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
                          '${_num(s.units)} units',
                          style: context.text.bodySmall?.copyWith(
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    s.grade == null ? 'Incomplete' : scale.format(s.grade!),
                    style: context.text.titleLarge?.copyWith(
                      color: s.grade == null || scale.isPassing(s.grade!)
                          ? p.ink
                          : p.danger,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    onPressed: () async {
                      final ok = await confirmAction(
                        context,
                        title: 'Delete subject?',
                        message: 'Remove ${s.name} from this semester.',
                        confirmLabel: 'Delete',
                        destructive: true,
                      );
                      if (!ok) return;
                      await c.repo.deleteSubject(s.id!);
                      c.bump();
                    },
                    icon: Icon(Icons.delete_outline_rounded, color: p.faint),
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
                    value: _num(GwaCalculator.totalUnits(data.subjects)),
                  ),
                ),
              ],
            ),
            if (bestSemester != null) ...[
              const SizedBox(height: 12),
              Text(
                'Best semester: ${bestSemester.name} (${scale.format(perSemester[bestSemester]!)})',
                style: context.text.bodySmall?.copyWith(color: p.muted),
              ),
            ],
          ],
        ),
      ),
      const SectionLabel('All semesters'),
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
  List<GradeCategory> _categories = [];
  Map<int, List<GradeAssessment>> _records = {};
  double? _weighted;

  double get _weightTotal => _categories.fold(0, (v, c) => v + c.weight);

  @override
  void initState() {
    super.initState();
    _load();
  }

  static double? _parse(String? value) =>
      double.tryParse((value ?? '').trim().replaceAll(',', '.'));

  String _num(double n) => n.toStringAsFixed(n == n.roundToDouble() ? 0 : 2);

  Future<void> _load() async {
    final repo = widget.controller.repo;
    final cats = await repo.categoriesForSubject(widget.subject.id!);
    final records = <int, List<GradeAssessment>>{};
    final grades = <CategoryGrade>[];
    for (final cat in cats) {
      final list = await repo.assessmentsForCategory(cat.id!);
      records[cat.id!] = list;
      grades.add(CategoryGrade(category: cat, assessments: list));
    }
    if (!mounted) return;
    final weighted = GradeCalculator.weightedPercentage(grades);
    await widget.controller.repo.syncAutoGrades(
      widget.controller.transmutationTable,
      subjectId: widget.subject.id,
    );
    widget.controller.bump();
    if (!mounted) return;
    setState(() {
      _categories = cats;
      _records = records;
      _weighted = weighted;
      _loading = false;
    });
  }

  Future<void> _editCategory(GradeCategory? category) async {
    final name = TextEditingController(text: category?.name ?? '');
    final weight = TextEditingController(
      text: category == null ? '' : _num(category.weight),
    );
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          category == null ? 'Add grading category' : 'Edit category',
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
                  decoration: const InputDecoration(labelText: 'Category name'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: weight,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Weight (%)'),
                  validator: (v) {
                    final n = _parse(v);
                    return n == null || n < 0 || n > 100 ? 'Enter 0-100' : null;
                  },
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
                          if (n == null || n < 0) return 'Invalid score';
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
                          labelText: 'Total points',
                        ),
                        validator: (v) {
                          final n = _parse(v);
                          final s = _parse(score.text);
                          if (n == null || n <= 0) return 'Invalid total';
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
                      labelText: 'Target category percentage',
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
                          : 'You need ${neededScore!.toStringAsFixed(1)} / ${(_parse(nextTotal.text) ?? 0).toStringAsFixed(1)} points.',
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

  Future<void> _deleteCategory(GradeCategory category) async {
    final ok = await confirmAction(
      context,
      title: 'Delete category?',
      message: 'All recorded ${category.name} scores will be removed.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await widget.controller.repo.deleteGradeCategory(category.id!);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.subject.name),
        actions: [
          IconButton(
            tooltip: 'Add category',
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
                HeroCard(
                  builder: (context) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Weighted grade', style: context.text.titleSmall),
                      const SizedBox(height: 4),
                      Text(
                        _weighted == null
                            ? '--'
                            : '${_weighted!.toStringAsFixed(2)}%',
                        style: context.text.displayMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _weighted == null
                            ? 'Add custom grading criteria, record an assessment for each, and make the weights total exactly 100%.'
                            : 'Calculated from your category weights and recorded assessment scores.',
                        style: context.text.bodySmall?.copyWith(
                          color: context.palette.muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Pill(
                        _weightTotal <= 100
                            ? 'Weights: ${_weightTotal.toStringAsFixed(1)}% · Remaining: ${(100 - _weightTotal).toStringAsFixed(1)}%'
                            : 'Weights: ${_weightTotal.toStringAsFixed(1)}% · Over by ${(_weightTotal - 100).toStringAsFixed(1)}%',
                        color: (_weightTotal - 100).abs() < 0.000001
                            ? context.palette.success
                            : context.palette.warning,
                      ),
                      if (_weighted != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Builder(
                            builder: (ctx) {
                              final converted = GradeScale.convertPercentage(
                                _weighted!,
                                widget.controller.transmutationTable,
                              );
                              return Pill(
                                converted == null
                                    ? 'Numerical grade: configure a transmutation table'
                                    : 'Numerical grade: ${converted.toStringAsFixed(2)}',
                                color: converted == null
                                    ? context.palette.warning
                                    : context.palette.success,
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                const SectionLabel('Grading criteria'),
                if (_categories.isNotEmpty &&
                    (_weightTotal - 100).abs() >= 0.000001)
                  Text(
                    'Configuration invalid: weights must total exactly 100%.',
                    style: context.text.bodySmall?.copyWith(color: p.warning),
                  ),
                if (_categories.isNotEmpty &&
                    _categories.any(
                      (cat) => (_records[cat.id!] ?? const <GradeAssessment>[])
                          .isEmpty,
                    ))
                  Text(
                    'Incomplete criteria: ${_categories.where((cat) => (_records[cat.id!] ?? const <GradeAssessment>[]).isEmpty).map((cat) => cat.name).join(', ')}',
                    style: context.text.bodySmall?.copyWith(color: p.warning),
                  ),
                if (_categories.isEmpty)
                  EmptyState(
                    icon: Icons.tune_rounded,
                    title: 'Set up this subject',
                    message: 'Add your own grading criteria and percentage weights. Nothing is pre-filled.',
                    actionLabel: 'Add first criterion',
                    onAction: () => _editCategory(null),
                  ),
                for (final cat in _categories) _categoryCard(context, cat),
                const SizedBox(height: 8),
                Text(
                  'Create only the criteria you use for this subject. A final weighted grade appears when every criterion has an assessment and the weights total 100%.',
                  style: context.text.bodySmall?.copyWith(color: p.muted),
                ),
              ],
            ),
    );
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
          name: c.name,
          weight: c.weight,
          sortOrder: i,
        ),
      );
    }
    await _load();
  }

  Widget _categoryCard(BuildContext context, GradeCategory cat) {
    final position = _categories.indexOf(cat);
    final p = context.palette;
    final records = _records[cat.id!] ?? const <GradeAssessment>[];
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
            Text(
              'Recorded: ${records.length} assessment(s)',
              style: context.text.bodySmall?.copyWith(color: p.muted),
            ),
            for (final a in records)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(a.title),
                subtitle: Text(
                  '${_num(a.score)} / ${_num(a.total)} · ${a.percentage.toStringAsFixed(1)}%'
                  ' · ${a.recordedAt.toLocal().toString().split(' ').first}'
                  '${a.notes.isEmpty ? '' : ' · ${a.notes}'}',
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'edit') await _addAssessment(cat, a);
                    if (v == 'delete') {
                      await widget.controller.repo.deleteGradeAssessment(a.id!);
                      await _load();
                    }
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
