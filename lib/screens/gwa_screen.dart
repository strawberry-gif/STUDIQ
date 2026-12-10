import 'package:flutter/material.dart';

import '../core/design.dart';
import '../data/models.dart';
import '../state/app_controller.dart';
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
      text: subject == null ? '' : _num(subject.grade),
    );
    final formKey = GlobalKey<FormState>();
    double? parse(String? v) =>
        double.tryParse((v ?? '').trim().replaceAll(',', '.'));
    final saved = await showModalBottomSheet<bool>(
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
                decoration: const InputDecoration(labelText: 'Subject name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter a subject name' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: units,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Units'),
                      validator: (v) {
                        final n = parse(v);
                        if (n == null) return 'Enter units';
                        if (n <= 0 || n > 12) return '0 to 12';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: grade,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Grade',
                        helperText: '${_num(scale.min)} to ${_num(scale.max)}',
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
    );
    if (saved == true) {
      await c.repo.saveSubject(
        GradedSubject(
          id: subject?.id,
          semesterId: semesterId,
          name: name.text.trim(),
          units: parse(units.text)!,
          grade: parse(grade.text)!,
        ),
      );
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
                      message:
                          'Add a semester, then enter your subjects, units and grades.',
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
    for (final s in subjects) {
      if (best == null || scale.isBetter(s.grade, best.grade)) best = s;
      if (worst == null || scale.isBetter(worst.grade, s.grade)) worst = s;
    }
    final failed = subjects.where((s) => !scale.isPassing(s.grade)).length;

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
      AppCard(
        child: Column(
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
            if (best != null && worst != null && subjects.length > 1) ...[
              const SizedBox(height: 12),
              Text(
                'Best: ${best.name} (${scale.format(best.grade)})   ·   Lowest: ${worst.name} (${scale.format(worst.grade)})',
                style: context.text.bodySmall?.copyWith(color: p.muted),
              ),
            ],
          ],
        ),
      ),
      const SectionLabel('Subjects'),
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
              onTap: () => _editSubject(c, selected.id!, subject: s),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.name, style: context.text.titleSmall),
                        const SizedBox(height: 2),
                        Text(
                          '${_num(s.units)} units',
                          style: context.text.bodySmall?.copyWith(color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    scale.format(s.grade),
                    style: context.text.titleLarge?.copyWith(
                      color: scale.isPassing(s.grade) ? p.ink : p.danger,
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
              trend = better ? Icons.trending_up_rounded : Icons.trending_down_rounded;
              trendColor = better ? p.success : p.danger;
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                onTap: () => setState(() => _selectedId = s.id),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
