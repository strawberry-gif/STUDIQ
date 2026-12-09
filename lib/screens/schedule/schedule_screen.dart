import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../data/models/schedule.dart';
import '../../navigation.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/surfaces.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  int _selectedDay = DateTime.now().weekday;
  bool _weekView = false;

  Future<void> _openMenu(Schedule schedule, String subjectName) {
    final state = AppScope.read(context);
    return showActionMenu(
      context,
      title: subjectName,
      items: [
        ActionMenuItem(
          label: 'Edit class',
          icon: Icons.edit_rounded,
          onTap: () => openScheduleForm(context, schedule: schedule),
        ),
        ActionMenuItem(
          label: 'Delete class',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () async {
            final confirmed = await confirmDialog(
              context,
              title: 'Delete this class?',
              message:
                  '$subjectName at ${Dates.timeFromMinutes(schedule.startMinutes)} will be removed from your timetable.',
              icon: Icons.delete_outline_rounded,
            );
            if (confirmed) await state.deleteSchedule(schedule.id!);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final now = DateTime.now();
    final weekStart = Dates.startOfWeek(now);
    final daySchedules = state.schedulesForDay(_selectedDay);
    final totalMinutes = state.schedules.fold<int>(
      0,
      (sum, s) => sum + (s.endMinutes - s.startMinutes),
    );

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
              title: 'Schedule',
              eyebrow:
                  '${plural(state.schedules.length, 'class')} this week',
              subtitle: totalMinutes == 0
                  ? 'Build your weekly rhythm, one class at a time.'
                  : '${Dates.minutesLabel(totalMinutes)} of class time across the week.',
              actions: [
                CircleIconButton(
                  icon: Icons.add_rounded,
                  filled: true,
                  onPressed: () =>
                      openScheduleForm(context, dayOfWeek: _selectedDay),
                  tooltip: 'Add class',
                ),
              ],
            ),
            ToggleSegment<bool>(
              values: const [false, true],
              selected: _weekView,
              labelBuilder: (value) => value ? 'Week' : 'Day',
              iconBuilder: (value) =>
                  value ? Icons.view_agenda_rounded : Icons.today_rounded,
              onChanged: (value) => setState(() => _weekView = value),
            ),
            const SizedBox(height: 16),
            if (!_weekView) ...[
              Row(
                children: [
                  for (var day = 1; day <= 7; day++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: day == 7 ? 0 : 5),
                        child: _DayChip(
                          weekday: Dates.weekdayShort(day),
                          date: weekStart.add(Duration(days: day - 1)).day,
                          selected: _selectedDay == day,
                          isToday: now.weekday == day,
                          hasClasses: state.schedulesForDay(day).isNotEmpty,
                          onTap: () => setState(() => _selectedDay = day),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CapsLabel(
                          Dates.isSameDay(
                                weekStart.add(Duration(days: _selectedDay - 1)),
                                now,
                              )
                              ? 'Today'
                              : 'Selected day',
                        ),
                        const SizedBox(height: 3),
                        Text(
                          Dates.weekdayLong(_selectedDay),
                          style: context.text.headlineSmall,
                        ),
                      ],
                    ),
                  ),
                  Tag(
                    label:
                        '${daySchedules.length} ${daySchedules.length == 1 ? 'class' : 'classes'}',
                    color: palette.accent,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (daySchedules.isEmpty)
                EmptyState(
                  icon: Icons.calendar_month_rounded,
                  title: 'Nothing on ${Dates.weekdayLong(_selectedDay)}',
                  message: 'A free day is a good day. Add a class if your timetable is missing something.',
                  actionLabel: 'Add class',
                  onAction: () =>
                      openScheduleForm(context, dayOfWeek: _selectedDay),
                )
              else
                for (final schedule in daySchedules)
                  _ScheduleEntry(
                    schedule: schedule,
                    subjectName:
                        state.subjectById(schedule.subjectId)?.name ?? 'Class',
                    colorIndex:
                        state.subjectById(schedule.subjectId)?.color ?? 0,
                    code: state.subjectById(schedule.subjectId)?.code ?? '',
                    onTap: () => openScheduleForm(context, schedule: schedule),
                    onMenu: () => _openMenu(
                      schedule,
                      state.subjectById(schedule.subjectId)?.name ?? 'Class',
                    ),
                  ),
            ] else ...[
              for (var day = 1; day <= 7; day++) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, top: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: now.weekday == day
                              ? palette.accent
                              : palette.faint,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        Dates.weekdayLong(day),
                        style: context.text.titleSmall?.copyWith(
                          fontSize: 12.5,
                          color: now.weekday == day
                              ? palette.accent
                              : palette.ink,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Divider(
                          color: palette.border.withValues(alpha: 0.7),
                          height: 1,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${state.schedulesForDay(day).length}',
                        style: context.text.labelSmall?.copyWith(
                          fontSize: 10,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                ),
                if (state.schedulesForDay(day).isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 13, bottom: 6),
                    child: Text(
                      'No classes',
                      style: context.text.bodySmall?.copyWith(
                        fontSize: 11.4,
                        color: palette.faint,
                      ),
                    ),
                  )
                else
                  for (final schedule in state.schedulesForDay(day))
                    ClassRow(
                      schedule: schedule,
                      subject: state.subjectById(schedule.subjectId),
                      showDay: true,
                      onTap: () =>
                          openScheduleForm(context, schedule: schedule),
                      onMenu: () => _openMenu(
                        schedule,
                        state.subjectById(schedule.subjectId)?.name ?? 'Class',
                      ),
                    ),
              ],
            ],
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.weekday,
    required this.date,
    required this.selected,
    required this.isToday,
    required this.hasClasses,
    required this.onTap,
  });

  final String weekday;
  final int date;
  final bool selected;
  final bool isToday;
  final bool hasClasses;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppMotion.normal,
        curve: AppMotion.curve,
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? palette.accent : palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? palette.accent
                : (isToday
                      ? palette.accent.withValues(alpha: 0.4)
                      : palette.border),
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: palette.accent.withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Text(
              weekday,
              style: context.text.labelSmall?.copyWith(
                fontSize: 8.8,
                letterSpacing: 0.2,
                color: selected ? Colors.white : palette.muted,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '$date',
              style: context.text.titleMedium?.copyWith(
                fontSize: 14,
                color: selected ? Colors.white : palette.ink,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                color: !hasClasses
                    ? Colors.transparent
                    : (selected ? Colors.white : palette.accent),
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleEntry extends StatelessWidget {
  const _ScheduleEntry({
    required this.schedule,
    required this.subjectName,
    required this.colorIndex,
    required this.code,
    required this.onTap,
    required this.onMenu,
  });

  final Schedule schedule;
  final String subjectName;
  final int colorIndex;
  final String code;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = subjectColor(colorIndex);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 62,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Dates.timeFromMinutes(schedule.startMinutes),
                    style: context.text.labelMedium?.copyWith(fontSize: 12),
                  ),
                  Text(
                    Dates.timeFromMinutes(schedule.endMinutes),
                    style: context.text.bodySmall?.copyWith(fontSize: 10.4),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: StudiqCard(
              onTap: onTap,
              padding: const EdgeInsets.fromLTRB(14, 13, 8, 13),
              radius: AppRadius.panel,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: BoxDecoration(
                      color: color.withValues(
                        alpha: palette.isDark ? 0.2 : 0.13,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(Icons.school_rounded, size: 17, color: color),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subjectName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleMedium?.copyWith(
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (code.isNotEmpty) code,
                            schedule.room.isNotEmpty
                                ? schedule.room
                                : 'No room set',
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall?.copyWith(
                            fontSize: 11.4,
                          ),
                        ),
                        if (schedule.notes.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            schedule.notes,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall?.copyWith(
                              fontSize: 11,
                              color: palette.muted,
                              fontStyle: FontStyle.italic,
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
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.more_vert_rounded,
                        size: 18,
                        color: palette.faint,
                      ),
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
