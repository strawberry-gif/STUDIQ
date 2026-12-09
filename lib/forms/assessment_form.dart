import 'package:flutter/material.dart';

import '../core/utils.dart';
import '../data/models/assessment.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/fields.dart';
import '../widgets/surfaces.dart';
import 'form_support.dart';

class AssessmentForm extends StatefulWidget {
  const AssessmentForm({super.key, this.assessment, this.subjectId});

  final Assessment? assessment;
  final int? subjectId;

  @override
  State<AssessmentForm> createState() => _AssessmentFormState();
}

class _AssessmentFormState extends State<AssessmentForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _score;
  late final TextEditingController _maxScore;
  int? _subjectId;
  late AssessmentCategory _category;
  late DateTime _date;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final assessment = widget.assessment;
    _title = TextEditingController(text: assessment?.title ?? '');
    _score = TextEditingController(
      text: assessment == null ? '' : _trim(assessment.score),
    );
    _maxScore = TextEditingController(
      text: assessment == null ? '100' : _trim(assessment.maxScore),
    );
    _subjectId = assessment?.subjectId ?? widget.subjectId;
    _category = assessment?.category ?? AssessmentCategory.quiz;
    _date = assessment?.date ?? DateTime.now();
  }

  String _trim(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final subjects = AppScope.read(context).subjects;
    _subjectId ??= subjects.isEmpty ? null : subjects.first.id;
  }

  @override
  void dispose() {
    _title.dispose();
    _score.dispose();
    _maxScore.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_subjectId == null) return;
    final score = double.tryParse(_score.text.trim()) ?? 0;
    final maxScore = double.tryParse(_maxScore.text.trim()) ?? 0;
    if (score > maxScore) {
      showSnack(
        context,
        'Your score cannot be higher than the total.',
        icon: Icons.error_outline_rounded,
      );
      return;
    }
    setState(() => _saving = true);
    final state = AppScope.read(context);
    try {
      await state.saveAssessment(
        Assessment(
          id: widget.assessment?.id,
          subjectId: _subjectId!,
          title: _title.text,
          category: _category,
          score: score,
          maxScore: maxScore,
          date: _date,
          createdAt: widget.assessment?.createdAt ?? DateTime.now(),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(
          context,
          'Could not save this score. Please try again.',
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final editing = widget.assessment != null;
    final subjects = subjectOptions(state);
    return SheetBody(
      footer: SheetActions(
        onCancel: () => Navigator.of(context).pop(),
        onSubmit: _save,
        submitLabel: editing ? 'Save changes' : 'Save score',
        loading: _saving,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              title: editing ? 'Edit score' : 'Record a score',
              subtitle: 'Add a grade to keep your average honest and useful.',
              icon: Icons.grade_rounded,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 18),
            if (subjects.isEmpty)
              PremiumBanner(
                icon: Icons.menu_book_rounded,
                title: 'Add a subject first',
                message: 'Grades are grouped by subject. Create one to begin.',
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
                    value == null ? 'Choose the subject for this score' : null,
              ),
            const SizedBox(height: 14),
            StudiqField(
              label: 'What was graded?',
              controller: _title,
              hint: 'e.g. Chapter 3 quiz',
              icon: Icons.title_rounded,
              autofocus: !editing,
              textCapitalization: TextCapitalization.sentences,
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Add a short title' : null,
            ),
            const SizedBox(height: 14),
            StudiqDropdown<AssessmentCategory>(
              label: 'Category',
              value: _category,
              icon: Icons.category_outlined,
              items: [
                for (final category in AssessmentCategory.values)
                  DropdownOption(value: category, label: category.label),
              ],
              onChanged: (value) =>
                  setState(() => _category = value ?? _category),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: StudiqField(
                    label: 'Score',
                    controller: _score,
                    hint: '0',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) {
                      final parsed = double.tryParse((value ?? '').trim());
                      if (parsed == null) return 'Enter a number';
                      if (parsed < 0) return 'Must be 0 or more';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StudiqField(
                    label: 'Out of',
                    controller: _maxScore,
                    hint: '100',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) {
                      final parsed = double.tryParse((value ?? '').trim());
                      if (parsed == null) return 'Enter a number';
                      if (parsed <= 0) return 'Must be above 0';
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            PickerField(
              label: 'Date recorded',
              value: Dates.compactDate(_date),
              onTap: () async {
                final picked = await pickDate(
                  context,
                  initial: _date,
                  helpText: 'Assessment date',
                );
                if (picked != null) setState(() => _date = picked);
              },
            ),
            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }
}
