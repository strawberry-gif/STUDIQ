import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../data/models/assignment.dart';
import '../../navigation.dart';
import '../../state/app_state.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/fields.dart';
import '../../widgets/surfaces.dart';

enum _TaskFilter { all, today, upcoming, overdue, done }

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final TextEditingController _search = TextEditingController();
  _TaskFilter _filter = _TaskFilter.all;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Assignment> _tasksFor(AppState state) {
    final source = switch (_filter) {
      _TaskFilter.all => state.pendingTasks,
      _TaskFilter.today => state.dueTodayTasks,
      _TaskFilter.upcoming => state.upcomingTasks,
      _TaskFilter.overdue => state.overdueTasks,
      _TaskFilter.done => state.completedAssignments,
    };
    if (_query.trim().isEmpty) return source;
    final query = _query.trim().toLowerCase();
    return source.where((task) {
      final subject = state.subjectById(task.subjectId)?.name ?? '';
      return task.title.toLowerCase().contains(query) ||
          task.description.toLowerCase().contains(query) ||
          subject.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _menu(Assignment task) async {
    final state = AppScope.read(context);
    await showActionMenu(
      context,
      title: task.title,
      items: [
        ActionMenuItem(
          label: 'Edit task',
          icon: Icons.edit_rounded,
          onTap: () => openAssignmentForm(context, assignment: task),
        ),
        ActionMenuItem(
          label: task.isCompleted ? 'Mark incomplete' : 'Mark complete',
          icon: task.isCompleted
              ? Icons.radio_button_unchecked_rounded
              : Icons.check_circle_outline_rounded,
          color: context.palette.success,
          onTap: () => state.toggleAssignment(task),
        ),
        ActionMenuItem(
          label: 'Delete task',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () async {
            final confirmed = await confirmDialog(
              context,
              title: 'Delete this task?',
              message:
                  '“${task.title}” will be removed permanently. This cannot be undone.',
              icon: Icons.delete_outline_rounded,
            );
            if (confirmed) await state.deleteAssignment(task.id!);
          },
        ),
      ],
    );
  }

  Future<void> _clearCompleted() async {
    final state = AppScope.read(context);
    final completed = state.completedAssignments;
    if (completed.isEmpty) return;
    final confirmed = await confirmDialog(
      context,
      title: 'Clear completed tasks?',
      message:
          '${completed.length} completed ${completed.length == 1 ? 'task' : 'tasks'} will be removed from your history.',
      confirmLabel: 'Clear',
      icon: Icons.cleaning_services_rounded,
    );
    if (!confirmed) return;
    for (final task in completed) {
      await state.deleteAssignment(task.id!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final tasks = _tasksFor(state);
    final completion = state.taskCompletionRate;

    return SafeArea(
      bottom: false,
      child: ScreenBody(
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          children: [
            ScreenHeader(
              title: 'Tasks',
              eyebrow:
                  '${state.pendingTasks.length} open · ${state.completedAssignments.length} done',
              subtitle: state.overdueTasks.isEmpty
                  ? 'A clear list is a calm mind.'
                  : '${state.overdueTasks.length} ${state.overdueTasks.length == 1 ? 'task is' : 'tasks are'} past due — start with the smallest.',
              actions: [
                CircleIconButton(
                  icon: Icons.add_rounded,
                  filled: true,
                  onPressed: () => openAssignmentForm(context),
                  tooltip: 'Add task',
                ),
              ],
            ),
            StudiqCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Completion',
                          style: context.text.titleMedium?.copyWith(
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      Text(
                        '${(completion * 100).round()}%',
                        style: context.text.titleMedium?.copyWith(
                          fontSize: 14,
                          color: palette.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ProgressBar(value: completion),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: StatBlock(
                          value: '${state.dueTodayTasks.length}',
                          label: 'Due today',
                          icon: Icons.today_rounded,
                          color: palette.accent,
                        ),
                      ),
                      Expanded(
                        child: StatBlock(
                          value: '${state.overdueTasks.length}',
                          label: 'Overdue',
                          icon: Icons.error_outline_rounded,
                          color: palette.danger,
                        ),
                      ),
                      Expanded(
                        child: StatBlock(
                          value: '${state.completedThisWeekCount}',
                          label: 'Done this week',
                          icon: Icons.check_circle_rounded,
                          color: palette.success,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SearchInput(
              controller: _search,
              hint: 'Search tasks',
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  FilterPill(
                    label: 'All',
                    selected: _filter == _TaskFilter.all,
                    count: state.pendingTasks.length,
                    onTap: () => setState(() => _filter = _TaskFilter.all),
                  ),
                  const SizedBox(width: 7),
                  FilterPill(
                    label: 'Today',
                    selected: _filter == _TaskFilter.today,
                    count: state.dueTodayTasks.length,
                    onTap: () => setState(() => _filter = _TaskFilter.today),
                  ),
                  const SizedBox(width: 7),
                  FilterPill(
                    label: 'Upcoming',
                    selected: _filter == _TaskFilter.upcoming,
                    count: state.upcomingTasks.length,
                    onTap: () => setState(() => _filter = _TaskFilter.upcoming),
                  ),
                  const SizedBox(width: 7),
                  FilterPill(
                    label: 'Overdue',
                    selected: _filter == _TaskFilter.overdue,
                    count: state.overdueTasks.length,
                    onTap: () => setState(() => _filter = _TaskFilter.overdue),
                  ),
                  const SizedBox(width: 7),
                  FilterPill(
                    label: 'Done',
                    selected: _filter == _TaskFilter.done,
                    count: state.completedAssignments.length,
                    onTap: () => setState(() => _filter = _TaskFilter.done),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_filter == _TaskFilter.done && tasks.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _clearCompleted,
                  icon: Icon(
                    Icons.cleaning_services_rounded,
                    size: 16,
                    color: palette.muted,
                  ),
                  label: Text(
                    'Clear completed',
                    style: context.text.labelMedium?.copyWith(
                      color: palette.muted,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ),
            if (tasks.isEmpty)
              EmptyState(
                icon: switch (_filter) {
                  _TaskFilter.done => Icons.task_alt_rounded,
                  _TaskFilter.overdue => Icons.sentiment_satisfied_rounded,
                  _ => Icons.task_alt_rounded,
                },
                title: switch (_filter) {
                  _TaskFilter.done => 'Nothing completed yet',
                  _TaskFilter.overdue => 'Nothing overdue',
                  _TaskFilter.today => 'No tasks due today',
                  _TaskFilter.upcoming => 'No upcoming tasks',
                  _TaskFilter.all => 'Your list is clear',
                },
                message: switch (_filter) {
                  _TaskFilter.done => 'Finished tasks will collect here so you can see how far you have come.',
                  _TaskFilter.overdue =>
                    'Everything is on time. Keep it that way, gently.',
                  _TaskFilter.today =>
                    'Today is open. Add a task if something needs doing.',
                  _TaskFilter.upcoming =>
                    'Plan ahead when you are ready — there is no rush.',
                  _TaskFilter.all => 'Add a task when something comes up. One small step at a time.',
                },
                actionLabel: _filter == _TaskFilter.done ? null : 'Add a task',
                onAction: _filter == _TaskFilter.done
                    ? null
                    : () => openAssignmentForm(context),
              )
            else
              for (final task in tasks)
                TaskTile(
                  assignment: task,
                  subject: state.subjectById(task.subjectId),
                  onTap: () => openAssignmentForm(context, assignment: task),
                  onToggle: () => state.toggleAssignment(task),
                  onMenu: () => _menu(task),
                ),
            if (tasks.isNotEmpty) ...[
              const SizedBox(height: 4),
              Center(
                child: Text(
                  _query.trim().isEmpty
                      ? '${tasks.length} ${tasks.length == 1 ? 'task' : 'tasks'} · everything stays on this device'
                      : '${tasks.length} ${tasks.length == 1 ? 'result' : 'results'} for “$_query”',
                  style: context.text.bodySmall?.copyWith(
                    fontSize: 10.8,
                    color: palette.faint,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}
