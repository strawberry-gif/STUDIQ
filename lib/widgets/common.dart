import 'package:flutter/material.dart';

import '../core/design.dart';
import '../core/utils.dart';
import '../data/models/assignment.dart';
import '../data/models/schedule.dart';
import '../data/models/subject.dart';
import 'controls.dart';
import 'surfaces.dart';

class SubjectAvatar extends StatelessWidget {
  const SubjectAvatar({
    super.key,
    required this.subject,
    this.size = 44,
    this.icon = Icons.menu_book_rounded,
  });

  final Subject? subject;
  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final color = subjectColor(subject?.color ?? 0);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.2 : 0.13),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(
        icon,
        size: size * 0.46,
        color: context.isDark ? Color.lerp(color, Colors.white, 0.28) : color,
      ),
    );
  }
}

class TaskCheck extends StatelessWidget {
  const TaskCheck({
    super.key,
    required this.completed,
    required this.onTap,
    this.size = 26,
  });

  final bool completed;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      checked: completed,
      button: true,
      label: completed ? 'Mark task incomplete' : 'Mark task complete',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: completed ? palette.success : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(
              color: completed ? palette.success : palette.faint,
              width: 1.8,
            ),
          ),
          child: completed
              ? Icon(
                  Icons.check_rounded,
                  size: size * 0.62,
                  color: Colors.white,
                )
              : null,
        ),
      ),
    );
  }
}

class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.assignment,
    required this.subject,
    required this.onTap,
    required this.onToggle,
    this.onMenu,
    this.showSubject = true,
    this.margin = const EdgeInsets.only(bottom: 8),
  });

  final Assignment assignment;
  final Subject? subject;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final VoidCallback? onMenu;
  final bool showSubject;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final now = DateTime.now();
    final overdue = !assignment.isCompleted && assignment.dueAt.isBefore(now);
    final color = subjectColor(subject?.color ?? 0);
    return StudiqCard(
      margin: margin,
      padding: const EdgeInsets.fromLTRB(13, 12, 8, 12),
      radius: AppRadius.panel,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: TaskCheck(
              completed: assignment.isCompleted,
              onTap: onToggle,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        assignment.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleMedium?.copyWith(
                          fontSize: 14.2,
                          color: assignment.isCompleted
                              ? palette.muted
                              : palette.ink,
                          decoration: assignment.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                          decorationColor: palette.muted,
                        ),
                      ),
                    ),
                    if (assignment.priority > 0) ...[
                      const SizedBox(width: 6),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.flag_rounded,
                          size: 13,
                          color: priorityColor(assignment.priority, context),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (showSubject && subject != null) ...[
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          subject!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall?.copyWith(
                            fontSize: 11.3,
                            color: palette.muted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        '·',
                        style: context.text.bodySmall?.copyWith(
                          color: palette.faint,
                        ),
                      ),
                      const SizedBox(width: 7),
                    ],
                    Icon(
                      overdue
                          ? Icons.error_outline_rounded
                          : Icons.schedule_rounded,
                      size: 12,
                      color: overdue ? palette.danger : palette.faint,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        assignment.isCompleted
                            ? 'Completed'
                            : Dates.deadline(assignment.dueAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(
                          fontSize: 11.3,
                          color: overdue ? palette.danger : palette.muted,
                          fontWeight: overdue
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (onMenu != null)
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
            )
          else
            const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class ClassRow extends StatelessWidget {
  const ClassRow({
    super.key,
    required this.schedule,
    required this.subject,
    this.onTap,
    this.onMenu,
    this.showDay = false,
    this.margin = const EdgeInsets.only(bottom: 8),
  });

  final Schedule schedule;
  final Subject? subject;
  final VoidCallback? onTap;
  final VoidCallback? onMenu;
  final bool showDay;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = subjectColor(subject?.color ?? 0);
    return StudiqCard(
      margin: margin,
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      radius: AppRadius.panel,
      onTap: onTap,
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Dates.timeFromMinutes(schedule.startMinutes),
                  style: context.text.labelMedium?.copyWith(
                    fontSize: 12.2,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  Dates.timeFromMinutes(schedule.endMinutes),
                  style: context.text.bodySmall?.copyWith(fontSize: 10.6),
                ),
                if (showDay) ...[
                  const SizedBox(height: 4),
                  Text(
                    Dates.weekdayShort(schedule.dayOfWeek),
                    style: context.text.labelSmall?.copyWith(
                      fontSize: 9,
                      letterSpacing: 0.4,
                      color: color,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Container(
            width: 4,
            height: 42,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subject?.name ?? 'Class',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium?.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (subject != null && subject!.code.isNotEmpty)
                      subject!.code,
                    schedule.room.isNotEmpty
                        ? schedule.room
                        : (subject?.room ?? ''),
                  ].where((e) => e.isNotEmpty).join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(fontSize: 11.4),
                ),
              ],
            ),
          ),
          if (onMenu != null)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onMenu,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  Icons.more_vert_rounded,
                  size: 18,
                  color: palette.faint,
                ),
              ),
            )
          else
            Icon(Icons.chevron_right_rounded, size: 18, color: palette.faint),
        ],
      ),
    );
  }
}

class SettingSwitch extends StatelessWidget {
  const SettingSwitch({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.color,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? color;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tone = color ?? palette.accent;
    return StudiqCard(
      padding: const EdgeInsets.all(3),
      radius: AppRadius.panel,
      child: SwitchListTile.adaptive(
        value: value,
        onChanged: enabled ? onChanged : null,
        activeTrackColor: palette.accent,
        contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 0),
        secondary: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: tone.withValues(alpha: context.isDark ? 0.18 : 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: tone),
        ),
        title: Text(
          title,
          style: context.text.titleMedium?.copyWith(fontSize: 14),
        ),
        subtitle: subtitle == null
            ? null
            : Text(subtitle!, style: context.text.bodySmall),
      ),
    );
  }
}

class SheetActions extends StatelessWidget {
  const SheetActions({
    super.key,
    required this.onCancel,
    required this.onSubmit,
    this.submitLabel = 'Save',
    this.cancelLabel = 'Cancel',
    this.loading = false,
    this.danger = false,
  });

  final VoidCallback onCancel;
  final VoidCallback onSubmit;
  final String submitLabel;
  final String cancelLabel;
  final bool loading;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SecondaryButton(
            label: cancelLabel,
            onPressed: loading ? null : onCancel,
            height: 48,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: PrimaryButton(
            label: submitLabel,
            onPressed: loading ? null : onSubmit,
            loading: loading,
            height: 48,
            danger: danger,
            icon: loading ? null : Icons.check_rounded,
          ),
        ),
      ],
    );
  }
}

class StatBlock extends StatelessWidget {
  const StatBlock({
    super.key,
    required this.value,
    required this.label,
    this.icon,
    this.color,
    this.centered = false,
  });

  final String value;
  final String label;
  final IconData? icon;
  final Color? color;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tone = color ?? palette.accent;
    return Column(
      crossAxisAlignment: centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: tone),
              const SizedBox(width: 5),
            ],
            Text(
              value,
              style: context.text.headlineSmall?.copyWith(
                fontSize: 20,
                color: palette.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(label, style: context.text.bodySmall?.copyWith(fontSize: 11)),
      ],
    );
  }
}

class PremiumBanner extends StatelessWidget {
  const PremiumBanner({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.auto_awesome_rounded,
    this.color,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final IconData icon;
  final Color? color;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tone = color ?? palette.accent;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: palette.isDark ? 0.12 : 0.07),
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(color: tone.withValues(alpha: 0.16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: tone),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.text.titleSmall?.copyWith(fontSize: 13),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: context.text.bodySmall?.copyWith(
                    fontSize: 11.6,
                    height: 1.45,
                  ),
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 7),
                  GestureDetector(
                    onTap: onAction,
                    child: Text(
                      actionLabel!,
                      style: context.text.labelMedium?.copyWith(
                        fontSize: 11.5,
                        color: tone,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
