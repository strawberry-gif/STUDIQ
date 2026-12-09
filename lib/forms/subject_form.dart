import 'package:flutter/material.dart';

import '../data/models/subject.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/fields.dart';
import '../widgets/surfaces.dart';

class SubjectForm extends StatefulWidget {
  const SubjectForm({super.key, this.subject});

  final Subject? subject;

  @override
  State<SubjectForm> createState() => _SubjectFormState();
}

class _SubjectFormState extends State<SubjectForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _code;
  late final TextEditingController _instructor;
  late final TextEditingController _room;
  late final TextEditingController _description;
  late int _color;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final subject = widget.subject;
    _name = TextEditingController(text: subject?.name ?? '');
    _code = TextEditingController(text: subject?.code ?? '');
    _instructor = TextEditingController(text: subject?.instructor ?? '');
    _room = TextEditingController(text: subject?.room ?? '');
    _description = TextEditingController(text: subject?.description ?? '');
    _color = subject?.color ?? 0;
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _instructor.dispose();
    _room.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final state = AppScope.read(context);
    try {
      await state.saveSubject(
        Subject(
          id: widget.subject?.id,
          name: _name.text,
          code: _code.text,
          instructor: _instructor.text,
          room: _room.text,
          description: _description.text,
          color: _color,
          createdAt: widget.subject?.createdAt ?? DateTime.now(),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(
          context,
          'Could not save this subject. Please try again.',
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.subject != null;
    return SheetBody(
      footer: SheetActions(
        onCancel: () => Navigator.of(context).pop(),
        onSubmit: _save,
        submitLabel: editing ? 'Save changes' : 'Add subject',
        loading: _saving,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              title: editing ? 'Edit subject' : 'New subject',
              subtitle: editing
                  ? 'Keep the details of this course up to date.'
                  : 'A subject is the home for its schedule, tasks, exams and grades.',
              icon: Icons.menu_book_rounded,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 20),
            StudiqField(
              label: 'Subject name',
              controller: _name,
              hint: 'e.g. General Mathematics',
              icon: Icons.title_rounded,
              autofocus: !editing,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'A subject needs a name'
                  : null,
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: StudiqField(
                    label: 'Course code',
                    controller: _code,
                    hint: 'MATH 101',
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.characters,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StudiqField(
                    label: 'Room',
                    controller: _room,
                    hint: 'Room 204',
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            StudiqField(
              label: 'Instructor',
              controller: _instructor,
              hint: 'e.g. Ms. Rivera',
              icon: Icons.person_outline_rounded,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 14),
            StudiqField(
              label: 'Notes about this subject',
              controller: _description,
              hint: 'What is this course about?',
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 18),
            const CapsLabel('Color label'),
            const SizedBox(height: 10),
            ColorSelector(
              selected: _color,
              onChanged: (value) => setState(() => _color = value),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
