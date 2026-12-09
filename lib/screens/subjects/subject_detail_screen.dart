import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../data/models/assessment.dart';
import '../../data/models/exam.dart';
import '../../navigation.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/surfaces.dart';
import '../grades/subject_grades_screen.dart';

class SubjectDetailScreen extends StatelessWidget {
  const SubjectDetailScreen({super.key, required this.subjectId});

  final int subjectId;

  Future<void> _menu(BuildContext context) async {
    final state = AppScope.read(context);
    final subject = state.subjectById(subjectId);
    if (subject == null) return;
    await showActionMenu(
      context,
      title: subject.name,
      items: [
        ActionMenuItem(
          label: 'Edit subject',
          icon: Icons.edit_rounded,
          onTap: () => openSubjectForm(context, subject: subject),
        ),
        ActionMenuItem(
          label: 'Delete subject',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () async {
            final confirmed = await confirmDialog(
              context,
              title: 'Delete ${subject.name}?',
              message: 'Its classes, tasks, exams, grades and notes will be removed too. This cannot be undone.',
              icon: Icons.delete_outline_rounded,
            );
            if (confirmed) {
              await state.deleteSubject(subject.id!);
              if (context.mounted) Navigator.of(context).pop();
            }
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final subject = state.subjectById(subjectId);
    if (subject == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Atmosphere(
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const EmptyState(
                      icon: Icons.menu_book_rounded,
                      title: 'Subject not found',
                      message: 'It may have been deleted.',
                    ),
                    const SizedBox(height: 12),
                    SecondaryButton(
                      label: 'Go back',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final color = subjectColor(subject.color);
    final average = state.subjectAverage(subjectId);
    final passing = state.gradeConfig.passingGrade;
    final schedules = state.schedulesForSubject(subjectId);
    final tasks = state
        .assignmentsForSubject(subjectId)
        .where((a) => !a.isCompleted)
        .toList();
    final exams =
        state
            .examsForSubject(subjectId)
            .where((e) => e.endsAt.isAfter(DateTime.now()))
            .toList()
          ..sort((a, b) => a.examAt.compareTo(b.examAt));
    final notes = state.notesForSubject(subjectId);
    final assessments = state.assessmentsForSubject(subjectId);
    final categoryAverages = state.gradeCalculator.categoryAverages(
      assessments,
    );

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
                  title: subject.name,
                  eyebrow: subject.code.isEmpty ? 'Subject' : subject.code,
                  onBack: () => Navigator.of(context).pop(),
                  actions: [
                    CircleIconButton(
                      icon: Icons.edit_rounded,
                      onPressed: () =>
                          openSubjectForm(context, subject: subject),
                      tooltip: 'Edit subject',
                    ),
                    CircleIconButton(
                      icon: Icons.more_horiz_rounded,
                      onPressed: () => _menu(context),
                      tooltip: 'More options',
                    ),
                  ],
                ),
                StudiqCard(
                  padding: EdgeInsets.zero,
                  clip: true,
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          color.withValues(alpha: palette.isDark ? 0.3 : 0.18),
                          palette.surface,
                        ],
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 66,
                          height: 66,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(21),
                            boxShadow: [
                              BoxShadow(
                                color: color.withValues(alpha: 0.3),
                                blurRadius: 16,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.menu_book_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (subject.instructor.isNotEmpty)
                                Text(
                                  subject.instructor,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.titleMedium?.copyWith(
                                    fontSize: 13.5,
                                  ),
                                ),
                              if (subject.room.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.place_outlined,
                                      size: 13,
                                      color: palette.muted,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      subject.room,
                                      style: context.text.bodySmall?.copyWith(
                                        fontSize: 11.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 7),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  Tag(
                                    label: plural(schedules.length, 'class'),
                                    color: color,
                                  ),
                                  Tag(
                                    label: '${assessments.length} grades',
                                    color: palette.accent,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        RingProgress(
                          value: average == null ? 0 : average / 100,
                          size: 76,
                          stroke: 7,
                          color: average == null
                              ? palette.faint
                              : (average >= passing
                                    ? palette.success
                                    : palette.danger),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                average == null ? '—' : '${average.round()}',
                                style: context.text.headlineSmall?.copyWith(
                                  fontSize: 18,
                                ),
                              ),
                              Text(
                                'avg',
                                style: context.text.bodySmall?.copyWith(
                                  fontSize: 8.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: StatBlock(
                        value:
                            '${state.assessmentsForSubject(subjectId).length}',
                        label: 'Assessments',
                        icon: Icons.grade_rounded,
                      ),
                    ),
                    Expanded(
                      child: StatBlock(
                        value: '${tasks.length}',
                        label: 'Open tasks',
                        icon: Icons.task_alt_rounded,
                        color: palette.warning,
                      ),
                    ),
                    Expanded(
                      child: StatBlock(
                        value: '${exams.length}',
                        label: 'Exams ahead',
                        icon: Icons.flag_rounded,
                        color: palette.danger,
                      ),
                    ),
                    Expanded(
                      child: StatBlock(
                        value: '${notes.length}',
                        label: 'Notes',
                        icon: Icons.sticky_note_2_rounded,
                        color: palette.success,
                      ),
                    ),
                  ],
                ),
                SectionHeader(
                  title: 'Grade breakdown',
                  subtitle: assessments.isEmpty
                      ? 'Record a score to see how this subject is doing.'
                      : state.gradeCalculator.remark(average),
                  actionLabel: 'Details',
                  onAction: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SubjectGradesScreen(subjectId: subjectId),
                    ),
                  ),
                ),
                StudiqCard(
                  padding: const EdgeInsets.all(16),
                  child: assessments.isEmpty
                      ? Row(
                          children: [
                            const IconTile(icon: Icons.grade_rounded),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'No grades yet. Add quizzes, assignments and exams to build an honest average.',
                                style: context.text.bodySmall,
                              ),
                            ),
                            TextButton(
                              onPressed: () => openAssessmentForm(
                                context,
                                subjectId: subjectId,
                              ),
                              child: const Text('Add'),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            for (final category in AssessmentCategory.values)
                              if (categoryAverages[category] != null) ...[
                                Row(
                                  children: [
                                    SizedBox(
                                      width: 82,
                                      child: Text(
                                        category.label,
                                        style: context.text.bodySmall?.copyWith(
                                          fontSize: 11.4,
                                          color: palette.ink,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: ProgressBar(
                                        value:
                                            (categoryAverages[category]! / 100)
                                                .clamp(0.0, 1.0),
                                        height: 6,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      width: 34,
                                      child: Text(
                                        '${categoryAverages[category]!.round()}%',
                                        textAlign: TextAlign.right,
                                        style: context.text.labelMedium
                                            ?.copyWith(fontSize: 10.6),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 9),
                              ],
                            const SizedBox(height: 2),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => openAssessmentForm(
                                  context,
                                  subjectId: subjectId,
                                ),
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: const Text('Add a score'),
                              ),
                            ),
                          ],
                        ),
                ),
                SectionHeader(
                  title: 'Weekly classes',
                  subtitle: schedules.isEmpty
                      ? 'No classes on the timetable yet.'
                      : '${schedules.length} periods each week.',
                  actionLabel: 'Add',
                  onAction: () => openScheduleForm(context),
                ),
                if (schedules.isEmpty)
                  EmptyState(
                    icon: Icons.calendar_month_rounded,
                    title: 'No classes yet',
                    message: 'Add this subject to your timetable so it appears on your dashboard.',
                    actionLabel: 'Add class',
                    onAction: () => openScheduleForm(context),
                    compact: true,
                  )
                else
                  for (final schedule in schedules)
                    ClassRow(
                      schedule: schedule,
                      subject: subject,
                      showDay: true,
                      onTap: () =>
                          openScheduleForm(context, schedule: schedule),
                    ),
                SectionHeader(
                  title: 'Tasks',
                  subtitle: tasks.isEmpty
                      ? 'Nothing open for this subject.'
                      : '${tasks.length} ${tasks.length == 1 ? 'task needs' : 'tasks need'} attention.',
                  actionLabel: 'Add',
                  onAction: () =>
                      openAssignmentForm(context, subjectId: subjectId),
                ),
                if (tasks.isEmpty)
                  EmptyState(
                    icon: Icons.task_alt_rounded,
                    title: 'All clear',
                    message: 'No open tasks for ${subject.name}.',
                    compact: true,
                  )
                else
                  for (final task in tasks.take(4))
                    TaskTile(
                      assignment: task,
                      subject: subject,
                      showSubject: false,
                      onTap: () =>
                          openAssignmentForm(context, assignment: task),
                      onToggle: () => state.toggleAssignment(task),
                    ),
                SectionHeader(
                  title: 'Exams',
                  subtitle: exams.isEmpty
                      ? 'No upcoming exams for this subject.'
                      : '${exams.length} ahead.',
                  actionLabel: 'Add',
                  onAction: () => openExamForm(context, subjectId: subjectId),
                ),
                if (exams.isEmpty)
                  EmptyState(
                    icon: Icons.flag_rounded,
                    title: 'No exams scheduled',
                    message: 'When an exam is announced, add it here to track preparation.',
                    compact: true,
                  )
                else
                  for (final exam in exams.take(3))
                    StudiqCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      radius: AppRadius.panel,
                      onTap: () => openExamForm(context, exam: exam),
                      child: Row(
                        children: [
                          IconTile(
                            icon: Icons.flag_rounded,
                            color: palette.danger,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  exam.title,
                                  style: context.text.titleMedium?.copyWith(
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  Dates.deadline(exam.examAt),
                                  style: context.text.bodySmall?.copyWith(
                                    fontSize: 11.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Tag(
                            label:
                                prepStatusLabels[exam.prepStatus.clamp(0, 3)],
                            color: palette.danger,
                          ),
                        ],
                      ),
                    ),
                SectionHeader(
                  title: 'Notes',
                  subtitle: notes.isEmpty
                      ? 'Ideas and summaries for this subject.'
                      : '${notes.length} ${notes.length == 1 ? 'note' : 'notes'}.',
                  actionLabel: 'Add',
                  onAction: () => pushNoteEditor(context, subjectId: subjectId),
                ),
                if (notes.isEmpty)
                  EmptyState(
                    icon: Icons.sticky_note_2_rounded,
                    title: 'No notes yet',
                    message: 'Capture a thought, a formula or a summary for this subject.',
                    actionLabel: 'Write a note',
                    onAction: () =>
                        pushNoteEditor(context, subjectId: subjectId),
                    compact: true,
                  )
                else
                  for (final note in notes.take(3))
                    StudiqCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      radius: AppRadius.panel,
                      onTap: () => pushNoteEditor(context, note: note),
                      child: Row(
                        children: [
                          IconTile(
                            icon: note.pinned
                                ? Icons.push_pin_rounded
                                : Icons.sticky_note_2_rounded,
                            color: palette.warning,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  note.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.titleMedium?.copyWith(
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  note.preview,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.bodySmall?.copyWith(
                                    fontSize: 11.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                if (subject.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  PremiumBanner(
                    title: 'About this subject',
                    message: subject.description,
                    icon: Icons.info_outline_rounded,
                    color: color,
                  ),
                ],
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
