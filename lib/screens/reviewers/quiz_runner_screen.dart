import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../data/models/reviewer.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/charts.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/surfaces.dart';

class QuizRunnerScreen extends StatefulWidget {
  const QuizRunnerScreen({super.key, required this.reviewerId});

  final int reviewerId;

  @override
  State<QuizRunnerScreen> createState() => _QuizRunnerScreenState();
}

class _QuizRunnerScreenState extends State<QuizRunnerScreen> {
  List<QuizQuestion> _questions = const [];
  bool _loaded = false;
  int _index = 0;
  int? _selectedIndex;
  bool? _selectedBool;
  bool _revealed = false;
  bool _checked = false;
  bool _wasCorrect = false;
  bool _finished = false;
  bool _saving = false;
  final List<QuizAnswer> _answers = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _questions = AppScope.read(context).questionsFor(widget.reviewerId);
  }

  QuizQuestion get _current => _questions[_index];

  int get _correctCount => _answers.where((a) => a.isCorrect).length;

  Future<void> _confirmExit() async {
    if (!_checked && _answers.isEmpty && !_finished) {
      Navigator.of(context).pop();
      return;
    }
    final confirmed = await confirmDialog(
      context,
      title: 'Leave this quiz?',
      message: _finished
          ? 'Your result has already been saved.'
          : 'Your progress in this attempt will not be saved.',
      confirmLabel: 'Leave',
      cancelLabel: 'Keep going',
      icon: Icons.exit_to_app_rounded,
    );
    if (confirmed && mounted) Navigator.of(context).pop();
  }

  void _selectIndex(int index) {
    if (_checked) return;
    setState(() => _selectedIndex = index);
  }

  void _selectBool(bool value) {
    if (_checked) return;
    setState(() => _selectedBool = value);
  }

  void _check() {
    if (_checked) return;
    String response;
    if (_current.type == QuestionType.multipleChoice) {
      if (_selectedIndex == null) return;
      response = _selectedIndex.toString();
    } else {
      if (_selectedBool == null) return;
      response = _selectedBool! ? 'true' : 'false';
    }
    final correct = _current.isCorrect(response);
    _answers.add(
      QuizAnswer(
        question: _current.prompt,
        response: _current.type == QuestionType.multipleChoice
            ? _current.options[_selectedIndex!]
            : (_selectedBool! ? 'True' : 'False'),
        isCorrect: correct,
      ),
    );
    setState(() {
      _checked = true;
      _wasCorrect = correct;
    });
  }

  void _selfGrade(bool correct) {
    _answers.add(
      QuizAnswer(
        question: _current.prompt,
        response: correct ? 'Recalled' : 'Needs review',
        isCorrect: correct,
      ),
    );
    _advance();
  }

  void _advance() {
    if (_index >= _questions.length - 1) {
      _finish();
      return;
    }
    setState(() {
      _index++;
      _selectedIndex = null;
      _selectedBool = null;
      _revealed = false;
      _checked = false;
      _wasCorrect = false;
    });
  }

  void _finish() {
    setState(() => _finished = true);
    _persist();
  }

  Future<void> _persist() async {
    if (_saving) return;
    _saving = true;
    if (mounted) setState(() {});
    final state = AppScope.read(context);
    try {
      await state.saveQuizResult(
        QuizResult(
          reviewerId: widget.reviewerId,
          correct: _correctCount,
          total: _questions.length,
          takenAt: DateTime.now(),
          details: List<QuizAnswer>.from(_answers),
        ),
      );
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          'Your score could not be saved, but you can keep reviewing.',
          icon: Icons.error_outline_rounded,
        );
      }
    } finally {
      _saving = false;
      if (mounted) setState(() {});
    }
  }

  void _retry() {
    setState(() {
      _index = 0;
      _selectedIndex = null;
      _selectedBool = null;
      _revealed = false;
      _checked = false;
      _wasCorrect = false;
      _finished = false;
      _answers.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final reviewer = state.reviewerById(widget.reviewerId);
    if (_questions.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Atmosphere(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const EmptyState(
                      icon: Icons.help_outline_rounded,
                      title: 'Nothing to quiz yet',
                      message: 'Add at least one question to this reviewer, then come back to practise.',
                    ),
                    const SizedBox(height: 12),
                    SecondaryButton(
                      label: 'Back to reviewer',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (_finished) {
      return _ResultView(
        reviewerTitle: reviewer?.title ?? 'Reviewer',
        correct: _correctCount,
        total: _questions.length,
        answers: _answers,
        saving: _saving,
        onClose: () => Navigator.of(context).pop(),
        onRetry: _retry,
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Atmosphere(
        showDots: false,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleIconButton(
                      icon: Icons.close_rounded,
                      onPressed: _confirmExit,
                      tooltip: 'Leave quiz',
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            reviewer?.title ?? 'Quiz',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.titleMedium?.copyWith(
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Question ${_index + 1} of ${_questions.length}',
                            style: context.text.bodySmall?.copyWith(
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Tag(
                      label: _current.type.shortLabel,
                      color: _typeColor(context, _current.type),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ProgressBar(
                  value: (_index + (_checked ? 1 : 0)) / _questions.length,
                  height: 6,
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StudiqCard(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CapsLabel(
                                _current.type.label,
                                color: _typeColor(context, _current.type),
                              ),
                              const SizedBox(height: 9),
                              Text(
                                _current.prompt,
                                style: context.text.headlineSmall?.copyWith(
                                  fontSize: 21,
                                  height: 1.32,
                                ),
                              ),
                              if (_current.type != QuestionType.flashcard) ...[
                                const SizedBox(height: 18),
                                if (_current.type ==
                                    QuestionType.multipleChoice)
                                  for (
                                    var i = 0;
                                    i < _current.options.length;
                                    i++
                                  )
                                    _AnswerOption(
                                      label: String.fromCharCode(65 + i),
                                      text: _current.options[i],
                                      selected: _selectedIndex == i,
                                      correct:
                                          _checked &&
                                          int.tryParse(_current.answer) == i,
                                      wrong:
                                          _checked &&
                                          _selectedIndex == i &&
                                          int.tryParse(_current.answer) != i,
                                      onTap: () => _selectIndex(i),
                                    )
                                else
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _AnswerOption(
                                          label: 'T',
                                          text: 'True',
                                          selected: _selectedBool == true,
                                          correct:
                                              _checked &&
                                              _current.answer.toLowerCase() ==
                                                  'true',
                                          wrong:
                                              _checked &&
                                              _selectedBool == true &&
                                              _current.answer.toLowerCase() !=
                                                  'true',
                                          onTap: () => _selectBool(true),
                                          horizontal: true,
                                        ),
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: _AnswerOption(
                                          label: 'F',
                                          text: 'False',
                                          selected: _selectedBool == false,
                                          correct:
                                              _checked &&
                                              _current.answer.toLowerCase() ==
                                                  'false',
                                          wrong:
                                              _checked &&
                                              _selectedBool == false &&
                                              _current.answer.toLowerCase() !=
                                                  'false',
                                          onTap: () => _selectBool(false),
                                          horizontal: true,
                                        ),
                                      ),
                                    ],
                                  ),
                              ] else ...[
                                const SizedBox(height: 16),
                                if (!_revealed)
                                  SecondaryButton(
                                    label: 'Reveal the answer',
                                    icon: Icons.visibility_rounded,
                                    onPressed: () =>
                                        setState(() => _revealed = true),
                                    height: 48,
                                  )
                                else
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          context.palette.successSoft,
                                          context.palette.surface,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.inner,
                                      ),
                                      border: Border.all(
                                        color: context.palette.success
                                            .withValues(alpha: 0.25),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        CapsLabel(
                                          'Answer',
                                          color: context.palette.success,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          _current.answer,
                                          style: context.text.bodyLarge
                                              ?.copyWith(
                                                fontSize: 16,
                                                height: 1.5,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                        if (_checked) ...[
                          const SizedBox(height: 12),
                          _FeedbackCard(
                            correct: _wasCorrect,
                            correctAnswer: _current.correctLabel,
                            explanation: _current.explanation,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_current.type == QuestionType.flashcard)
                  if (!_revealed)
                    PrimaryButton(
                      label: 'Reveal answer',
                      icon: Icons.visibility_rounded,
                      onPressed: () => setState(() => _revealed = true),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: SecondaryButton(
                            label: 'Review again',
                            icon: Icons.refresh_rounded,
                            height: 52,
                            onPressed: () => _selfGrade(false),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: PrimaryButton(
                            label: 'Got it',
                            icon: Icons.check_rounded,
                            onPressed: () => _selfGrade(true),
                          ),
                        ),
                      ],
                    )
                else if (_checked)
                  PrimaryButton(
                    label: _index >= _questions.length - 1
                        ? 'Finish quiz'
                        : 'Next question',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: _advance,
                  )
                else
                  PrimaryButton(
                    label: 'Check answer',
                    icon: Icons.fact_check_rounded,
                    onPressed:
                        (_current.type == QuestionType.multipleChoice
                            ? _selectedIndex != null
                            : _selectedBool != null)
                        ? _check
                        : null,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _typeColor(BuildContext context, QuestionType type) {
    final palette = context.palette;
    return switch (type) {
      QuestionType.multipleChoice => palette.accent,
      QuestionType.trueFalse => palette.warning,
      QuestionType.flashcard => palette.success,
    };
  }
}

class _AnswerOption extends StatelessWidget {
  const _AnswerOption({
    required this.label,
    required this.text,
    required this.selected,
    required this.correct,
    required this.wrong,
    required this.onTap,
    this.horizontal = false,
  });

  final String label;
  final String text;
  final bool selected;
  final bool correct;
  final bool wrong;
  final VoidCallback onTap;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tone = correct
        ? palette.success
        : wrong
        ? palette.danger
        : selected
        ? palette.accent
        : null;
    final background = correct
        ? palette.successSoft
        : wrong
        ? palette.dangerSoft
        : selected
        ? palette.accentSoft
        : palette.surfaceMuted.withValues(alpha: 0.45);
    return Padding(
      padding: EdgeInsets.only(bottom: horizontal ? 0 : 9),
      child: Pressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.inner),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(AppRadius.inner),
            border: Border.all(
              color: tone ?? palette.border,
              width: tone == null ? 1 : 1.6,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: (tone ?? palette.muted).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  correct
                      ? Icons.check_rounded
                      : wrong
                      ? Icons.close_rounded
                      : null,
                  size: 16,
                  color: tone ?? palette.muted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: context.text.bodyMedium?.copyWith(
                    fontSize: 13.4,
                    color: palette.ink,
                    fontWeight: selected || correct || wrong
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({
    required this.correct,
    required this.correctAnswer,
    required this.explanation,
  });

  final bool correct;
  final String correctAnswer;
  final String explanation;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tone = correct ? palette.success : palette.danger;
    return StudiqCard(
      padding: const EdgeInsets.all(15),
      borderColor: tone.withValues(alpha: 0.28),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              correct ? Icons.check_rounded : Icons.close_rounded,
              color: tone,
              size: 19,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  correct ? 'Correct' : 'Not quite',
                  style: context.text.titleMedium?.copyWith(
                    fontSize: 13.4,
                    color: tone,
                  ),
                ),
                if (!correct) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Correct answer: $correctAnswer',
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 11.6,
                      color: palette.ink,
                    ),
                  ),
                ],
                if (explanation.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    explanation,
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 11.6,
                      height: 1.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultView extends StatelessWidget {
  const _ResultView({
    required this.reviewerTitle,
    required this.correct,
    required this.total,
    required this.answers,
    required this.saving,
    required this.onClose,
    required this.onRetry,
  });

  final String reviewerTitle;
  final int correct;
  final int total;
  final List<QuizAnswer> answers;
  final bool saving;
  final VoidCallback onClose;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final percentage = total == 0 ? 0.0 : (correct / total) * 100;
    final tone = percentage >= 85
        ? palette.success
        : percentage >= 60
        ? palette.accent
        : palette.warning;
    final message = percentage >= 85
        ? 'Beautifully recalled.'
        : percentage >= 60
        ? 'A solid attempt.'
        : 'Every review makes it clearer.';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Atmosphere(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleIconButton(
                      icon: Icons.close_rounded,
                      onPressed: onClose,
                      tooltip: 'Close results',
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Quiz complete',
                            style: context.text.titleMedium?.copyWith(
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            reviewerTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall?.copyWith(
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (saving)
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.accent,
                        ),
                      )
                    else
                      Tag(
                        label: 'Saved',
                        color: palette.success,
                        icon: Icons.check_rounded,
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                StudiqCard(
                  padding: EdgeInsets.zero,
                  clip: true,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          tone.withValues(alpha: palette.isDark ? 0.24 : 0.13),
                          palette.surface,
                        ],
                      ),
                    ),
                    child: Column(
                      children: [
                        RingProgress(
                          value: percentage / 100,
                          size: 136,
                          stroke: 12,
                          color: tone,
                          gradientEnd: tone,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${percentage.round()}%',
                                style: context.text.headlineLarge?.copyWith(
                                  fontSize: 31,
                                ),
                              ),
                              Text(
                                'score',
                                style: context.text.bodySmall?.copyWith(
                                  fontSize: 9.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 13),
                        Text(
                          message,
                          textAlign: TextAlign.center,
                          style: context.text.headlineSmall?.copyWith(
                            fontSize: 20,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$correct of $total correct',
                          style: context.text.bodySmall?.copyWith(fontSize: 12),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _ResultStat(
                                value: '$correct',
                                label: 'Correct',
                                color: palette.success,
                              ),
                            ),
                            Expanded(
                              child: _ResultStat(
                                value: '${total - correct}',
                                label: 'To review',
                                color: palette.warning,
                              ),
                            ),
                            Expanded(
                              child: _ResultStat(
                                value: '$total',
                                label: 'Questions',
                                color: palette.accent,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Try again',
                        icon: Icons.refresh_rounded,
                        onPressed: onRetry,
                        height: 50,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: PrimaryButton(
                        label: 'Done',
                        icon: Icons.check_rounded,
                        height: 50,
                        onPressed: onClose,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (answers.isNotEmpty) ...[
                  Text(
                    'Your answers',
                    style: context.text.titleLarge?.copyWith(fontSize: 18),
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < answers.length; i++)
                    StudiqCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(13),
                      radius: AppRadius.panel,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color:
                                  (answers[i].isCorrect
                                          ? palette.success
                                          : palette.danger)
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              answers[i].isCorrect
                                  ? Icons.check_rounded
                                  : Icons.close_rounded,
                              size: 16,
                              color: answers[i].isCorrect
                                  ? palette.success
                                  : palette.danger,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  answers[i].question,
                                  style: context.text.titleSmall?.copyWith(
                                    fontSize: 12.6,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Your answer: ${answers[i].response}',
                                  style: context.text.bodySmall?.copyWith(
                                    fontSize: 10.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultStat extends StatelessWidget {
  const _ResultStat({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: context.text.headlineSmall?.copyWith(
            fontSize: 19,
            color: color,
          ),
        ),
        const SizedBox(height: 1),
        Text(label, style: context.text.bodySmall?.copyWith(fontSize: 10)),
      ],
    );
  }
}
