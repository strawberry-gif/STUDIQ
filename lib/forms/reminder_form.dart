import 'package:flutter/material.dart';

import '../core/design.dart';
import '../core/utils.dart';
import '../data/models/reminder.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/fields.dart';
import '../widgets/surfaces.dart';

class ReminderForm extends StatefulWidget {
  const ReminderForm({super.key, this.reminder});

  final Reminder? reminder;

  @override
  State<ReminderForm> createState() => _ReminderFormState();
}

class _ReminderFormState extends State<ReminderForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _body;
  late DateTime _scheduledAt;
  late String _repeat;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final reminder = widget.reminder;
    _title = TextEditingController(text: reminder?.title ?? '');
    _body = TextEditingController(text: reminder?.body ?? '');
    _scheduledAt =
        reminder?.scheduledAt ?? DateTime.now().add(const Duration(hours: 1));
    _repeat = reminder?.repeat ?? 'none';
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final state = AppScope.read(context);
    try {
      await state.saveReminder(
        Reminder(
          id: widget.reminder?.id,
          title: _title.text,
          body: _body.text,
          scheduledAt: _scheduledAt,
          repeat: _repeat,
          enabled: widget.reminder?.enabled ?? true,
          createdAt: widget.reminder?.createdAt ?? DateTime.now(),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(
          context,
          'Could not save this reminder. Please try again.',
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final editing = widget.reminder != null;
    return SheetBody(
      footer: SheetActions(
        onCancel: () => Navigator.of(context).pop(),
        onSubmit: _save,
        submitLabel: editing ? 'Save changes' : 'Add reminder',
        loading: _saving,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              title: editing ? 'Edit reminder' : 'New reminder',
              subtitle: 'A gentle nudge, delivered by your device.',
              icon: Icons.notifications_active_rounded,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 18),
            StudiqField(
              label: 'Remind me to…',
              controller: _title,
              hint: 'e.g. Review flashcards',
              icon: Icons.edit_note_rounded,
              autofocus: !editing,
              textCapitalization: TextCapitalization.sentences,
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'What should we remind you about?'
                  : null,
            ),
            const SizedBox(height: 14),
            StudiqField(
              label: 'Extra details (optional)',
              controller: _body,
              hint: 'A short note to your future self',
              maxLines: 2,
              minLines: 1,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: PickerField(
                    label: 'Date',
                    value: Dates.compactDate(_scheduledAt),
                    onTap: () async {
                      final picked = await pickDate(
                        context,
                        initial: _scheduledAt,
                        helpText: 'Reminder date',
                      );
                      if (picked == null) return;
                      setState(() {
                        _scheduledAt = DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                          _scheduledAt.hour,
                          _scheduledAt.minute,
                        );
                      });
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PickerField(
                    label: 'Time',
                    value: TimeOfDay.fromDateTime(_scheduledAt).format(context),
                    onTap: () async {
                      final picked = await pickTime(
                        context,
                        initial: TimeOfDay.fromDateTime(_scheduledAt),
                        helpText: 'Reminder time',
                      );
                      if (picked == null) return;
                      setState(() {
                        _scheduledAt = DateTime(
                          _scheduledAt.year,
                          _scheduledAt.month,
                          _scheduledAt.day,
                          picked.hour,
                          picked.minute,
                        );
                      });
                    },
                    trailingIcon: Icons.access_time_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            StudiqDropdown<String>(
              label: 'Repeat',
              value: _repeat,
              icon: Icons.repeat_rounded,
              items: const [
                DropdownOption(value: 'none', label: 'Once'),
                DropdownOption(value: 'daily', label: 'Every day'),
                DropdownOption(value: 'weekly', label: 'Every week'),
              ],
              onChanged: (value) => setState(() => _repeat = value ?? 'none'),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.accentSoft.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 17,
                    color: palette.accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Reminders use local notifications. If permission is off, you can still see them in the Reminders screen.',
                      style: context.text.bodySmall?.copyWith(fontSize: 11.3),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }
}
