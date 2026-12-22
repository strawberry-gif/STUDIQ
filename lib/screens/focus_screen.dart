import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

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

const _focusInk = Color(0xFFF4F5FB);
const _focusMuted = Color(0xFFB4BDE0);
const _focusAccent = Color(0xFF63D0CC);
const _focusCardColor = Color(0x14FFFFFF);
const _focusCardBorder = Color(0x30FFFFFF);

Decoration _focusCardDecoration({double radius = AppRadius.card}) => BoxDecoration(
  color: _focusCardColor,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: _focusCardBorder),
  boxShadow: [
    BoxShadow(
      color: Colors.white.withValues(alpha: 0.07),
      offset: const Offset(0, 1),
      blurRadius: 0,
    ),
    BoxShadow(
      color: const Color(0xFF060A18).withValues(alpha: 0.48),
      offset: const Offset(8, 14),
      blurRadius: 26,
      spreadRadius: -8,
    ),
  ],
);

Widget _focusCard({
  required Widget child,
  EdgeInsetsGeometry padding = const EdgeInsets.all(18),
  EdgeInsetsGeometry margin = const EdgeInsets.only(bottom: 14),
  VoidCallback? onTap,
}) {
  final body = Padding(padding: padding, child: child);
  return Container(
    margin: margin,
    decoration: _focusCardDecoration(),
    clipBehavior: Clip.antiAlias,
    child: Material(
      color: Colors.transparent,
      child: onTap == null
          ? body
          : InkWell(
              onTap: onTap,
              splashColor: _focusAccent.withValues(alpha: 0.08),
              highlightColor: _focusAccent.withValues(alpha: 0.05),
              child: body,
            ),
    ),
  );
}

/// Dark radial focus backdrop with a subtle 34px dot grid.
class _FocusBackdrop extends StatelessWidget {
  const _FocusBackdrop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.4),
          radius: 1.15,
          colors: [Color(0xFF33457F), Color(0xFF1B2444), Color(0xFF10152C)],
          stops: [0, 0.55, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: _DotPainter())),
          ),
          child,
        ],
      ),
    );
  }
}

class _DotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const gap = 34.0;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.11);
    for (var y = gap / 2; y < size.height; y += gap) {
      for (var x = gap / 2; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1.0, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotPainter oldDelegate) => false;
}

class FocusScreen extends StatelessWidget {
  const FocusScreen({super.key, this.onProfile});

  final VoidCallback? onProfile;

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

  Future<void> _openSettings(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const TimerSettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.dark(),
      child: Builder(
        builder: (context) {
          final c = AppScope.of(context);
          return Scaffold(
            backgroundColor: const Color(0xFF10152C),
            body: _FocusBackdrop(
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    AppHeader(onProfile: onProfile),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 110),
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Focus',
                                      style: context.text.headlineLarge
                                          ?.copyWith(
                                            fontSize: 28,
                                            color: _focusInk,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'One session at a time.',
                                      style: context.text.bodyMedium?.copyWith(
                                        fontSize: 13.5,
                                        color: _focusMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ClayIconButton(
                                icon: Icons.tune_rounded,
                                tooltip: 'Timer settings',
                                color: _focusInk,
                                background: _focusCardColor,
                                onTap: () => _openSettings(context),
                              ),
                            ],
                          ),
                          Loader<List<GradedSubject>>(
                            load: () => c.repo.allSubjects(),
                            builder: (context, subjects) => ListenableBuilder(
                              listenable: c.pomodoro,
                              builder: (context, _) => _TimerPanel(
                                controller: c.pomodoro,
                                controllerApp: c,
                                subjects: subjects,
                              ),
                            ),
                          ),
                          Loader<_FocusData>(
                            load: () => _load(c),
                            builder: (context, data) =>
                                _FocusStats(controller: c.pomodoro, data: data),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TimerPanel extends StatelessWidget {
  const _TimerPanel({
    required this.controller,
    required this.controllerApp,
    required this.subjects,
  });

  final PomodoroController controller;
  final AppController controllerApp;
  final List<GradedSubject> subjects;

  String get _phaseLabel => switch (controller.phase) {
    PomodoroPhase.focus => 'FOCUS',
    PomodoroPhase.shortBreak => 'SHORT BREAK',
    PomodoroPhase.longBreak => 'LONG BREAK',
  };

  @override
  Widget build(BuildContext context) {
    final t = controller;
    final remaining = t.remainingSeconds;
    final stateText = t.running
        ? 'Stay with it'
        : remaining >= t.totalSeconds
        ? 'Tap start when ready'
        : 'Paused';
    final selectedSubject = subjects.any((s) => s.id == t.subjectId)
        ? t.subjectId
        : null;
    final buttonLabel = t.running ? 'Pause' : 'Start ${t.phase.label}';
    return Padding(
      padding: const EdgeInsets.only(top: 30, bottom: 2),
      child: Column(
        children: [
          SizedBox(
            width: 250,
            height: 250,
            child: _ConicRing(
              progress: t.progress,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _phaseLabel,
                    style: const TextStyle(
                      fontFamily: AppTheme.font,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6,
                      color: _focusAccent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatDuration(remaining),
                    style: const TextStyle(
                      fontFamily: AppTheme.font,
                      fontSize: 52,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -2,
                      fontFeatures: [FontFeature.tabularFigures()],
                      color: _focusInk,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    stateText,
                    style: const TextStyle(
                      fontFamily: AppTheme.font,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: _focusMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          _SubjectPicker(
            controller: t,
            subjects: subjects,
            selected: selectedSubject,
          ),
          const SizedBox(height: 16),
          ClayButton(
            label: buttonLabel,
            height: 56,
            onTap: () {
              if (!t.running) {
                unawaited(() async {
                  final granted = await controllerApp.notifications
                      .requestPermission();
                  if (granted) {
                    await controllerApp.notifications
                        .requestExactAlarmPermission();
                  }
                }());
              }
              t.toggle();
            },
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ClayLink(
                label: 'Reset',
                color: t.hasStarted
                    ? _focusAccent
                    : _focusMuted.withValues(alpha: 0.6),
                onTap: t.hasStarted ? t.reset : null,
              ),
              const SizedBox(width: 26),
              ClayLink(label: 'Skip', color: _focusAccent, onTap: t.skipPhase),
            ],
          ),
        ],
      ),
    );
  }
}

/// Outer conic timer ring (gold progress over a teal track) with the dark
/// recessed inner dial.
class _ConicRing extends StatelessWidget {
  const _ConicRing({required this.progress, required this.child});

  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = progress.clamp(0.0, 1.0);
    const gold = Color(0xFFF2B63D);
    const teal = Color(0xFF2A9D9F);
    final Gradient gradient;
    if (p <= 0) {
      gradient = const LinearGradient(colors: [teal, teal]);
    } else if (p >= 1) {
      gradient = const LinearGradient(colors: [gold, gold]);
    } else {
      gradient = SweepGradient(
        endAngle: 2 * math.pi,
        transform: const GradientRotation(-math.pi / 2),
        colors: const [gold, gold, teal, teal],
        stops: [0, p, p, 1],
      );
    }
    return Container(
      width: 250,
      height: 250,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: gradient,
        boxShadow: [
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.24),
            offset: const Offset(2, 3),
            blurRadius: 5,
          ),
          BoxShadow(
            color: const Color(0xFF060A18).withValues(alpha: 0.58),
            offset: const Offset(10, 18),
            blurRadius: 30,
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF1B2444),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF060A18).withValues(alpha: 0.62),
              offset: const Offset(6, 8),
              blurRadius: 16,
            ),
          ],
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _SubjectPicker extends StatelessWidget {
  const _SubjectPicker({
    required this.controller,
    required this.subjects,
    required this.selected,
  });

  final PomodoroController controller;
  final List<GradedSubject> subjects;
  final int? selected;

  @override
  Widget build(BuildContext context) {
    final enabled = !controller.running && subjects.isNotEmpty;
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: _focusCardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _focusCardBorder),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.school_outlined,
            size: 18,
            color: _focusAccent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                isExpanded: true,
                isDense: true,
                value: selected,
                dropdownColor: const Color(0xFF1D2648),
                icon: const Icon(
                  Icons.expand_more_rounded,
                  color: _focusMuted,
                  size: 20,
                ),
                hint: Text(
                  subjects.isEmpty
                      ? 'Add a subject to tag focus time'
                      : 'Study subject (optional)',
                  style: const TextStyle(
                    fontFamily: AppTheme.font,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _focusMuted,
                  ),
                ),
                style: const TextStyle(
                  fontFamily: AppTheme.font,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _focusInk,
                ),
                items: [
                  for (final subject in subjects)
                    DropdownMenuItem<int>(
                      value: subject.id,
                      child: Text(
                        subject.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: enabled
                    ? (id) {
                        if (id == null) {
                          controller.setSubject(null, '');
                        } else {
                          final subject = subjects.firstWhere((s) => s.id == id);
                          controller.setSubject(subject.id, subject.name);
                        }
                      }
                    : null,
              ),
            ),
          ),
          if (controller.subjectId != null && !controller.running)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => controller.setSubject(null, ''),
              child: const Padding(
                padding: EdgeInsets.only(left: 6),
                child: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: _focusMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FocusStats extends StatelessWidget {
  const _FocusStats({required this.controller, required this.data});

  final PomodoroController controller;
  final _FocusData data;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final goal = controller.config.dailyGoal;
    final focusWeek = data.week.where((s) => s.kind == 'focus').toList();
    final todays = focusWeek
        .where((s) => !s.completedAt.isBefore(today))
        .toList();
    final minutes = todays.fold<int>(0, (sum, s) => sum + s.minutes);
    final perDayMinutes = <int>[0, 0, 0, 0, 0, 0, 0];
    for (final s in focusWeek) {
      final d = DateTime(
        s.completedAt.year,
        s.completedAt.month,
        s.completedAt.day,
      );
      final offset = today.difference(d).inDays;
      if (offset >= 0 && offset < 7) {
        perDayMinutes[6 - offset] += s.minutes;
      }
    }
    final maxMinutes = perDayMinutes.fold<int>(0, (a, b) => a > b ? a : b);
    final maxScale = math.max(75, maxMinutes);
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('Today'),
        _focusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Caption('Sessions', color: _focusMuted),
                        const SizedBox(height: 2),
                        Text(
                          '${todays.length}/$goal',
                          style: const TextStyle(
                            fontFamily: AppTheme.font,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: _focusInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Caption('Minutes', color: _focusMuted),
                      const SizedBox(height: 2),
                      Text(
                        '$minutes',
                        style: const TextStyle(
                          fontFamily: AppTheme.font,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                          color: _focusInk,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SlimProgress(
                value: goal == 0 ? 0 : todays.length / goal,
                trackColor: Colors.white.withValues(alpha: 0.10),
              ),
            ],
          ),
        ),
        const SectionLabel('Last 7 days'),
        _focusCard(
          child: SizedBox(
            height: 112,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            '${perDayMinutes[i]}',
                            style: const TextStyle(
                              fontFamily: AppTheme.font,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: _focusMuted,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Container(
                            height: math.max(
                              4.0,
                              perDayMinutes[i] / maxScale * 78,
                            ),
                            constraints: const BoxConstraints(maxWidth: 26),
                            width: double.infinity,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              gradient: i == 6
                                  ? const LinearGradient(
                                      colors: [
                                        Color(0xFFFFD97E),
                                        Color(0xFFF2B63D),
                                        Color(0xFFC98A12),
                                      ],
                                    )
                                  : LinearGradient(
                                      colors: [
                                        const Color(0xFF86DDDA).withValues(
                                          alpha: 0.75,
                                        ),
                                        const Color(0xFF2A9D9F).withValues(
                                          alpha: 0.75,
                                        ),
                                        const Color(0xFF1C7275).withValues(
                                          alpha: 0.75,
                                        ),
                                      ],
                                    ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF060A18).withValues(
                                    alpha: 0.28,
                                  ),
                                  offset: const Offset(4, 4),
                                  blurRadius: 7,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            labels[today
                                    .subtract(Duration(days: 6 - i))
                                    .weekday -
                                1],
                            style: const TextStyle(
                              fontFamily: AppTheme.font,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: _focusMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SectionLabel('Completed sessions'),
        _focusCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: data.history.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      'No sessions yet — start your first round.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTheme.font,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: _focusMuted,
                      ),
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < data.history.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      _SessionRow(session: data.history[i]),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session});

  final PomodoroSession session;

  @override
  Widget build(BuildContext context) {
    final subject = session.subjectName.trim();
    final time = DateFormat('h:mm a').format(session.completedAt);
    final meta = [
      relativeDay(session.completedAt),
      time,
      if (subject.isNotEmpty) subject,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: AppGradients.teal,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF060A18).withValues(alpha: 0.34),
                  offset: const Offset(3, 5),
                  blurRadius: 8,
                ),
              ],
            ),
            child: const Icon(Icons.check_rounded, size: 18, color: Colors.white),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${session.minutes} min focus',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: AppTheme.font,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _focusInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: AppTheme.font,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _focusMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _focusAccent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              'Done',
              style: TextStyle(
                fontFamily: AppTheme.font,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: _focusAccent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Prototype timer settings: length presets, auto-start and alerts, plus the
/// finer Pomodoro controls carried over from the previous settings sheet.
class TimerSettingsScreen extends StatefulWidget {
  const TimerSettingsScreen({super.key});

  @override
  State<TimerSettingsScreen> createState() => _TimerSettingsScreenState();
}

class _TimerSettingsScreenState extends State<TimerSettingsScreen> {
  PomodoroConfig _config = const PomodoroConfig();
  AppController? _app;
  bool _loaded = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final c = AppScope.read(context);
    _app = c;
    if (!_loaded) {
      _loaded = true;
      _config = c.pomodoro.config;
    }
  }

  Future<void> _apply(PomodoroConfig next) async {
    if (_saving) return;
    setState(() {
      _config = next;
      _saving = true;
    });
    try {
      await _app?.setPomodoroConfig(next);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _applyAndToast(PomodoroConfig next, String message) async {
    if (_saving) return;
    await _apply(next);
    if (mounted) showMessage(context, message);
  }

  Future<void> _toggleNotifications(bool value) async {
    if (_saving) return;
    final c = _app;
    if (value && c != null) {
      final granted = await c.notifications.requestPermission();
      if (!granted) {
        if (mounted) {
          showMessage(context, 'Notification permission was not granted.');
        }
        return;
      }
      await c.notifications.requestExactAlarmPermission();
    }
    if (!mounted) return;
    await _apply(_config.copyWith(notificationsEnabled: value));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Backdrop(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              SubHeader(
                title: 'Timer settings',
                subtitle: 'Pomodoro lengths',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Focus length',
                            style: context.text.titleSmall?.copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _PresetRow(
                            values: const [15, 25, 45, 50],
                            selected: _config.focus,
                            onSelected: (n) {
                              if (_saving || n == _config.focus) return;
                              unawaited(
                                _applyAndToast(
                                  _config.copyWith(focus: n),
                                  'Focus length set to $n min',
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Break length',
                            style: context.text.titleSmall?.copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _PresetRow(
                            values: const [5, 10, 15],
                            selected: _config.shortBreak,
                            onSelected: (n) {
                              if (_saving || n == _config.shortBreak) return;
                              unawaited(
                                _applyAndToast(
                                  _config.copyWith(shortBreak: n),
                                  'Break length set to $n min',
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: Column(
                        children: [
                          _SwitchRow(
                            icon: Icons.play_arrow_rounded,
                            title: 'Auto-start next phase',
                            subtitle: 'Breaks begin on their own',
                            value: _config.autoStart,
                            onChanged: (v) =>
                                unawaited(_apply(_config.copyWith(autoStart: v))),
                          ),
                          Divider(
                            height: 1,
                            color: p.border.withValues(alpha: 0.7),
                          ),
                          _SwitchRow(
                            icon: Icons.notifications_none_rounded,
                            title: 'Timer alerts',
                            subtitle: 'Notify me when a session ends',
                            value: _config.notificationsEnabled,
                            onChanged: (v) => unawaited(
                              _toggleNotifications(v),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
                      child: Text(
                        'Changes apply to the next phase and are saved on this device.',
                        style: context.text.bodySmall?.copyWith(
                          fontSize: 11,
                          height: 1.5,
                          color: p.muted,
                        ),
                      ),
                    ),
                    const SectionLabel('More options'),
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          _StepperRow(
                            label: 'Focus length',
                            value: _config.focus,
                            suffix: ' min',
                            min: 1,
                            max: 180,
                            onChanged: (v) =>
                                unawaited(_apply(_config.copyWith(focus: v))),
                          ),
                          _StepperRow(
                            label: 'Short break',
                            value: _config.shortBreak,
                            suffix: ' min',
                            min: 1,
                            max: 60,
                            onChanged: (v) => unawaited(
                              _apply(_config.copyWith(shortBreak: v)),
                            ),
                          ),
                          _StepperRow(
                            label: 'Long break',
                            value: _config.longBreak,
                            suffix: ' min',
                            min: 1,
                            max: 120,
                            onChanged: (v) => unawaited(
                              _apply(_config.copyWith(longBreak: v)),
                            ),
                          ),
                          _StepperRow(
                            label: 'Sessions before long break',
                            value: _config.cycle,
                            min: 2,
                            max: 10,
                            onChanged: (v) =>
                                unawaited(_apply(_config.copyWith(cycle: v))),
                          ),
                          _StepperRow(
                            label: 'Daily goal',
                            value: _config.dailyGoal,
                            suffix: ' sessions',
                            min: 1,
                            max: 20,
                            onChanged: (v) => unawaited(
                              _apply(_config.copyWith(dailyGoal: v)),
                            ),
                          ),
                          _SwitchRow(
                            icon: Icons.volume_up_rounded,
                            title: 'Completion sound',
                            subtitle: 'Play an alert when a phase ends',
                            value: _config.sound,
                            onChanged: (v) =>
                                unawaited(_apply(_config.copyWith(sound: v))),
                          ),
                          _SwitchRow(
                            icon: Icons.vibration_rounded,
                            title: 'Vibration',
                            subtitle: 'Vibrate when a phase ends',
                            value: _config.vibration,
                            onChanged: (v) => unawaited(
                              _apply(_config.copyWith(vibration: v)),
                            ),
                          ),
                        ],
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

class _PresetRow extends StatelessWidget {
  const _PresetRow({
    required this.values,
    required this.selected,
    required this.onSelected,
  });

  final List<int> values;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        for (var i = 0; i < values.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _PresetButton(
              value: values[i],
              selected: values[i] == selected,
              background: p.isDark ? p.surfaceMuted : const Color(0xFFDDE3F0),
              onTap: () => onSelected(values[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _PresetButton extends StatelessWidget {
  const _PresetButton({
    required this.value,
    required this.selected,
    required this.background,
    required this.onTap,
  });

  final int value;
  final bool selected;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF3553A4) : background,
          borderRadius: BorderRadius.circular(16),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0xFF223878),
                    offset: Offset(0, 4),
                    blurRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Text(
          '$value min',
          maxLines: 1,
          style: TextStyle(
            fontFamily: AppTheme.font,
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : p.ink,
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: AppGradients.teal,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 19, color: Colors.white),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall?.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: p.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ClaySwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.suffix = '',
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final String suffix;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget step(IconData icon, bool enabled, VoidCallback onTap) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: p.isDark ? p.surfaceMuted : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: p.border),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: p.shadow.withValues(alpha: 0.12),
                      offset: const Offset(2, 4),
                      blurRadius: 6,
                    ),
                  ]
                : null,
          ),
          child: Icon(
            icon,
            size: 18,
            color: enabled ? p.ink : p.faint.withValues(alpha: 0.5),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleSmall?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          step(
            Icons.remove_rounded,
            value > min,
            () => onChanged(value - 1),
          ),
          Container(
            constraints: const BoxConstraints(minWidth: 58),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.center,
            child: Text(
              '$value$suffix',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: context.text.titleSmall?.copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          step(
            Icons.add_rounded,
            value < max,
            () => onChanged(value + 1),
          ),
        ],
      ),
    );
  }
}
