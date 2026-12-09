import 'package:flutter/material.dart';

import '../core/utils.dart';
import '../data/models/exam.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/dialogs.dart';
import '../widgets/fields.dart';
import '../widgets/surfaces.dart';
import 'form_support.dart';

class ExamForm extends StatefulWidget {
  const ExamForm({super.key, this.exam, this.subjectId});

  final Exam? exam;
  final int? subjectId;

  @override
  State<ExamForm> createState() => _ExamFormState();
}

class _ExamFormState extends State<ExamForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _coverage;
  late final TextEditingController _notes;
  int? _subjectId;
  late DateTime _examAt;
  late int _duration;
  late int _prep;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final exam = widget.exam;
    _title = TextEditingController(text: exam?.title ?? '');
    _coverage = TextEditingController(text: exam?.coverage ?? '');
    _notes = TextEditingController(text: exam?.notes ?? '');
    _subjectId = exam?.subjectId ?? widget.subjectId;
    final now = DateTime.now();
    _examAt =
        exam?.examAt ??
        DateTime(now.year, now.month, now.day, 9).add(const Duration(days: 7));
    _duration = exam?.durationMinutes ?? 60;
    _prep = exam?.prepStatus ?? 0;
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
    _coverage.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await pickDate(
      context,
      initial: _examAt,
      helpText: 'Exam date',
    );
    if (picked == null) return;
    setState(() {
      _examAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _examAt.hour,
        _examAt.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await pickTime(
      context,
      initial: TimeOfDay.fromDateTime(_examAt),
      helpText: 'Exam start time',
    );
    if (picked == null) return;
    setState(() {
      _examAt = DateTime(
        _examAt.year,
        _examAt.month,
        _examAt.day,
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
      await state.saveExam(
        Exam(
          id: widget.exam?.id,
          subjectId: _subjectId!,
          title: _title.text,
          examAt: _examAt,
          durationMinutes: _duration,
          coverage: _coverage.text,
          notes: _notes.text,
          prepStatus: _prep,
          createdAt: widget.exam?.createdAt ?? DateTime.now(),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(
          context,
          'Could not save this exam. Please try again.',
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final editing = widget.exam != null;
    final subjects = subjectOptions(state);
    return SheetBody(
      footer: SheetActions(
        onCancel: () => Navigator.of(context).pop(),
        onSubmit: _save,
        submitLabel: editing ? 'Save changes' : 'Add exam',
        loading: _saving,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              title: editing ? 'Edit exam' : 'Add an exam',
              subtitle: 'Track the date, coverage and your preparation.',
              icon: Icons.flag_rounded,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 18),
            if (subjects.isEmpty)
              PremiumBanner(
                icon: Icons.menu_book_rounded,
                title: 'Add a subject first',
                message: 'Exams belong to a subject. Create one to continue.',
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
                    value == null ? 'Choose the subject for this exam' : null,
              ),
            const SizedBox(height: 14),
            StudiqField(
              label: 'Exam title',
              controller: _title,
              hint: 'e.g. Midterm examination',
              icon: Icons.title_rounded,
              autofocus: !editing,
              textCapitalization: TextCapitalization.sentences,
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'Give this exam a title'
                  : null,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: PickerField(
                    label: 'Date',
                    value: Dates.compactDate(_examAt),
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PickerField(
                    label: 'Starts',
                    value: TimeOfDay.fromDateTime(_examAt).format(context),
                    onTap: _pickTime,
                    trailingIcon: Icons.access_time_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(child: CapsLabel('Duration')),
                QuantityStepper(
                  value: _duration,
                  min: 15,
                  max: 300,
                  step: 15,
                  suffix: 'min',
                  onChanged: (value) => setState(() => _duration = value),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const CapsLabel('Preparation'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (var i = 0; i < prepStatusLabels.length; i++)
                  FilterPill(
                    label: prepStatusLabels[i],
                    selected: _prep == i,
                    onTap: () => setState(() => _prep = i),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            StudiqField(
              label: 'Coverage (optional)',
              controller: _coverage,
              hint: 'Chapters 1–5, formulas, essay topics…',
              maxLines: 2,
              minLines: 1,
            ),
            const SizedBox(height: 14),
            StudiqField(
              label: 'Notes (optional)',
              controller: _notes,
              hint: 'Room, permitted materials, reminders…',
              maxLines: 2,
              minLines: 1,
            ),
            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }
}
