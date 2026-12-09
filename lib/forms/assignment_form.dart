import 'package:flutter/material.dart';

import '../core/utils.dart';
import '../data/models/assignment.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/dialogs.dart';
import '../widgets/fields.dart';
import '../widgets/surfaces.dart';
import 'form_support.dart';

class AssignmentForm extends StatefulWidget {
  const AssignmentForm({super.key, this.assignment, this.subjectId});

  final Assignment? assignment;
  final int? subjectId;

  @override
  State<AssignmentForm> createState() => _AssignmentFormState();
}

class _AssignmentFormState extends State<AssignmentForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;
  int? _subjectId;
  late DateTime _dueAt;
  late int _priority;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final assignment = widget.assignment;
    _title = TextEditingController(text: assignment?.title ?? '');
    _description = TextEditingController(text: assignment?.description ?? '');
    _subjectId = assignment?.subjectId ?? widget.subjectId;
    final now = DateTime.now();
    _dueAt =
        assignment?.dueAt ??
        DateTime(now.year, now.month, now.day, 17).add(const Duration(days: 1));
    _priority = assignment?.priority ?? 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final subjects = AppScope.read(context).subjects;
    _subjectId ??= subjects.isEmpty ? null : subjects.first.id;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await pickDate(
      context,
      initial: _dueAt,
      helpText: 'Due date',
    );
    if (picked == null) return;
    setState(() {
      _dueAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _dueAt.hour,
        _dueAt.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await pickTime(
      context,
      initial: TimeOfDay.fromDateTime(_dueAt),
      helpText: 'Due time',
    );
    if (picked == null) return;
    setState(() {
      _dueAt = DateTime(
        _dueAt.year,
        _dueAt.month,
        _dueAt.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_subjectId == null) return;
    setState(() => _saving = true);
    final state = AppScope.read(context);
    try {
      await state.saveAssignment(
        Assignment(
          id: widget.assignment?.id,
          subjectId: _subjectId!,
          title: _title.text,
          description: _description.text,
          dueAt: _dueAt,
          priority: _priority,
          status: widget.assignment?.status ?? Assignment.statusUpcoming,
          completedAt: widget.assignment?.completedAt,
          createdAt: widget.assignment?.createdAt ?? DateTime.now(),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(
          context,
          'Could not save this task. Please try again.',
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final editing = widget.assignment != null;
    final subjects = subjectOptions(state);
    return SheetBody(
      footer: SheetActions(
        onCancel: () => Navigator.of(context).pop(),
        onSubmit: _save,
        submitLabel: editing ? 'Save changes' : 'Add task',
        loading: _saving,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              title: editing ? 'Edit task' : 'New task',
              subtitle: 'Deadlines, homework and everything in between.',
              icon: Icons.task_alt_rounded,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 18),
            if (subjects.isEmpty)
              PremiumBanner(
                icon: Icons.menu_book_rounded,
                title: 'Add a subject first',
                message: 'Tasks live inside a subject. Create one to begin.',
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
                    value == null ? 'Choose a subject for this task' : null,
              ),
            const SizedBox(height: 14),
            StudiqField(
              label: 'Task',
              controller: _title,
              hint: 'e.g. Problem set 4',
              icon: Icons.edit_note_rounded,
              autofocus: !editing,
              textCapitalization: TextCapitalization.sentences,
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'Give this task a short title'
                  : null,
            ),
            const SizedBox(height: 14),
            StudiqField(
              label: 'Details (optional)',
              controller: _description,
              hint: 'What exactly needs to be done?',
              maxLines: 3,
              minLines: 2,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: PickerField(
                    label: 'Due date',
                    value: Dates.compactDate(_dueAt),
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PickerField(
                    label: 'Due time',
                    value: TimeOfDay.fromDateTime(_dueAt).format(context),
                    onTap: _pickTime,
                    trailingIcon: Icons.access_time_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const CapsLabel('Priority'),
            const SizedBox(height: 8),
            ToggleSegment<int>(
              values: const [0, 1, 2],
              selected: _priority,
              labelBuilder: priorityLabel,
              onChanged: (value) => setState(() => _priority = value),
            ),
            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }
}
