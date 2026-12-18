import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/design.dart';
import '../data/models.dart';
import '../state/app_controller.dart';
import '../widgets/ui.dart';
import 'material_screen.dart';
import 'study_screen.dart';

class _HomeData {
  const _HomeData({
    required this.materials,
    required this.currentSemester,
    required this.gwa,
    required this.units,
    required this.subjects,
    required this.todaySessions,
    required this.todayMinutes,
    required this.weekMinutes,
    required this.gameStats,
  });

  final List<MaterialSummary> materials;
  final Semester? currentSemester;
  final double? gwa;
  final double units;
  final List<GradedSubject> subjects;
  final int todaySessions;
  final int todayMinutes;
  final int weekMinutes;
  final StudyAttemptStats gameStats;
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onGoTo});

  final ValueChanged<int> onGoTo;

  Future<_HomeData> _load(AppController c) async {
    final repo = c.repo;
    final materials = await repo.listMaterials();

    await repo.syncAutoGrades(c.transmutationTable);
    final semesters = await repo.listSemesters();
    Semester? current;
    for (final s in semesters) {
      if (s.isCurrent) current = s;
    }
    current ??= semesters.isEmpty ? null : semesters.first;
    double? gwa;
    var units = 0.0;
    var subjects = <GradedSubject>[];
    if (current != null) {
      subjects = await repo.subjectsFor(current.id!);
      gwa = GwaCalculator.gwa(subjects);
      units = subjects.fold<double>(0, (sum, s) => sum + s.units);
    }
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final today = await repo.pomodoroBetween(
      start,
      start.add(const Duration(days: 1)),
    );
    final week = await repo.pomodoroBetween(
      start.subtract(const Duration(days: 6)),
      start.add(const Duration(days: 1)),
    );
    final gameStats = await repo.attemptStats();
    final focusToday = today.where((s) => s.kind == 'focus').toList();
    final focusWeek = week.where((s) => s.kind == 'focus').toList();
    return _HomeData(
      materials: materials,
      currentSemester: current,
      gwa: gwa,
      units: units,
      subjects: subjects,
      todaySessions: focusToday.length,
      todayMinutes: focusToday.fold(0, (sum, s) => sum + s.minutes),
      weekMinutes: focusWeek.fold(0, (sum, s) => sum + s.minutes),
      gameStats: gameStats,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final name = c.userName;
    final now = DateTime.now();
    final greeting = now.hour < 12
        ? 'Good morning'
        : now.hour < 18
        ? 'Good afternoon'
        : 'Good evening';
    return PageScaffold(
      eyebrow: DateFormat('EEEE, MMMM d').format(now),
      title: name.isEmpty ? '$greeting!' : '$greeting, $name!',
      children: [
        Loader<_HomeData>(
          load: () => _load(c),
          builder: (context, data) => _content(context, c, data),
        ),
      ],
    );
  }

  Widget _content(BuildContext context, AppController c, _HomeData data) {
    final p = context.palette;
    final scale = c.gradeScale;
    final goal = c.pomodoro.config.dailyGoal;
    MaterialSummary? continueWith;
    for (final m in data.materials) {
      if (m.itemCount > 0) {
        continueWith = m;
        break;
      }
    }
    final recent = data.materials.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          color: p.accent.withValues(alpha: p.isDark ? .07 : .16),
          child: Row(
            children: [
              SizedBox(
                width: 86,
                height: 86,
                child: Image.asset(
                  'assets/images/studiq_owl.webp',
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: p.surfaceStrong,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your study buddy is here!',
                        style: context.text.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Small steps today, big progress tomorrow.',
                        style: context.text.bodySmall?.copyWith(color: p.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _QuickAction(
                icon: Icons.upload_file_rounded,
                label: 'Upload',
                onTap: () async {
                  onGoTo(1);
                  await importFromPicker(context);
                },
              ),
            ),
            Expanded(
              child: _QuickAction(
                icon: Icons.play_arrow_rounded,
                label: 'Study',
                onTap: () => onGoTo(1),
              ),
            ),
            Expanded(
              child: _QuickAction(
                icon: Icons.timer_outlined,
                label: 'Focus',
                onTap: () => onGoTo(2),
              ),
            ),
            Expanded(
              child: _QuickAction(
                icon: Icons.calculate_outlined,
                label: 'Grades',
                onTap: () => onGoTo(3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: AppCard(
                  onTap: () => onGoTo(3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Caption('Current GWA'),
                      const SizedBox(height: 8),
                      Text(
                        data.gwa == null ? '--' : scale.format(data.gwa!),
                        style: context.text.displayMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        data.currentSemester == null
                            ? 'Add a term to begin'
                            : '${data.currentSemester!.name}  ·  '
                                  '${data.subjects.length} subjects  ·  '
                                  '${_units(data.units)} units',
                        style: context.text.bodySmall?.copyWith(color: p.muted),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppCard(
                  onTap: () => onGoTo(2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Caption('Focus today'),
                      const SizedBox(height: 8),
                      Text(
                        '${data.todaySessions}/$goal',
                        style: context.text.displayMedium,
                      ),
                      const SizedBox(height: 8),
                      SlimProgress(
                        value: goal == 0 ? 0 : data.todaySessions / goal,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${data.todayMinutes} min today  ·  '
                        '${data.weekMinutes} min this week',
                        style: context.text.bodySmall?.copyWith(color: p.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          onTap: () => onGoTo(1),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.accentSoft,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.quiz_outlined, color: p.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Study games', style: context.text.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      data.gameStats.attempts == 0
                          ? 'No rounds yet · upload a reviewer to begin'
                          : '${data.gameStats.attempts} rounds  ·  '
                                '${(data.gameStats.accuracy * 100).round()}% accuracy  ·  '
                                '${data.gameStats.correct} correct',
                      style: context.text.bodySmall?.copyWith(color: p.muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.faint),
            ],
          ),
        ),
        if (data.subjects.isNotEmpty) ...[
          SectionLabel(
            'Subject performance',
            trailing: TextButton(
              onPressed: () => onGoTo(3),
              child: const Text('See all'),
            ),
          ),
          AppCard(
            child: Column(
              children: [
                for (var i = 0; i < data.subjects.length && i < 4; i++) ...[
                  if (i > 0) const Divider(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              data.subjects[i].name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleSmall,
                            ),
                            Text(
                              '${_units(data.subjects[i].units)} units',
                              style: context.text.bodySmall?.copyWith(
                                color: p.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        data.subjects[i].grade == null
                            ? 'In progress'
                            : scale.format(data.subjects[i].grade!),
                        style: context.text.titleMedium?.copyWith(
                          color: data.subjects[i].grade == null
                              ? p.muted
                              : scale.isPassing(data.subjects[i].grade!)
                              ? p.ink
                              : p.danger,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
        if (continueWith != null) ...[
          const SectionLabel('Continue studying'),
          _MaterialTile(material: continueWith, highlight: true),
        ],
        SectionLabel(
          'Recent materials',
          trailing: recent.isEmpty
              ? null
              : TextButton(
                  onPressed: () => onGoTo(1),
                  child: const Text('See all'),
                ),
        ),
        if (recent.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.upload_file_rounded,
              title: 'No study materials yet',
              message: 'Upload a PDF, DOCX or TXT reviewer and STUDIQ will turn it into flashcards and quizzes.',
              actionLabel: 'Upload a reviewer',
              onAction: () async {
                onGoTo(1);
                await importFromPicker(context);
              },
            ),
          )
        else
          for (final m in recent) ...[
            _MaterialTile(material: m),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  String _units(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: p.surfaceStrong.withValues(alpha: p.isDark ? 0.08 : 0.95),
              borderRadius: BorderRadius.circular(18),
              boxShadow: context.softShadow,
            ),
            child: Icon(icon, color: p.accent),
          ),
          const SizedBox(height: 7),
          Text(label, style: context.text.labelMedium),
        ],
      ),
    );
  }
}

class _MaterialTile extends StatelessWidget {
  const _MaterialTile({required this.material, this.highlight = false});

  final MaterialSummary material;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AppCard(
      color: highlight ? p.accentSoft : null,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MaterialScreen(materialId: material.id),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: highlight ? p.surfaceStrong : p.accentSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.description_outlined, color: p.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  material.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '${material.itemCount} activities  ·  ${(material.mastery * 100).round()}% known',
                  style: context.text.bodySmall?.copyWith(color: p.muted),
                ),
                const SizedBox(height: 8),
                SlimProgress(value: material.mastery),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, color: p.faint),
        ],
      ),
    );
  }
}
