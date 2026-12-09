import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../data/models/subject.dart';
import '../../navigation.dart';
import '../../state/app_state.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/fields.dart';
import '../../widgets/surfaces.dart';

class SubjectsScreen extends StatefulWidget {
  const SubjectsScreen({super.key});

  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends State<SubjectsScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Subject> _filtered(AppState state) {
    if (_query.trim().isEmpty) return state.subjects;
    final query = _query.toLowerCase();
    return state.subjects
        .where(
          (subject) =>
              subject.name.toLowerCase().contains(query) ||
              subject.code.toLowerCase().contains(query) ||
              subject.instructor.toLowerCase().contains(query),
        )
        .toList();
  }

  Future<void> _menu(Subject subject) async {
    final state = AppScope.read(context);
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
          label: 'Open subject',
          icon: Icons.open_in_new_rounded,
          onTap: () => pushSubjectDetail(context, subject),
        ),
        ActionMenuItem(
          label: 'Delete subject',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () async {
            final confirmed = await confirmDialog(
              context,
              title: 'Delete ${subject.name}?',
              message: 'This also removes its classes, tasks, exams, grades and notes. This cannot be undone.',
              icon: Icons.delete_outline_rounded,
            );
            if (confirmed) await state.deleteSubject(subject.id!);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final subjects = _filtered(state);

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
                  title: 'Subjects',
                  eyebrow: '${state.subjects.length} in your semester',
                  subtitle: state.subjects.isEmpty
                      ? 'Every academic home starts with one subject.'
                      : 'The centre of gravity for classes, tasks, exams and grades.',
                  onBack: () => Navigator.of(context).pop(),
                  actions: [
                    CircleIconButton(
                      icon: Icons.add_rounded,
                      filled: true,
                      onPressed: () => openSubjectForm(context),
                      tooltip: 'Add subject',
                    ),
                  ],
                ),
                SearchInput(
                  controller: _search,
                  hint: 'Search subjects',
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: 16),
                if (subjects.isEmpty)
                  EmptyState(
                    icon: Icons.menu_book_rounded,
                    title: _query.isEmpty ? 'No subjects yet' : 'No matches',
                    message: _query.isEmpty
                        ? 'Add your first subject to unlock your schedule, tasks, exams and grade tracking.'
                        : 'Try a different name, code or instructor.',
                    actionLabel: _query.isEmpty ? 'Add a subject' : null,
                    onAction: _query.isEmpty
                        ? () => openSubjectForm(context)
                        : null,
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final twoColumns = constraints.maxWidth > 400;
                      final width = twoColumns
                          ? (constraints.maxWidth - 10) / 2
                          : constraints.maxWidth;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final subject in subjects)
                            SizedBox(
                              width: width,
                              child: _SubjectCard(
                                subject: subject,
                                average: state.subjectAverage(subject.id!),
                                pendingTasks: state
                                    .assignmentsForSubject(subject.id!)
                                    .where((a) => !a.isCompleted)
                                    .length,
                                exams: state.nextExamForSubject(subject.id!),
                                color: subjectColor(subject.color),
                                onTap: () =>
                                    pushSubjectDetail(context, subject),
                                onMenu: () => _menu(subject),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                const SizedBox(height: 14),
                if (subjects.isNotEmpty)
                  Center(
                    child: Text(
                      'Tap a subject for the full picture · long-press for options',
                      style: context.text.bodySmall?.copyWith(
                        fontSize: 10.8,
                        color: palette.faint,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({
    required this.subject,
    required this.average,
    required this.pendingTasks,
    required this.exams,
    required this.color,
    required this.onTap,
    required this.onMenu,
  });

  final Subject subject;
  final double? average;
  final int pendingTasks;
  final int exams;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final passing = AppScope.of(context).gradeConfig.passingGrade;
    return StudiqCard(
      padding: EdgeInsets.zero,
      clip: true,
      onTap: onTap,
      onLongPress: onMenu,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withValues(alpha: palette.isDark ? 0.18 : 0.10),
              palette.surface,
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SubjectAvatar(subject: subject, size: 40),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceStrong,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: palette.border),
                  ),
                  child: Text(
                    average == null ? '—' : '${average!.round()}%',
                    style: context.text.labelMedium?.copyWith(
                      fontSize: 11,
                      color: average == null
                          ? palette.faint
                          : (average! >= passing
                                ? palette.success
                                : palette.danger),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Text(
              subject.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleMedium?.copyWith(
                fontSize: 14.5,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subject.subtitle.isEmpty ? 'No code set' : subject.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall?.copyWith(fontSize: 11),
            ),
            const SizedBox(height: 11),
            SizedBox(
              height: 1,
              child: Divider(
                color: palette.border.withValues(alpha: 0.8),
                height: 1,
              ),
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Icon(Icons.task_alt_rounded, size: 12, color: palette.muted),
                const SizedBox(width: 3),
                Text(
                  '$pendingTasks',
                  style: context.text.bodySmall?.copyWith(fontSize: 10.6),
                ),
                const SizedBox(width: 9),
                Icon(Icons.flag_rounded, size: 12, color: palette.muted),
                const SizedBox(width: 3),
                Text(
                  '$exams',
                  style: context.text.bodySmall?.copyWith(fontSize: 10.6),
                ),
                const Spacer(),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onMenu,
                  child: Icon(
                    Icons.more_horiz_rounded,
                    size: 17,
                    color: palette.faint,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
