import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../data/models/grade_config.dart';
import '../../navigation.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/fields.dart';
import '../../widgets/surfaces.dart';
import '../more/more_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _setTheme(BuildContext context, ThemeMode mode) async {
    await AppScope.read(context).setThemeMode(mode);
  }

  Future<void> _setNotifications(BuildContext context, bool value) async {
    final state = AppScope.read(context);
    if (!value) {
      await state.setSetting('notifications_enabled', '0');
      return;
    }
    final granted = await state.requestNotificationPermission();
    await state.setSetting('notifications_enabled', '1');
    if (!granted && context.mounted) {
      showSnack(
        context,
        'Allow STUDIQ notifications in Android settings to see reminders.',
        icon: Icons.notifications_off_rounded,
      );
    }
  }

  Future<void> _pickLead(BuildContext context) async {
    final state = AppScope.read(context);
    final options = [5, 10, 15, 30, 60];
    final selected = await showStudiqSheet<int>(
      context: context,
      builder: (sheetContext) => SheetBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              title: 'Reminder lead time',
              subtitle: 'How early should notifications arrive?',
              icon: Icons.notifications_active_rounded,
              onClose: () => Navigator.of(sheetContext).pop(),
            ),
            const SizedBox(height: 16),
            for (final minutes in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: StudiqCard(
                  padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
                  radius: AppRadius.inner,
                  onTap: () => Navigator.of(sheetContext).pop(minutes),
                  child: Row(
                    children: [
                      IconTile(
                        icon: Icons.schedule_rounded,
                        color: state.notificationLeadMinutes == minutes
                            ? sheetContext.palette.accent
                            : sheetContext.palette.muted,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          minutes == 60
                              ? '1 hour before'
                              : '$minutes minutes before',
                          style: sheetContext.text.titleMedium?.copyWith(
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Icon(
                        state.notificationLeadMinutes == minutes
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 20,
                        color: state.notificationLeadMinutes == minutes
                            ? sheetContext.palette.accent
                            : sheetContext.palette.faint,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (selected != null) {
      await state.setSetting('notif_lead_minutes', selected.toString());
      if (context.mounted) showSnack(context, 'Lead time updated');
    }
  }

  Future<void> _pickStudyTime(BuildContext context) async {
    final state = AppScope.read(context);
    final parts = state.dailyStudyTime.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.first) ?? 19,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
    final picked = await pickTime(
      context,
      initial: initial,
      helpText: 'Daily study reminder',
    );
    if (picked == null) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    await state.setSetting('daily_study_time', value);
    if (context.mounted) {
      showSnack(context, 'Daily reminder set for ${picked.format(context)}');
    }
  }

  Future<void> _testNotification(BuildContext context) async {
    final state = AppScope.read(context);
    final granted = await state.requestNotificationPermission();
    if (!context.mounted) return;
    if (!granted) {
      showSnack(
        context,
        'Notification permission was not granted.',
        icon: Icons.notifications_off_rounded,
      );
      return;
    }
    await state.notifications.showNow(
      title: 'STUDIQ is ready',
      body: 'This is how your reminders will look.',
    );
    if (context.mounted) showSnack(context, 'Test notification sent');
  }

  Future<void> _clearData(BuildContext context) async {
    final state = AppScope.read(context);
    final confirmed = await confirmDialog(
      context,
      title: 'Erase all STUDIQ data?',
      message: 'Every subject, task, exam, grade, note, reviewer and focus session will be removed. Make a backup first if you might want them back. This cannot be undone.',
      confirmLabel: 'Erase everything',
      icon: Icons.delete_forever_rounded,
    );
    if (!confirmed) return;
    await state.clearAllData();
    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final notifications = state.notificationsEnabled;
    final config = state.gradeConfig;
    final themeMode = state.themeMode;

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
                  title: 'Settings',
                  eyebrow: 'Preferences',
                  subtitle: 'Make STUDIQ feel like your own study space.',
                  onBack: () => Navigator.of(context).pop(),
                ),
                StudiqCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 2,
                  ),
                  child: InfoRow(
                    icon: Icons.person_rounded,
                    title: state.displayName.trim().isEmpty
                        ? 'Your profile'
                        : state.displayName,
                    subtitle: state.profileSubtitle,
                    trailing: const Icon(Icons.edit_rounded, size: 17),
                    onTap: () => showProfileSheet(context),
                    showChevron: true,
                  ),
                ),
                SectionHeader(
                  title: 'Appearance',
                  subtitle: 'Choose how STUDIQ looks, or follow your phone.',
                ),
                StudiqCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ToggleSegment<ThemeMode>(
                        values: const [
                          ThemeMode.system,
                          ThemeMode.light,
                          ThemeMode.dark,
                        ],
                        selected: themeMode,
                        labelBuilder: (value) => switch (value) {
                          ThemeMode.system => 'System',
                          ThemeMode.light => 'Light',
                          ThemeMode.dark => 'Dark',
                        },
                        iconBuilder: (value) => switch (value) {
                          ThemeMode.system => Icons.brightness_auto_rounded,
                          ThemeMode.light => Icons.light_mode_rounded,
                          ThemeMode.dark => Icons.dark_mode_rounded,
                        },
                        onChanged: (value) => _setTheme(context, value),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'The warm ivory palette is tuned for long study sessions in both light and dark.',
                        style: context.text.bodySmall?.copyWith(fontSize: 10.8),
                      ),
                    ],
                  ),
                ),
                SectionHeader(
                  title: 'Notifications',
                  subtitle: 'Local reminders only — nothing is sent online.',
                ),
                SettingSwitch(
                  icon: Icons.notifications_active_rounded,
                  title: 'Notifications',
                  subtitle: notifications
                      ? 'Class, deadline, exam and focus reminders'
                      : 'All STUDIQ notifications are paused',
                  value: notifications,
                  onChanged: (value) => _setNotifications(context, value),
                ),
                const SizedBox(height: 8),
                SettingSwitch(
                  icon: Icons.calendar_month_rounded,
                  title: 'Class reminders',
                  subtitle: 'Before each class on your schedule',
                  value: state.classReminders,
                  enabled: notifications,
                  onChanged: (value) =>
                      state.setSetting('notif_classes', value ? '1' : '0'),
                ),
                const SizedBox(height: 8),
                SettingSwitch(
                  icon: Icons.task_alt_rounded,
                  title: 'Deadline reminders',
                  subtitle: 'The day before and shortly before tasks are due',
                  value: state.taskReminders,
                  enabled: notifications,
                  color: palette.warning,
                  onChanged: (value) =>
                      state.setSetting('notif_tasks', value ? '1' : '0'),
                ),
                const SizedBox(height: 8),
                SettingSwitch(
                  icon: Icons.flag_rounded,
                  title: 'Exam reminders',
                  subtitle: 'The day before and two hours before',
                  value: state.examReminders,
                  enabled: notifications,
                  color: palette.danger,
                  onChanged: (value) =>
                      state.setSetting('notif_exams', value ? '1' : '0'),
                ),
                const SizedBox(height: 8),
                SettingSwitch(
                  icon: Icons.self_improvement_rounded,
                  title: 'Daily study nudge',
                  subtitle: 'A gentle reminder to open Focus',
                  value: state.dailyStudyReminders,
                  enabled: notifications,
                  color: palette.success,
                  onChanged: (value) =>
                      state.setSetting('notif_daily_study', value ? '1' : '0'),
                ),
                if (notifications) ...[
                  const SizedBox(height: 10),
                  StudiqCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 2,
                    ),
                    child: Column(
                      children: [
                        InfoRow(
                          icon: Icons.schedule_rounded,
                          title: 'Class lead time',
                          subtitle:
                              '${state.notificationLeadMinutes} minutes before class',
                          onTap: () => _pickLead(context),
                          showChevron: true,
                        ),
                        SoftDivider(),
                        InfoRow(
                          icon: Icons.bedtime_outlined,
                          title: 'Daily nudge',
                          subtitle: state.dailyStudyTime,
                          onTap: () => _pickStudyTime(context),
                          showChevron: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SecondaryButton(
                    label: 'Send a test notification',
                    icon: Icons.notifications_none_rounded,
                    height: 46,
                    onPressed: () => _testNotification(context),
                  ),
                ],
                SectionHeader(
                  title: 'Focus goal',
                  subtitle: 'A daily target that feels kind, not punishing.',
                ),
                StudiqCard(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconTile(
                            icon: Icons.local_fire_department_rounded,
                            color: palette.warning,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Daily focus goal',
                                  style: context.text.titleMedium?.copyWith(
                                    fontSize: 13.5,
                                  ),
                                ),
                                Text(
                                  '${Dates.minutesLabel(state.todayStudyMinutes)} focused today',
                                  style: context.text.bodySmall?.copyWith(
                                    fontSize: 10.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          QuantityStepper(
                            value: state.dailyStudyGoal,
                            min: 15,
                            max: 480,
                            step: 15,
                            suffix: 'min',
                            onChanged: (value) => state.setSetting(
                              'daily_study_goal',
                              value.toString(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ProgressBar(
                        value: state.dailyStudyGoal == 0
                            ? 0
                            : state.todayStudyMinutes / state.dailyStudyGoal,
                      ),
                    ],
                  ),
                ),
                SectionHeader(
                  title: 'Grading',
                  subtitle: 'Control how averages are calculated.',
                ),
                StudiqCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 2,
                  ),
                  child: InfoRow(
                    icon: Icons.functions_rounded,
                    title: config.mode.label,
                    subtitle:
                        'Passing mark ${config.passingGrade.round()}%${config.mode == GradeMode.weighted ? ' · ${config.totalWeight.round()}% total weight' : ''}',
                    onTap: () => openGradeConfig(context),
                    showChevron: true,
                  ),
                ),
                SectionHeader(
                  title: 'Data & privacy',
                  subtitle: 'Your library belongs to you.',
                ),
                StudiqCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 2,
                  ),
                  child: Column(
                    children: [
                      InfoRow(
                        icon: Icons.backup_rounded,
                        title: 'Backup & restore',
                        subtitle: 'Export a JSON copy or restore one',
                        onTap: () => pushBackup(context),
                        showChevron: true,
                      ),
                      SoftDivider(),
                      InfoRow(
                        icon: Icons.notifications_none_rounded,
                        title: 'Custom reminders',
                        subtitle:
                            '${state.reminders.length} ${state.reminders.length == 1 ? 'reminder' : 'reminders'}',
                        onTap: () => pushReminders(context),
                        showChevron: true,
                      ),
                      SoftDivider(),
                      InfoRow(
                        icon: Icons.delete_forever_rounded,
                        title: 'Erase all data',
                        subtitle: 'Remove everything from this device',
                        color: palette.danger,
                        onTap: () => _clearData(context),
                        showChevron: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                StudiqCard(
                  padding: const EdgeInsets.all(15),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconTile(
                        icon: Icons.lock_outline_rounded,
                        color: palette.success,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Offline and private',
                              style: context.text.titleMedium?.copyWith(
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'STUDIQ stores everything in a local SQLite database. There is no account, analytics or network sync.',
                              style: context.text.bodySmall?.copyWith(
                                fontSize: 11,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Text(
                    'STUDIQ 1.0.0 · made for focused students',
                    style: context.text.labelSmall?.copyWith(
                      fontSize: 9.3,
                      letterSpacing: 0.8,
                      color: palette.faint,
                    ),
                  ),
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
