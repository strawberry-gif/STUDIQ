import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../data/models/exam.dart';
import '../../data/models/subject.dart';
import '../../navigation.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/surfaces.dart';

enum _ExamFilter { upcoming, past }

class ExamsScreen extends StatefulWidget {
  const ExamsScreen({super.key});

  @override
  State<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamsScreenState extends State<ExamsScreen> {
  _ExamFilter _filter = _ExamFilter.upcoming;

  Future<void> _menu(Exam exam) async {
    final state = AppScope.read(context);
    await showActionMenu(
      context,
      title: exam.title,
      items: [
        ActionMenuItem(
          label: 'Edit exam',
          icon: Icons.edit_rounded,
          onTap: () => openExamForm(context, exam: exam),
        ),
        for (var i = 0; i < prepStatusLabels.length; i++)
          if (exam.prepStatus != i)
            ActionMenuItem(
              label: 'Preparation: ${prepStatusLabels[i]}',
              icon: i == prepStatusLabels.length - 1
                  ? Icons.verified_rounded
                  : Icons.checklist_rounded,
              color: i >= 2 ? context.palette.success : context.palette.muted,
              onTap: () => state.updateExamPrep(exam, i),
            ),
        ActionMenuItem(
          label: 'Delete exam',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () async {
            final confirmed = await confirmDialog(
              context,
              title: 'Delete this exam?',
              message:
                  '“${exam.title}” and its preparation status will be removed permanently.',
              icon: Icons.delete_outline_rounded,
            );
            if (confirmed) await state.deleteExam(exam.id!);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final upcoming = state.upcomingExams;
    final past = state.pastExams;
    final exams = _filter == _ExamFilter.upcoming ? upcoming : past;
    final next = state.nextExam;
    final ready = upcoming.where((e) => e.prepStatus >= 2).length;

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
                  title: 'Exams',
                  eyebrow: '${upcoming.length} upcoming',
                  subtitle: upcoming.isEmpty
                      ? 'Nothing on the horizon. That is a good place to be.'
                      : '$ready of ${upcoming.length} ${upcoming.length == 1 ? 'exam feels' : 'exams feel'} on track.',
                  onBack: () => Navigator.of(context).pop(),
                  actions: [
                    CircleIconButton(
                      icon: Icons.add_rounded,
                      filled: true,
                      onPressed: () => openExamForm(context),
                      tooltip: 'Add exam',
                    ),
                  ],
                ),
                if (next != null)
                  _NextExamCard(
                    exam: next,
                    subject: state.subjectById(next.subjectId),
                    onTap: () => openExamForm(context, exam: next),
                    onMenu: () => _menu(next),
                  )
                else
                  StudiqCard(
                    padding: const EdgeInsets.all(17),
                    child: Row(
                      children: [
                        IconTile(
                          icon: Icons.self_improvement_rounded,
                          color: palette.success,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'No exams scheduled',
                                style: context.text.titleMedium?.copyWith(
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Add one when it is announced and STUDIQ will count down for you.',
                                style: context.text.bodySmall?.copyWith(
                                  fontSize: 11.4,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                ToggleSegment<_ExamFilter>(
                  values: _ExamFilter.values,
                  selected: _filter,
                  labelBuilder: (value) => switch (value) {
                    _ExamFilter.upcoming => 'Upcoming',
                    _ExamFilter.past => 'Past',
                  },
                  onChanged: (value) => setState(() => _filter = value),
                ),
                SectionHeader(
                  title: _filter == _ExamFilter.upcoming
                      ? 'What is ahead'
                      : 'Exam history',
                  subtitle: _filter == _ExamFilter.upcoming
                      ? 'Take preparation one step at a time.'
                      : 'A record of every exam you have sat.',
                  padding: const EdgeInsets.only(bottom: 10, top: 18),
                ),
                if (exams.isEmpty)
                  EmptyState(
                    icon: _filter == _ExamFilter.upcoming
                        ? Icons.flag_rounded
                        : Icons.history_rounded,
                    title: _filter == _ExamFilter.upcoming
                        ? 'No exams ahead'
                        : 'No past exams',
                    message: _filter == _ExamFilter.upcoming
                        ? 'When an exam is announced, add it here and track your preparation.'
                        : 'Exams move here automatically once they finish.',
                    actionLabel: _filter == _ExamFilter.upcoming
                        ? 'Add an exam'
                        : null,
                    onAction: _filter == _ExamFilter.upcoming
                        ? () => openExamForm(context)
                        : null,
                  )
                else
                  for (final exam in exams)
                    _ExamCard(
                      exam: exam,
                      subjectName:
                          state.subjectById(exam.subjectId)?.name ?? 'Exam',
                      color: subjectColor(
                        state.subjectById(exam.subjectId)?.color ?? 0,
                      ),
                      past: _filter == _ExamFilter.past,
                      onTap: () => openExamForm(context, exam: exam),
                      onMenu: () => _menu(exam),
                    ),
                if (upcoming.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  PremiumBanner(
                    title: 'Preparation, not panic',
                    message: 'Update your prep level as you review. STUDIQ uses it only to encourage you — never to shame you.',
                    icon: Icons.spa_rounded,
                    color: palette.success,
                  ),
                ],
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NextExamCard extends StatelessWidget {
  const _NextExamCard({
    required this.exam,
    required this.subject,
    required this.onTap,
    required this.onMenu,
  });

  final Exam exam;
  final Subject? subject;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = subjectColor(subject?.color ?? 0);
    final days = exam.examAt.difference(DateTime.now()).inDays;
    final prep = exam.prepStatus.clamp(0, 3);
    return StudiqCard(
      padding: EdgeInsets.zero,
      clip: true,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withValues(alpha: palette.isDark ? 0.26 : 0.15),
              palette.surface,
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconTile(icon: Icons.flag_rounded, color: color),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CapsLabel('Next exam'),
                      const SizedBox(height: 3),
                      Text(
                        exam.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.headlineSmall?.copyWith(
                          fontSize: 19,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onMenu,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.more_horiz_rounded,
                      size: 20,
                      color: palette.muted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  days <= 0 ? 'Today' : '$days',
                  style: context.text.displayLarge?.copyWith(
                    fontSize: 42,
                    height: 0.95,
                    color: days <= 3 ? palette.danger : palette.ink,
                  ),
                ),
                if (days > 0) ...[
                  const SizedBox(width: 6),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      days == 1 ? 'day left' : 'days left',
                      style: context.text.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                  ),
                ],
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      Dates.compactDate(exam.examAt),
                      style: context.text.labelMedium?.copyWith(
                        fontSize: 12,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Dates.time(exam.examAt),
                      style: context.text.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 13),
            Row(
              children: [
                Expanded(
                  child: ProgressBar(
                    value: (prep + 1) / 4,
                    color: color,
                    height: 6,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  prepStatusLabels[prep],
                  style: context.text.labelSmall?.copyWith(
                    fontSize: 9.4,
                    color: color,
                  ),
                ),
              ],
            ),
            if (exam.coverage.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    size: 13,
                    color: palette.muted,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      exam.coverage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall?.copyWith(fontSize: 10.8),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({
    required this.exam,
    required this.subjectName,
    required this.color,
    required this.past,
    required this.onTap,
    required this.onMenu,
  });

  final Exam exam;
  final String subjectName;
  final Color color;
  final bool past;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final now = DateTime.now();
    final startsIn = exam.examAt.difference(now);
    final urgent = !past && startsIn.inHours <= 48 && !startsIn.isNegative;
    final prep = exam.prepStatus.clamp(0, 3);
    return StudiqCard(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.fromLTRB(13, 12, 8, 12),
      radius: AppRadius.panel,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: palette.isDark ? 0.18 : 0.11),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Column(
              children: [
                Text(
                  Dates.monthShort(exam.examAt.month).toUpperCase(),
                  style: context.text.labelSmall?.copyWith(
                    fontSize: 9,
                    letterSpacing: 0.8,
                    color: color,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  '${exam.examAt.day}',
                  style: context.text.headlineSmall?.copyWith(
                    fontSize: 21,
                    color: palette.ink,
                  ),
                ),
              ],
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
                        exam.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleMedium?.copyWith(fontSize: 14),
                      ),
                    ),
                    if (urgent) ...[
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: palette.danger,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    subjectName,
                    Dates.time(exam.examAt),
                    '${exam.durationMinutes} min',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(fontSize: 11),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Expanded(
                      child: ProgressBar(
                        value: past ? 1 : (prep + 1) / 4,
                        color: past ? palette.faint : color,
                        height: 4,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      past
                          ? 'Completed'
                          : (urgent
                                ? Dates.countdown(exam.examAt)
                                : prepStatusLabels[prep]),
                      style: context.text.labelSmall?.copyWith(
                        fontSize: 9,
                        letterSpacing: 0.2,
                        color: past
                            ? palette.faint
                            : (urgent ? palette.danger : color),
                      ),
                    ),
                  ],
                ),
                if (exam.coverage.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    exam.coverage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 10.4,
                      color: palette.faint,
                    ),
                  ),
                ],
              ],
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onMenu,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Icon(
                Icons.more_vert_rounded,
                size: 18,
                color: palette.faint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
