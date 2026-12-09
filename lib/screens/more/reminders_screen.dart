import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../data/models/reminder.dart';
import '../../navigation.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/surfaces.dart';

class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key});

  Future<void> _menu(BuildContext context, Reminder reminder) async {
    final state = AppScope.read(context);
    await showActionMenu(
      context,
      title: reminder.title,
      items: [
        ActionMenuItem(
          label: 'Edit reminder',
          icon: Icons.edit_rounded,
          onTap: () => openReminderForm(context, reminder: reminder),
        ),
        ActionMenuItem(
          label: reminder.enabled ? 'Pause reminder' : 'Enable reminder',
          icon: reminder.enabled
              ? Icons.notifications_off_outlined
              : Icons.notifications_active_outlined,
          color: reminder.enabled
              ? context.palette.muted
              : context.palette.success,
          onTap: () => state.toggleReminder(reminder),
        ),
        ActionMenuItem(
          label: 'Delete reminder',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () async {
            final confirmed = await confirmDialog(
              context,
              title: 'Delete this reminder?',
              message:
                  '“${reminder.title}” will be removed and its notification cancelled.',
              icon: Icons.delete_outline_rounded,
            );
            if (confirmed) await state.deleteReminder(reminder.id!);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final reminders = List<Reminder>.from(state.reminders)
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    final active = reminders.where((r) => r.enabled).length;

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
                  title: 'Reminders',
                  eyebrow: '$active active · ${reminders.length} total',
                  subtitle: 'Custom nudges for anything your timetable does not cover.',
                  onBack: () => Navigator.of(context).pop(),
                  actions: [
                    CircleIconButton(
                      icon: Icons.add_rounded,
                      filled: true,
                      onPressed: () => openReminderForm(context),
                      tooltip: 'Add reminder',
                    ),
                  ],
                ),
                if (reminders.isNotEmpty)
                  StudiqCard(
                    padding: const EdgeInsets.all(15),
                    child: Row(
                      children: [
                        Expanded(
                          child: StatBlock(
                            value: '$active',
                            label: 'Active',
                            icon: Icons.notifications_active_rounded,
                            color: palette.success,
                          ),
                        ),
                        Expanded(
                          child: StatBlock(
                            value: '${reminders.length - active}',
                            label: 'Paused',
                            icon: Icons.notifications_off_outlined,
                            color: palette.muted,
                          ),
                        ),
                        Expanded(
                          child: StatBlock(
                            value:
                                '${reminders.where((r) => r.repeat != 'none').length}',
                            label: 'Repeating',
                            icon: Icons.repeat_rounded,
                            color: palette.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                SectionHeader(
                  title: reminders.isEmpty
                      ? 'Nothing scheduled'
                      : 'Your reminders',
                  subtitle: reminders.isEmpty
                      ? 'Create one for a study block, a rehearsal or a phone call home.'
                      : 'Toggle one off to pause it without deleting the details.',
                ),
                if (reminders.isEmpty)
                  EmptyState(
                    icon: Icons.notifications_none_rounded,
                    title: 'No reminders yet',
                    message: 'Class times and task deadlines are already handled automatically. Use reminders for everything else.',
                    actionLabel: 'Create a reminder',
                    onAction: () => openReminderForm(context),
                  )
                else
                  for (final reminder in reminders)
                    _ReminderCard(
                      reminder: reminder,
                      onToggle: () => state.toggleReminder(reminder),
                      onTap: () =>
                          openReminderForm(context, reminder: reminder),
                      onMenu: () => _menu(context, reminder),
                    ),
                const SizedBox(height: 12),
                PremiumBanner(
                  title: 'Local notifications',
                  message: 'STUDIQ schedules reminders on this device only. Exact timing can vary slightly when Android is conserving battery.',
                  icon: Icons.notifications_active_outlined,
                  color: palette.accent,
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.reminder,
    required this.onToggle,
    required this.onTap,
    required this.onMenu,
  });

  final Reminder reminder;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final overdue = reminder.scheduledAt.isBefore(DateTime.now());
    final color = !reminder.enabled
        ? palette.faint
        : reminder.repeat != 'none'
        ? palette.accent
        : palette.success;
    return StudiqCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(13, 11, 6, 11),
      radius: AppRadius.panel,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: color.withValues(alpha: palette.isDark ? 0.18 : 0.11),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              reminder.repeat == 'none'
                  ? Icons.notifications_none_rounded
                  : Icons.notifications_active_rounded,
              color: color,
              size: 21,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reminder.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium?.copyWith(
                    fontSize: 13.4,
                    color: reminder.enabled ? palette.ink : palette.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  reminder.body.trim().isEmpty ? 'No notes' : reminder.body,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(fontSize: 10.8),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 11,
                      color: overdue && reminder.repeat == 'none'
                          ? palette.danger
                          : palette.faint,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        overdue && reminder.repeat == 'none'
                            ? 'Passed · ${Dates.deadline(reminder.scheduledAt)}'
                            : Dates.deadline(reminder.scheduledAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(
                          fontSize: 10,
                          color: overdue && reminder.repeat == 'none'
                              ? palette.danger
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Tag(label: repeatLabel(reminder.repeat), color: color),
                  ],
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: reminder.enabled,
            onChanged: (_) => onToggle(),
            activeTrackColor: palette.accent,
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onMenu,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Icon(
                Icons.more_vert_rounded,
                size: 17,
                color: palette.faint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
