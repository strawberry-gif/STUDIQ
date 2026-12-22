import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/design.dart';
import '../data/models.dart';
import '../state/app_controller.dart';
import '../widgets/ui.dart';
import 'material_screen.dart';
import 'smart_review_screen.dart';
import 'upload_screen.dart';

enum _Period { day, week, month }

class _HomeData {
  const _HomeData({
    required this.materials,
    required this.currentSemester,
    required this.gwa,
    required this.units,
    required this.subjectCount,
    required this.todaySessions,
    required this.todayMinutes,
    required this.weekSessions,
    required this.weekMinutes,
    required this.monthSessions,
    required this.monthMinutes,
    required this.due,
    required this.gameStats,
  });

  final List<MaterialSummary> materials;
  final Semester? currentSemester;
  final double? gwa;
  final double units;
  final int subjectCount;
  final int todaySessions;
  final int todayMinutes;
  final int weekSessions;
  final int weekMinutes;
  final int monthSessions;
  final int monthMinutes;
  final int due;
  final StudyAttemptStats gameStats;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onGoTo});

  final ValueChanged<int> onGoTo;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  _Period _period = _Period.day;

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
    final monthStart = DateTime(now.year, now.month, 1);
    final month = await repo.pomodoroBetween(
      monthStart,
      monthStart.add(const Duration(days: 32)),
    );
    final gameStats = await repo.attemptStats();
    final due = await repo.reviewDueCount();
    final focusToday = today.where((s) => s.kind == 'focus').toList();
    final focusWeek = week.where((s) => s.kind == 'focus').toList();
    final focusMonth = month.where((s) => s.kind == 'focus').toList();
    return _HomeData(
      materials: materials,
      currentSemester: current,
      gwa: gwa,
      units: units,
      subjectCount: subjects.length,
      todaySessions: focusToday.length,
      todayMinutes: focusToday.fold(0, (sum, s) => sum + s.minutes),
      weekSessions: focusWeek.length,
      weekMinutes: focusWeek.fold(0, (sum, s) => sum + s.minutes),
      monthSessions: focusMonth.length,
      monthMinutes: focusMonth.fold(0, (sum, s) => sum + s.minutes),
      due: due,
      gameStats: gameStats,
    );
  }

  void _review(BuildContext context, _HomeData data) {
    if (data.materials.isEmpty) {
      widget.onGoTo(1);
      showMessage(context, 'Upload a reviewer first');
      return;
    }
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const SmartReviewScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final p = context.palette;
    final name = c.userName.trim();
    final now = DateTime.now();
    final greeting = now.hour < 12
        ? 'Good morning'
        : now.hour < 18
        ? 'Good afternoon'
        : 'Good evening';
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(onProfile: () => widget.onGoTo(4)),
            Expanded(
              child: Loader<_HomeData>(
                load: () => _load(c),
                builder: (context, data) => ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 110),
                  children: [
                    Caption(
                      DateFormat('EEEE, MMMM d').format(now),
                      fontSize: 11.5,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      name.isEmpty ? '$greeting!' : '$greeting, $name!',
                      style: context.text.headlineLarge?.copyWith(
                        fontSize: 28,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _Coach(data: data, onReview: () => _review(context, data)),
                    const SizedBox(height: 12),
                    const SectionLabel('Quick actions'),
                    _QuickActions(
                      onUpload: () {
                        widget.onGoTo(1);
                        openUploadScreen(context);
                      },
                      onStudy: () => widget.onGoTo(1),
                      onFocus: () => widget.onGoTo(2),
                      onGwa: () => widget.onGoTo(3),
                      onReview: () => _review(context, data),
                    ),
                    const SizedBox(height: 14),
                    _FocusTimeCard(
                      period: _period,
                      data: data,
                      goalPerDay:
                          c.pomodoro.config.dailyGoal * c.pomodoro.config.focus,
                      onChanged: (v) => setState(() => _period = v),
                    ),
                    const SizedBox(height: 12),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _DuoCard(
                              caption: 'Current GWA',
                              value: data.gwa == null
                                  ? '—'
                                  : c.gradeScale.format(data.gwa!),
                              meta:
                                  '${data.currentSemester?.name ?? 'No semester'} · '
                                  '${_units(data.units)} units',
                              onTap: () => widget.onGoTo(3),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _DuoCard(
                              caption: 'Focus today',
                              value:
                                  '${data.todaySessions}/${c.pomodoro.config.dailyGoal}',
                              meta: '${data.todayMinutes} min focused',
                              progress: c.pomodoro.config.dailyGoal == 0
                                  ? 0
                                  : data.todaySessions /
                                        c.pomodoro.config.dailyGoal,
                              onTap: () => widget.onGoTo(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    const SectionLabel('Continue studying'),
                    if (data.materials.isEmpty)
                      AppCard(
                        child: EmptyState(
                          icon: Icons.menu_book_rounded,
                          title: 'No materials yet',
                          message:
                              'Upload a PDF, DOCX or TXT reviewer to begin.',
                          actionLabel: 'Upload a reviewer',
                          onAction: () {
                            widget.onGoTo(1);
                            openUploadScreen(context);
                          },
                        ),
                      )
                    else
                      _MaterialRow(material: data.materials.first),
                    const SectionLabel('Recent materials'),
                    if (data.materials.length <= 1)
                      AppCard(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Center(
                            child: Text(
                              data.materials.isEmpty
                                  ? 'Your library is empty.'
                                  : 'Upload another reviewer to see it here.',
                              textAlign: TextAlign.center,
                              style: context.text.bodySmall?.copyWith(
                                color: p.muted,
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      for (final m in data.materials.skip(1).take(2))
                        _MaterialRow(material: m),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _units(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
}

class _Coach extends StatelessWidget {
  const _Coach({required this.data, required this.onReview});

  final _HomeData data;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hasMaterials = data.materials.isNotEmpty;
    final message = hasMaterials
        ? 'You have ${data.due} cards due today. A 15-minute review keeps your streak alive.'
        : 'Nothing here yet. Upload your first reviewer and turn it into games.';
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
      decoration: BoxDecoration(
        color: p.isDark
            ? const Color(0xFF23345A)
            : const Color(0xFFD9EDF4).withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(width: 84, height: 84, child: appOwl()),
          const SizedBox(width: 4),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              decoration: BoxDecoration(
                color: p.isDark ? const Color(0xFF253057) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: context.softShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'STUDIQ',
                          style: context.text.titleSmall?.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onReview,
                        child: Pill(hasMaterials ? 'Review now ›' : 'Upload ›'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 12.5,
                      height: 1.4,
                      color: p.ink,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.onUpload,
    required this.onStudy,
    required this.onFocus,
    required this.onGwa,
    required this.onReview,
  });

  final VoidCallback onUpload;
  final VoidCallback onStudy;
  final VoidCallback onFocus;
  final VoidCallback onGwa;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final items = <(String, IconData, Gradient, VoidCallback)>[
      ('Upload', Icons.upload_file_rounded, AppGradients.blue, onUpload),
      ('Study', Icons.menu_book_rounded, AppGradients.teal, onStudy),
      ('Focus', Icons.timer_outlined, AppGradients.violet, onFocus),
      ('GWA', Icons.pie_chart_rounded, AppGradients.gold, onGwa),
      ('Review', Icons.auto_awesome_rounded, AppGradients.coral, onReview),
    ];
    return Row(
      children: [
        for (final item in items)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: item.$4,
              child: Column(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: item.$3,
                      borderRadius: BorderRadius.circular(17),
                      boxShadow: [
                        BoxShadow(
                          color: context.palette.shadow.withValues(alpha: 0.24),
                          offset: const Offset(4, 7),
                          blurRadius: 9,
                        ),
                      ],
                    ),
                    child: Icon(item.$2, color: Colors.white, size: 26),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    item.$1,
                    maxLines: 1,
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: context.palette.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _FocusTimeCard extends StatelessWidget {
  const _FocusTimeCard({
    required this.period,
    required this.data,
    required this.goalPerDay,
    required this.onChanged,
  });

  final _Period period;
  final _HomeData data;
  final int goalPerDay;
  final ValueChanged<_Period> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (minutes, goal, label) = switch (period) {
      _Period.day => (data.todayMinutes, goalPerDay, 'This day'),
      _Period.week => (data.weekMinutes, goalPerDay * 7, 'This week'),
      _Period.month => (data.monthMinutes, goalPerDay * 30, 'This month'),
    };
    final progress = goal == 0 ? 0.0 : (minutes / goal).clamp(0.0, 1.0);
    final items = data.gameStats.questions;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Ring(
                size: 92,
                stroke: 9,
                progress: progress,
                center: Text(
                  '${(progress * 100).round()}%',
                  style: context.text.labelLarge?.copyWith(fontSize: 14),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: context.text.bodySmall?.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: p.muted,
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Focused time',
                  style: context.text.titleMedium?.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$minutes min',
                  style: context.text.titleLarge?.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$items items reviewed · goal $goal min',
                  maxLines: 2,
                  style: context.text.bodySmall?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: p.muted,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: 168,
                  child: PillSegments<_Period>(
                    height: 30,
                    fontSize: 11.5,
                    options: const [
                      PillOption(_Period.day, 'Day'),
                      PillOption(_Period.week, 'Week'),
                      PillOption(_Period.month, 'Month'),
                    ],
                    selected: period,
                    onChanged: onChanged,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DuoCard extends StatelessWidget {
  const _DuoCard({
    required this.caption,
    required this.value,
    required this.meta,
    this.progress,
    this.onTap,
  });

  final String caption;
  final String value;
  final String meta;
  final double? progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Caption(caption, fontSize: 10.5),
          const SizedBox(height: 4),
          Text(
            value,
            style: context.text.headlineMedium?.copyWith(
              fontSize: 24,
              letterSpacing: -0.6,
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 6),
            SlimProgress(value: progress!, height: 9),
          ],
          const SizedBox(height: 4),
          Text(
            meta,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall?.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: p.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _MaterialRow extends StatelessWidget {
  const _MaterialRow({required this.material});

  final MaterialSummary material;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final known = (material.mastery * 100).round();
    return AppCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MaterialScreen(materialId: material.id),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  material.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall?.copyWith(fontSize: 15),
                ),
              ),
              const SizedBox(width: 8),
              Pill(material.fileType.toUpperCase()),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${material.itemCount} activities · $known% known',
            style: context.text.bodySmall?.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: p.muted,
            ),
          ),
          const SizedBox(height: 8),
          SlimProgress(value: material.mastery),
        ],
      ),
    );
  }
}
