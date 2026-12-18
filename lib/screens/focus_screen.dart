import 'dart:async';

import 'package:flutter/material.dart';

import '../core/design.dart';
import '../data/models.dart';
import '../state/app_controller.dart';
import '../state/pomodoro_controller.dart';
import '../widgets/ui.dart';

class _FocusData {
  const _FocusData({required this.week, required this.history});

  final List<PomodoroSession> week;
  final List<PomodoroSession> history;
}

class FocusScreen extends StatelessWidget {
  const FocusScreen({super.key});

  Future<_FocusData> _load(AppController c) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final week = await c.repo.pomodoroBetween(
      today.subtract(const Duration(days: 6)),
      today.add(const Duration(days: 1)),
    );
    final history = (await c.repo.pomodoroHistory(limit: 80))
        .where((session) => session.kind == 'focus')
        .take(40)
        .toList();
    return _FocusData(week: week, history: history);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    return PageScaffold(
      title: 'Focus',
      subtitle: 'One session at a time.',
      actions: [
        CircleButton(
          tooltip: 'Timer settings',
          onTap: () => _openSettings(context, c),
          icon: Icons.tune_rounded,
        ),
      ],
      children: [
        Loader<List<GradedSubject>>(
          load: () => c.repo.allSubjects(),
          builder: (context, subjects) => ListenableBuilder(
            listenable: c.pomodoro,
            builder: (context, _) =>
                _TimerCard(controller: c.pomodoro, subjects: subjects),
          ),
        ),
        Loader<_FocusData>(
          load: () => _load(c),
          builder: (context, data) => _stats(context, c, data),
        ),
      ],
    );
  }

  Widget _stats(BuildContext context, AppController c, _FocusData data) {
    final p = context.palette;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final goal = c.pomodoro.config.dailyGoal;
    final focusWeek = data.week.where((s) => s.kind == 'focus').toList();
    final todays = focusWeek
        .where((s) => !s.completedAt.isBefore(today))
        .toList();
    final minutes = todays.fold<int>(0, (sum, s) => sum + s.minutes);
    final perDay = <int, int>{};
    for (final s in focusWeek) {
      final d = DateTime(
        s.completedAt.year,
        s.completedAt.month,
        s.completedAt.day,
      );
      final offset = today.difference(d).inDays;
      perDay[offset] = (perDay[offset] ?? 0) + s.minutes;
    }
    final maxMinutes = perDay.values.fold<int>(0, (a, b) => a > b ? a : b);
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    final grouped = <String, List<PomodoroSession>>{};
    for (final s in data.history) {
      grouped.putIfAbsent(relativeDay(s.completedAt), () => []).add(s);
    }
    final weekMinutes = focusWeek.fold<int>(0, (sum, s) => sum + s.minutes);
    final bySubject = <String, int>{};
    for (final s in focusWeek) {
      final name = s.subjectName.trim().isEmpty
          ? 'No subject'
          : s.subjectName.trim();
      bySubject[name] = (bySubject[name] ?? 0) + s.minutes;
    }
    final subjectRows = bySubject.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('Today'),
        HeroCard(
          builder: (context) => Column(
            children: [
              Row(
                children: [
                  _Metric(value: '${todays.length}/$goal', label: 'Sessions'),
                  _Metric(value: '$minutes', label: 'Minutes focused'),
                ],
              ),
              const SizedBox(height: 12),
              SlimProgress(value: goal == 0 ? 0 : todays.length / goal),
            ],
          ),
        ),
        const SectionLabel('Last 7 days'),
        AppCard(
          child: Column(
            children: [
              SizedBox(
                height: 110,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 6; i >= 0; i--)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              '${perDay[i] ?? 0}',
                              style: context.text.labelSmall?.copyWith(
                                color: p.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              height: maxMinutes == 0
                                  ? 4
                                  : 4 + 56 * ((perDay[i] ?? 0) / maxMinutes),
                              margin: const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: i == 0 ? p.accent : p.accentSoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              labels[today.subtract(Duration(days: i)).weekday -
                                  1],
                              style: context.text.labelSmall,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '$weekMinutes minutes focused this week · '
                  '${focusWeek.length} sessions',
                  style: context.text.bodySmall?.copyWith(color: p.muted),
                ),
              ),
            ],
          ),
        ),
        if (subjectRows.isNotEmpty) ...[
          const SectionLabel('This week by subject'),
          AppCard(
            child: Column(
              children: [
                for (var i = 0; i < subjectRows.length && i < 6; i++) ...[
                  if (i > 0) const Divider(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          subjectRows[i].key,
                          style: context.text.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${subjectRows[i].value} min',
                        style: context.text.bodyMedium?.copyWith(
                          color: p.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
        const SectionLabel('Completed sessions'),
        if (data.history.isEmpty)
          AppCard(
            child: Text(
              'Finished focus sessions will appear here.',
              style: context.text.bodyMedium?.copyWith(color: p.muted),
            ),
          )
        else
          for (final entry in grouped.entries) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 6, top: 4),
              child: Text(entry.key, style: context.text.labelMedium),
            ),
            for (final s in entry.value)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: p.success,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${s.minutes} min focus',
                              style: context.text.titleSmall,
                            ),
                            if (s.subjectName.trim().isNotEmpty)
                              Text(
                                s.subjectName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodySmall?.copyWith(
                                  color: p.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        TimeOfDay.fromDateTime(s.completedAt).format(context),
                        style: context.text.bodySmall?.copyWith(color: p.muted),
                      ),
                    ],
                  ),
                ),
              ),
          ],
      ],
    );
  }

  Future<void> _openSettings(BuildContext context, AppController c) async {
    var config = c.pomodoro.config;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Widget row(
            String label,
            int value,
            int min,
            int max,
            String suffix,
            ValueChanged<int> onChanged,
          ) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(child: Text(label, style: ctx.text.bodyLarge)),
                  IconButton.outlined(
                    onPressed: value <= min
                        ? null
                        : () => setSheet(() => onChanged(value - 1)),
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  SizedBox(
                    width: 74,
                    child: Text(
                      '$value$suffix',
                      textAlign: TextAlign.center,
                      style: ctx.text.titleSmall,
                    ),
                  ),
                  IconButton.outlined(
                    onPressed: value >= max
                        ? null
                        : () => setSheet(() => onChanged(value + 1)),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            );
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              20 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Timer settings', style: ctx.text.titleLarge),
                  const SizedBox(height: 8),
                  row(
                    'Focus',
                    config.focus,
                    1,
                    180,
                    ' min',
                    (v) => config = config.copyWith(focus: v),
                  ),
                  row(
                    'Short break',
                    config.shortBreak,
                    1,
                    60,
                    ' min',
                    (v) => config = config.copyWith(shortBreak: v),
                  ),
                  row(
                    'Long break',
                    config.longBreak,
                    1,
                    120,
                    ' min',
                    (v) => config = config.copyWith(longBreak: v),
                  ),
                  row(
                    'Sessions before long break',
                    config.cycle,
                    2,
                    10,
                    '',
                    (v) => config = config.copyWith(cycle: v),
                  ),
                  row(
                    'Daily goal',
                    config.dailyGoal,
                    1,
                    20,
                    '',
                    (v) => config = config.copyWith(dailyGoal: v),
                  ),
                  const Divider(height: 24),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Completion sound'),
                    value: config.sound,
                    onChanged: (v) =>
                        setSheet(() => config = config.copyWith(sound: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Android notifications'),
                    subtitle: const Text(
                      'Alert when a session ends, including while the app is minimized.',
                    ),
                    value: config.notificationsEnabled,
                    onChanged: (v) async {
                      if (v) {
                        final granted = await c.notifications
                            .requestPermission();
                        if (!granted) {
                          if (ctx.mounted) {
                            showMessage(
                              ctx,
                              'Notification permission was not granted.',
                            );
                          }
                          return;
                        }
                        await c.notifications.requestExactAlarmPermission();
                      } else {
                        await c.notifications.cancelTimer();
                      }
                      setSheet(
                        () => config = config.copyWith(notificationsEnabled: v),
                      );
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Vibration'),
                    value: config.vibration,
                    onChanged: (v) =>
                        setSheet(() => config = config.copyWith(vibration: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Automatically start next session'),
                    value: config.autoStart,
                    onChanged: (v) =>
                        setSheet(() => config = config.copyWith(autoStart: v)),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await c.setPomodoroConfig(config);
                      },
                      child: const Text('Save'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: context.text.headlineMedium),
          const SizedBox(height: 2),
          Text(
            label,
            style: context.text.bodySmall?.copyWith(
              color: context.palette.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimerCard extends StatelessWidget {
  const _TimerCard({required this.controller, required this.subjects});

  final PomodoroController controller;
  final List<GradedSubject> subjects;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = AppScope.read(context);
    final t = controller;
    final color = t.isBreak ? p.success : p.accent;
    final doneInCycle = t.cycleCount % t.config.cycle;
    final selectedSubject = subjects.any((s) => s.id == t.subjectId)
        ? t.subjectId
        : null;
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          PillSegments<PomodoroPhase>(
            options: [
              for (final phase in PomodoroPhase.values)
                PillOption(phase, phase.label),
            ],
            selected: t.phase,
            onChanged: t.running ? null : t.setPhase,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            decoration: BoxDecoration(
              color: p.accentSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(Icons.school_outlined, size: 18, color: p.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      isExpanded: true,
                      value: selectedSubject,
                      hint: Text(
                        subjects.isEmpty
                            ? 'Add a subject to tag focus time'
                            : 'Study subject (optional)',
                        style: context.text.bodySmall?.copyWith(color: p.muted),
                      ),
                      items: [
                        for (final subject in subjects)
                          DropdownMenuItem(
                            value: subject.id,
                            child: Text(
                              subject.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: t.running || subjects.isEmpty
                          ? null
                          : (id) {
                              if (id == null) {
                                t.setSubject(null, '');
                              } else {
                                final subject = subjects.firstWhere(
                                  (s) => s.id == id,
                                );
                                t.setSubject(subject.id, subject.name);
                              }
                            },
                    ),
                  ),
                ),
                if (t.subjectId != null && !t.running)
                  IconButton(
                    tooltip: 'Clear subject',
                    onPressed: () => t.setSubject(null, ''),
                    icon: Icon(Icons.close_rounded, size: 18, color: p.muted),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: 240,
            height: 240,
            child: CustomPaint(
              painter: RingPainter(
                progress: t.progress,
                track: p.accentSoft,
                color: color,
                stroke: 14,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatDuration(t.remainingSeconds),
                      style: context.text.displayLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.running
                          ? t.phase.label
                          : t.hasStarted
                          ? 'Paused'
                          : 'Ready',
                      style: context.text.bodyMedium?.copyWith(color: p.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < t.config.cycle; i++)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < doneInCycle ? p.accent : p.accentSoft,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    if (!t.running) {
                      unawaited(() async {
                        final granted = await c.notifications
                            .requestPermission();
                        if (granted) {
                          await c.notifications.requestExactAlarmPermission();
                        }
                      }());
                    }
                    t.toggle();
                  },
                  icon: Icon(
                    t.running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(
                    t.running
                        ? 'Pause'
                        : t.hasStarted
                        ? 'Resume'
                        : 'Start',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.outlined(
                tooltip: 'Reset',
                onPressed: t.hasStarted ? t.reset : null,
                icon: const Icon(Icons.restart_alt_rounded),
              ),
              const SizedBox(width: 6),
              IconButton.outlined(
                tooltip: t.isBreak ? 'Skip break' : 'Skip to break',
                onPressed: t.skipPhase,
                icon: const Icon(Icons.skip_next_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
