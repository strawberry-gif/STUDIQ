import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../state/study_timer.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/fields.dart';
import '../../widgets/surfaces.dart';

class StudyTimerScreen extends StatelessWidget {
  const StudyTimerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final timer = state.timer;
    final palette = context.palette;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Atmosphere(
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: timer,
            builder: (context, _) {
              final goal = state.dailyStudyGoal;
              final today = state.todayStudyMinutes;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ScreenHeader(
                      title: 'Focus',
                      eyebrow: 'Study timer',
                      onBack: () => Navigator.of(context).pop(),
                    ),
                    ToggleSegment<StudyTimerMode>(
                      values: StudyTimerMode.values,
                      selected: timer.mode,
                      labelBuilder: (value) => value.shortLabel,
                      onChanged: (value) {
                        if (!timer.running) timer.setMode(value);
                      },
                    ),
                    const SizedBox(height: 20),
                    if (timer.mode != StudyTimerMode.shortBreak &&
                        timer.mode != StudyTimerMode.longBreak) ...[
                      StudiqDropdown<int>(
                        label: 'Studying for',
                        value: timer.subjectId,
                        items: [
                          for (final subject in state.subjects)
                            DropdownOption(
                              value: subject.id!,
                              label: subject.name,
                            ),
                        ],
                        includeNull: true,
                        nullLabel: 'General focus',
                        icon: Icons.menu_book_rounded,
                        onChanged: (value) {
                          if (!timer.running) timer.setSubject(value);
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              palette.accentSoft.withValues(
                                alpha: palette.isDark ? 0.35 : 0.65,
                              ),
                              palette.surface.withValues(alpha: 0),
                            ],
                            stops: const [0.55, 1],
                          ),
                        ),
                        child: RingProgress(
                          value: timer.progress,
                          size: 258,
                          stroke: 13,
                          color: timer.isBreak
                              ? palette.success
                              : palette.accent,
                          gradientEnd: timer.isBreak
                              ? palette.success
                              : palette.accentDeep,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CapsLabel(
                                timer.isBreak
                                    ? 'Breathe'
                                    : (timer.running ? 'In progress' : 'Ready'),
                                color: timer.isBreak
                                    ? palette.success
                                    : palette.accent,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                Dates.timer(timer.remainingSeconds),
                                style: context.text.displayLarge?.copyWith(
                                  fontSize: 49,
                                  letterSpacing: -1.6,
                                  height: 1,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                timer.mode.label,
                                style: context.text.bodySmall?.copyWith(
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (timer.mode == StudyTimerMode.custom) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          QuantityStepper(
                            value: timer.customMinutes,
                            min: 5,
                            max: 180,
                            step: 5,
                            suffix: 'min',
                            onChanged: timer.setCustomMinutes,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    Row(
                      children: [
                        CircleIconButton(
                          icon: Icons.refresh_rounded,
                          onPressed: timer.hasStarted ? timer.reset : null,
                          size: 52,
                          iconSize: 22,
                          tooltip: 'Reset timer',
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: PrimaryButton(
                            label: timer.running
                                ? 'Pause'
                                : (timer.hasStarted ? 'Resume' : 'Start focus'),
                            icon: timer.running
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            height: 52,
                            onPressed: timer.toggle,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    StudiqCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              IconTile(
                                icon: Icons.local_fire_department_rounded,
                                color: palette.warning,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Today’s goal · ${Dates.minutesLabel(today)} of ${Dates.minutesLabel(goal)}',
                                      style: context.text.titleMedium?.copyWith(
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    ProgressBar(
                                      value: goal == 0 ? 0 : today / goal,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                '${((goal == 0 ? 0 : today / goal) * 100).clamp(0, 999).round()}%',
                                style: context.text.titleMedium?.copyWith(
                                  fontSize: 14,
                                  color: palette.accent,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const SoftDivider(),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: StatBlock(
                                  value: Dates.minutesLabel(
                                    state.weeklyStudyMinutes,
                                  ),
                                  label: 'This week',
                                  icon: Icons.date_range_rounded,
                                ),
                              ),
                              Expanded(
                                child: StatBlock(
                                  value: '${state.studyStreak}',
                                  label: 'Day streak',
                                  icon: Icons.local_fire_department_rounded,
                                  color: palette.warning,
                                ),
                              ),
                              Expanded(
                                child: StatBlock(
                                  value: '${state.studySessions.length}',
                                  label: 'Total sessions',
                                  icon: Icons.timer_rounded,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    SectionHeader(
                      title: 'Recent sessions',
                      subtitle: state.studySessions.isEmpty
                          ? 'Your completed focus sessions will appear here.'
                          : 'The last few moments you made for yourself.',
                      padding: const EdgeInsets.only(bottom: 8, top: 4),
                    ),
                    if (state.studySessions.isEmpty)
                      const EmptyState(
                        icon: Icons.timer_outlined,
                        title: 'A quiet start',
                        message: 'Finish your first focus session and it will be logged here automatically — no manual tracking.',
                        compact: true,
                      )
                    else
                      for (final session in state.studySessions.take(6))
                        StudiqCard(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          radius: AppRadius.panel,
                          child: Row(
                            children: [
                              IconTile(
                                icon: session.mode.contains('break')
                                    ? Icons.coffee_rounded
                                    : Icons.timer_rounded,
                                color: session.mode.contains('break')
                                    ? palette.success
                                    : palette.accent,
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      session.label,
                                      style: context.text.titleMedium?.copyWith(
                                        fontSize: 13.2,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      [
                                        state
                                                .subjectById(session.subjectId)
                                                ?.name ??
                                            'General focus',
                                        Dates.compactDate(session.completedAt),
                                        Dates.time(session.completedAt),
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
                              Tag(
                                label: Dates.minutesLabel(session.minutes),
                                color: palette.success,
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
