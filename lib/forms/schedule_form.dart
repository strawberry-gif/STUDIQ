import 'package:flutter/material.dart';

import '../core/design.dart';
import '../core/utils.dart';
import '../data/models/schedule.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/dialogs.dart';
import '../widgets/fields.dart';
import '../widgets/surfaces.dart';
import 'form_support.dart';

class ScheduleForm extends StatefulWidget {
  const ScheduleForm({super.key, this.schedule, this.dayOfWeek});

  final Schedule? schedule;
  final int? dayOfWeek;

  @override
  State<ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends State<ScheduleForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _room;
  late final TextEditingController _notes;
  int? _subjectId;
  late int _day;
  late TimeOfDay _start;
  late TimeOfDay _end;
  int _reminder = 15;
  bool _reminderReady = false;
  bool _saving = false;
  String? _conflict;

  @override
  void initState() {
    super.initState();
    final schedule = widget.schedule;
    _subjectId = schedule?.subjectId;
    _day = schedule?.dayOfWeek ?? widget.dayOfWeek ?? DateTime.now().weekday;
    _start = _fromMinutes(schedule?.startMinutes ?? 8 * 60);
    _end = _fromMinutes(schedule?.endMinutes ?? 9 * 60 + 30);
    _room = TextEditingController(text: schedule?.room ?? '');
    _notes = TextEditingController(text: schedule?.notes ?? '');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.read(context);
    _subjectId ??= state.subjects.isEmpty ? null : state.subjects.first.id;
    if (!_reminderReady) {
      _reminder =
          widget.schedule?.reminderMinutes ?? state.notificationLeadMinutes;
      _reminderReady = true;
    }
  }

  TimeOfDay _fromMinutes(int minutes) =>
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

  int _toMinutes(TimeOfDay time) => time.hour * 60 + time.minute;

  @override
  void dispose() {
    _room.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final picked = await pickTime(
      context,
      initial: _start,
      helpText: 'Class starts',
    );
    if (picked == null) return;
    setState(() {
      _start = picked;
      final end = _toMinutes(_end);
      if (end <= _toMinutes(picked)) {
        _end = _fromMinutes((_toMinutes(picked) + 90).clamp(0, 23 * 60 + 59));
      }
      _conflict = null;
    });
  }

  Future<void> _pickEnd() async {
    final picked = await pickTime(
      context,
      initial: _end,
      helpText: 'Class ends',
    );
    if (picked != null) {
      setState(() {
        _end = picked;
        _conflict = null;
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_subjectId == null) return;
    final start = _toMinutes(_start);
    final end = _toMinutes(_end);
    if (end <= start) {
      setState(() => _conflict = 'The end time must be after the start time.');
      return;
    }
    final state = AppScope.read(context);
    final candidate = Schedule(
      id: widget.schedule?.id,
      subjectId: _subjectId!,
      dayOfWeek: _day,
      startMinutes: start,
      endMinutes: end,
      room: _room.text,
      notes: _notes.text,
      reminderMinutes: _reminder,
      createdAt: widget.schedule?.createdAt ?? DateTime.now(),
    );
    final clash = state.conflictingSchedule(candidate);
    if (clash != null) {
      final subject = state.subjectById(clash.subjectId);
      setState(() {
        _conflict =
            'This overlaps with ${subject?.name ?? 'another class'} at ${Dates.timeFromMinutes(clash.startMinutes)}.';
      });
      return;
    }
    setState(() {
      _saving = true;
      _conflict = null;
    });
    try {
      await state.saveSchedule(candidate);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(
          context,
          'Could not save this class. Please try again.',
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final state = AppScope.of(context);
    final editing = widget.schedule != null;
    final subjects = subjectOptions(state);
    return SheetBody(
      footer: SheetActions(
        onCancel: () => Navigator.of(context).pop(),
        onSubmit: _save,
        submitLabel: editing ? 'Save changes' : 'Add class',
        loading: _saving,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              title: editing ? 'Edit class' : 'Add a class',
              subtitle: 'Classes power your daily schedule and reminders.',
              icon: Icons.calendar_month_rounded,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 18),
            if (subjects.isEmpty)
              PremiumBanner(
                icon: Icons.menu_book_rounded,
                title: 'Add a subject first',
                message: 'A class belongs to a subject. Create one now and it will appear here.',
                actionLabel: 'Create subject',
                onAction: () async {
                  await showSubjectSheet(context);
                  if (mounted) setState(() {});
                },
              )
            else
              StudiqDropdown<int>(
                label: 'Subject',
                value: _subjectId,
                items: subjects,
                icon: Icons.menu_book_rounded,
                onChanged: (value) => setState(() => _subjectId = value),
                validator: (value) =>
                    value == null ? 'Choose the subject for this class' : null,
              ),
            const SizedBox(height: 16),
            const CapsLabel('Day of the week'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final day in weekOrder)
                  FilterPill(
                    label: Dates.weekdayShort(day),
                    selected: _day == day,
                    onTap: () => setState(() {
                      _day = day;
                      _conflict = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: PickerField(
                    label: 'Starts',
                    value: _start.format(context),
                    onTap: _pickStart,
                    icon: Icons.schedule_rounded,
                    trailingIcon: Icons.access_time_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PickerField(
                    label: 'Ends',
                    value: _end.format(context),
                    onTap: _pickEnd,
                    icon: Icons.schedule_rounded,
                    trailingIcon: Icons.access_time_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: StudiqField(
                    label: 'Room (optional)',
                    controller: _room,
                    hint: 'Room 204',
                    textCapitalization: TextCapitalization.words,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StudiqDropdown<int>(
                    label: 'Remind me',
                    value: _reminder,
                    items: const [
                      DropdownOption(value: 0, label: 'No reminder'),
                      DropdownOption(value: 5, label: '5 minutes before'),
                      DropdownOption(value: 10, label: '10 minutes before'),
                      DropdownOption(value: 15, label: '15 minutes before'),
                      DropdownOption(value: 30, label: '30 minutes before'),
                      DropdownOption(value: 60, label: '1 hour before'),
                    ],
                    onChanged: (value) =>
                        setState(() => _reminder = value ?? 15),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            StudiqField(
              label: 'Notes (optional)',
              controller: _notes,
              hint: 'Bring lab coat, quiz today…',
              maxLines: 2,
              minLines: 2,
            ),
            if (_conflict != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: palette.warningSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 17,
                      color: palette.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _conflict!,
                        style: context.text.bodySmall?.copyWith(
                          color: palette.ink,
                          fontSize: 11.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }
}
