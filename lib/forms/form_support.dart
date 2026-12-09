import 'package:flutter/material.dart';

import '../data/models/subject.dart';
import '../state/app_state.dart';
import '../widgets/dialogs.dart';
import '../widgets/fields.dart';
import 'subject_form.dart';

List<DropdownOption<int>> subjectOptions(AppState state) {
  return [
    for (final Subject subject in state.subjects)
      DropdownOption(value: subject.id!, label: subject.name),
  ];
}

Future<bool?> showSubjectSheet(BuildContext context, {Subject? subject}) {
  return showStudiqSheet<bool>(
    context: context,
    builder: (_) => SubjectForm(subject: subject),
  );
}
