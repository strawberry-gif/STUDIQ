import 'package:flutter/material.dart';

import '../core/design.dart';
import '../data/models/reviewer.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/dialogs.dart';
import '../widgets/fields.dart';
import '../widgets/surfaces.dart';

class QuestionForm extends StatefulWidget {
  const QuestionForm({super.key, required this.reviewerId, this.question});

  final int reviewerId;
  final QuizQuestion? question;

  @override
  State<QuestionForm> createState() => _QuestionFormState();
}

class _QuestionFormState extends State<QuestionForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _prompt;
  late final TextEditingController _answer;
  late final TextEditingController _explanation;
  late final List<TextEditingController> _options;
  late QuestionType _type;
  int? _correctIndex;
  bool _boolAnswer = true;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final question = widget.question;
    _type = question?.type ?? QuestionType.multipleChoice;
    _prompt = TextEditingController(text: question?.prompt ?? '');
    _answer = TextEditingController(
      text: question?.type == QuestionType.flashcard ? question!.answer : '',
    );
    _explanation = TextEditingController(text: question?.explanation ?? '');
    _options = List.generate(4, (index) {
      final existing = question?.options ?? const <String>[];
      return TextEditingController(
        text: index < existing.length ? existing[index] : '',
      );
    });
    if (question != null && question.type == QuestionType.multipleChoice) {
      final index = int.tryParse(question.answer);
      if (index != null && index >= 0 && index < 4) _correctIndex = index;
    }
    if (question != null && question.type == QuestionType.trueFalse) {
      _boolAnswer = question.answer.toLowerCase() == 'true';
    }
  }

  @override
  void dispose() {
    _prompt.dispose();
    _answer.dispose();
    _explanation.dispose();
    for (final controller in _options) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    String answer;
    List<String> options = const [];
    if (_type == QuestionType.multipleChoice) {
      final filled = <({int index, String text})>[];
      for (var i = 0; i < _options.length; i++) {
        final text = _options[i].text.trim();
        if (text.isNotEmpty) filled.add((index: i, text: text));
      }
      if (filled.length < 2) {
        setState(() => _error = 'Add at least two answer choices.');
        return;
      }
      final correct = _correctIndex;
      if (correct == null || !filled.any((entry) => entry.index == correct)) {
        setState(() => _error = 'Choose which answer choice is correct.');
        return;
      }
      options = filled.map((entry) => entry.text).toList();
      answer = filled.indexWhere((entry) => entry.index == correct).toString();
    } else if (_type == QuestionType.trueFalse) {
      answer = _boolAnswer ? 'true' : 'false';
    } else {
      if (_answer.text.trim().isEmpty) {
        setState(() => _error = 'Add the answer for this flashcard.');
        return;
      }
      answer = _answer.text.trim();
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final state = AppScope.read(context);
    try {
      await state.saveQuestion(
        QuizQuestion(
          id: widget.question?.id,
          reviewerId: widget.reviewerId,
          type: _type,
          prompt: _prompt.text,
          options: options,
          answer: answer,
          explanation: _explanation.text,
          position:
              widget.question?.position ??
              state.questionsFor(widget.reviewerId).length,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(
          context,
          'Could not save this question. Please try again.',
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final editing = widget.question != null;
    return SheetBody(
      footer: SheetActions(
        onCancel: () => Navigator.of(context).pop(),
        onSubmit: _save,
        submitLabel: editing ? 'Save changes' : 'Add question',
        loading: _saving,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              title: editing ? 'Edit question' : 'New question',
              subtitle: 'Mix multiple choice, true or false and flashcards.',
              icon: Icons.help_outline_rounded,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 18),
            ToggleSegment<QuestionType>(
              values: QuestionType.values,
              selected: _type,
              labelBuilder: (value) => value.shortLabel,
              onChanged: (value) => setState(() {
                _type = value;
                _error = null;
              }),
            ),
            const SizedBox(height: 16),
            StudiqField(
              label: _type == QuestionType.flashcard
                  ? 'Front of card'
                  : 'Question',
              controller: _prompt,
              hint: _type == QuestionType.flashcard
                  ? 'e.g. What is the powerhouse of the cell?'
                  : 'Write the question exactly as you want to see it',
              autofocus: !editing,
              maxLines: 3,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'A question needs a prompt'
                  : null,
            ),
            const SizedBox(height: 14),
            if (_type == QuestionType.multipleChoice) ...[
              const CapsLabel('Answer choices'),
              const SizedBox(height: 8),
              for (var i = 0; i < _options.length; i++) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 10, right: 8),
                      child: Text(
                        String.fromCharCode(65 + i),
                        style: context.text.labelMedium?.copyWith(
                          color: _correctIndex == i
                              ? palette.accent
                              : palette.faint,
                        ),
                      ),
                    ),
                    Expanded(
                      child: StudiqField(
                        label: 'Option ${i + 1}',
                        controller: _options[i],
                        hint: i < 2 ? 'Required' : 'Optional',
                        onChanged: (_) {
                          if (_error != null) setState(() => _error = null);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              StudiqDropdown<int>(
                label: 'Correct answer',
                value: _correctIndex,
                icon: Icons.check_circle_outline_rounded,
                items: [
                  for (var i = 0; i < 4; i++)
                    DropdownOption(
                      value: i,
                      label:
                          'Option ${i + 1}${_options[i].text.trim().isEmpty ? ' (empty)' : ''}',
                    ),
                ],
                onChanged: (value) => setState(() {
                  _correctIndex = value;
                  _error = null;
                }),
              ),
            ] else if (_type == QuestionType.trueFalse) ...[
              const CapsLabel('Correct answer'),
              const SizedBox(height: 8),
              ToggleSegment<bool>(
                values: const [true, false],
                selected: _boolAnswer,
                labelBuilder: (value) => value ? 'True' : 'False',
                onChanged: (value) => setState(() => _boolAnswer = value),
              ),
            ] else ...[
              StudiqField(
                label: 'Back of card',
                controller: _answer,
                hint: 'The answer or explanation',
                maxLines: 3,
                minLines: 1,
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'Add the answer for this card'
                    : null,
              ),
            ],
            const SizedBox(height: 14),
            StudiqField(
              label: 'Explanation (optional)',
              controller: _explanation,
              hint: 'Why is the answer correct?',
              maxLines: 2,
              minLines: 1,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: palette.dangerSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 17,
                      color: palette.danger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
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
