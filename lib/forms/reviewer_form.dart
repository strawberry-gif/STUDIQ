import 'package:flutter/material.dart';

import '../data/models/reviewer.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/fields.dart';
import '../widgets/surfaces.dart';
import 'form_support.dart';

class ReviewerForm extends StatefulWidget {
  const ReviewerForm({super.key, this.reviewer, this.subjectId});

  final Reviewer? reviewer;
  final int? subjectId;

  @override
  State<ReviewerForm> createState() => _ReviewerFormState();
}

class _ReviewerFormState extends State<ReviewerForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;
  int? _subjectId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final reviewer = widget.reviewer;
    _title = TextEditingController(text: reviewer?.title ?? '');
    _description = TextEditingController(text: reviewer?.description ?? '');
    _subjectId = reviewer?.subjectId ?? widget.subjectId;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final state = AppScope.read(context);
    try {
      await state.saveReviewer(
        Reviewer(
          id: widget.reviewer?.id,
          subjectId: _subjectId,
          title: _title.text,
          description: _description.text,
          createdAt: widget.reviewer?.createdAt ?? DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(
          context,
          'Could not save this reviewer. Please try again.',
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final editing = widget.reviewer != null;
    return SheetBody(
      footer: SheetActions(
        onCancel: () => Navigator.of(context).pop(),
        onSubmit: _save,
        submitLabel: editing ? 'Save changes' : 'Create reviewer',
        loading: _saving,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              title: editing ? 'Edit reviewer' : 'New reviewer',
              subtitle:
                  'Build a deck of questions, then quiz yourself offline.',
              icon: Icons.style_rounded,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 18),
            StudiqField(
              label: 'Deck title',
              controller: _title,
              hint: 'e.g. Biology — Cell structure',
              icon: Icons.title_rounded,
              autofocus: !editing,
              textCapitalization: TextCapitalization.sentences,
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'Give this reviewer a title'
                  : null,
            ),
            const SizedBox(height: 14),
            StudiqDropdown<int>(
              label: 'Subject (optional)',
              value: _subjectId,
              items: subjectOptions(state),
              includeNull: true,
              nullLabel: 'General reviewer',
              icon: Icons.menu_book_rounded,
              onChanged: (value) => setState(() => _subjectId = value),
            ),
            const SizedBox(height: 14),
            StudiqField(
              label: 'Description (optional)',
              controller: _description,
              hint: 'What will you practise with this deck?',
              maxLines: 3,
              minLines: 2,
            ),
            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }
}
