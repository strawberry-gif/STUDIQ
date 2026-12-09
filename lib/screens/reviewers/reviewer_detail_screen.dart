import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../data/models/reviewer.dart';
import '../../navigation.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/surfaces.dart';

class ReviewerDetailScreen extends StatelessWidget {
  const ReviewerDetailScreen({super.key, required this.reviewerId});

  final int reviewerId;

  Future<void> _deckMenu(BuildContext context, Reviewer reviewer) async {
    final state = AppScope.read(context);
    await showActionMenu(
      context,
      title: reviewer.title,
      items: [
        ActionMenuItem(
          label: 'Edit reviewer',
          icon: Icons.edit_rounded,
          onTap: () => openReviewerForm(context, reviewer: reviewer),
        ),
        ActionMenuItem(
          label: 'Add question',
          icon: Icons.add_rounded,
          color: context.palette.success,
          onTap: () => openQuestionForm(context, reviewerId: reviewerId),
        ),
        ActionMenuItem(
          label: 'Delete reviewer',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () async {
            final confirmed = await confirmDialog(
              context,
              title: 'Delete this reviewer?',
              message:
                  '“${reviewer.title}”, its questions and quiz history will be removed permanently.',
              icon: Icons.delete_outline_rounded,
            );
            if (confirmed) {
              await state.deleteReviewer(reviewerId);
              if (context.mounted) Navigator.of(context).pop();
            }
          },
        ),
      ],
    );
  }

  Future<void> _questionMenu(
    BuildContext context,
    QuizQuestion question,
  ) async {
    final state = AppScope.read(context);
    await showActionMenu(
      context,
      title: question.prompt,
      items: [
        ActionMenuItem(
          label: 'Edit question',
          icon: Icons.edit_rounded,
          onTap: () => openQuestionForm(
            context,
            reviewerId: reviewerId,
            question: question,
          ),
        ),
        ActionMenuItem(
          label: 'Delete question',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () async {
            final confirmed = await confirmDialog(
              context,
              title: 'Delete this question?',
              message: 'It will be removed from this reviewer permanently.',
              icon: Icons.delete_outline_rounded,
            );
            if (confirmed) {
              await state.deleteQuestion(question.id!, reviewerId);
            }
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final reviewer = state.reviewerById(reviewerId);

    if (reviewer == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Atmosphere(
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const EmptyState(
                      icon: Icons.style_rounded,
                      title: 'Reviewer not found',
                      message: 'This deck may have been deleted.',
                    ),
                    const SizedBox(height: 12),
                    SecondaryButton(
                      label: 'Go back',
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

    final subject = state.subjectById(reviewer.subjectId);
    final color = subjectColor(subject?.color ?? 0);
    final questions = state.questionsFor(reviewerId);
    final results = state.resultsFor(reviewerId);
    final best = state.bestScoreFor(reviewerId);
    final mcq = questions
        .where((q) => q.type == QuestionType.multipleChoice)
        .length;
    final tf = questions.where((q) => q.type == QuestionType.trueFalse).length;
    final cards = questions
        .where((q) => q.type == QuestionType.flashcard)
        .length;
    final average = results.isEmpty
        ? null
        : results.map((r) => r.percentage).reduce((a, b) => a + b) /
              results.length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Atmosphere(
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ScreenHeader(
                  title: reviewer.title,
                  eyebrow: subject?.name ?? 'General reviewer',
                  subtitle: reviewer.description.trim().isEmpty
                      ? 'A quiet place to practise what you know.'
                      : reviewer.description,
                  onBack: () => Navigator.of(context).pop(),
                  actions: [
                    CircleIconButton(
                      icon: Icons.add_rounded,
                      filled: true,
                      onPressed: () =>
                          openQuestionForm(context, reviewerId: reviewerId),
                      tooltip: 'Add question',
                    ),
                    CircleIconButton(
                      icon: Icons.more_horiz_rounded,
                      onPressed: () => _deckMenu(context, reviewer),
                      tooltip: 'Deck options',
                    ),
                  ],
                ),
                StudiqCard(
                  padding: EdgeInsets.zero,
                  clip: true,
                  child: Container(
                    padding: const EdgeInsets.all(17),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          color.withValues(alpha: palette.isDark ? 0.28 : 0.16),
                          palette.surface,
                        ],
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 58,
                              height: 58,
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.28),
                                    blurRadius: 15,
                                    offset: const Offset(0, 7),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.style_rounded,
                                color: Colors.white,
                                size: 27,
                              ),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${questions.length} ${questions.length == 1 ? 'question' : 'questions'}',
                                    style: context.text.headlineSmall?.copyWith(
                                      fontSize: 19,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    results.isEmpty
                                        ? 'No quizzes taken yet.'
                                        : '${results.length} ${results.length == 1 ? 'attempt' : 'attempts'} · avg ${average!.round()}%',
                                    style: context.text.bodySmall?.copyWith(
                                      fontSize: 11.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (best != null)
                              RingProgress(
                                value: best / 100,
                                size: 68,
                                stroke: 7,
                                color: best >= 75
                                    ? palette.success
                                    : palette.warning,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${best.round()}',
                                      style: context.text.titleLarge?.copyWith(
                                        fontSize: 16,
                                      ),
                                    ),
                                    Text(
                                      'best',
                                      style: context.text.bodySmall?.copyWith(
                                        fontSize: 8.2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            Tag(label: '$mcq MCQ', color: palette.accent),
                            Tag(
                              label: '$tf True/False',
                              color: palette.warning,
                            ),
                            Tag(label: '$cards Cards', color: palette.success),
                          ],
                        ),
                        const SizedBox(height: 14),
                        PrimaryButton(
                          label: questions.isEmpty
                              ? 'Add a question to begin'
                              : 'Start quiz · ${plural(questions.length, 'question')}',
                          icon: questions.isEmpty
                              ? Icons.add_rounded
                              : Icons.play_arrow_rounded,
                          height: 50,
                          onPressed: questions.isEmpty
                              ? () => openQuestionForm(
                                  context,
                                  reviewerId: reviewerId,
                                )
                              : () => pushQuizRunner(context, reviewer),
                        ),
                      ],
                    ),
                  ),
                ),
                SectionHeader(
                  title: 'Questions',
                  subtitle: questions.isEmpty
                      ? 'Add multiple choice, true or false, and flashcard prompts.'
                      : 'Tap a question to edit it.',
                  actionLabel: 'Add',
                  onAction: () =>
                      openQuestionForm(context, reviewerId: reviewerId),
                ),
                if (questions.isEmpty)
                  EmptyState(
                    icon: Icons.help_outline_rounded,
                    title: 'No questions yet',
                    message: 'A deck becomes useful with a few questions. Start with one you can answer confidently.',
                    actionLabel: 'Add the first question',
                    onAction: () =>
                        openQuestionForm(context, reviewerId: reviewerId),
                  )
                else
                  for (var i = 0; i < questions.length; i++)
                    _QuestionCard(
                      index: i,
                      question: questions[i],
                      onTap: () => openQuestionForm(
                        context,
                        reviewerId: reviewerId,
                        question: questions[i],
                      ),
                      onMenu: () => _questionMenu(context, questions[i]),
                    ),
                if (results.isNotEmpty) ...[
                  SectionHeader(
                    title: 'Quiz history',
                    subtitle: 'Your most recent attempts first.',
                  ),
                  for (final result in results.take(8))
                    StudiqCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      radius: AppRadius.panel,
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color:
                                  (result.percentage >= 75
                                          ? palette.success
                                          : palette.warning)
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Center(
                              child: Text(
                                '${result.percentage.round()}%',
                                style: context.text.titleMedium?.copyWith(
                                  fontSize: 12.5,
                                  color: result.percentage >= 75
                                      ? palette.success
                                      : palette.warning,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${result.correct} of ${result.total} correct',
                                  style: context.text.titleMedium?.copyWith(
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  '${Dates.compactDate(result.takenAt)} · ${Dates.time(result.takenAt)}',
                                  style: context.text.bodySmall?.copyWith(
                                    fontSize: 10.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Tag(
                            label: result.percentage >= 75
                                ? 'Passed'
                                : 'Review',
                            color: result.percentage >= 75
                                ? palette.success
                                : palette.warning,
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 12),
                PremiumBanner(
                  title: 'Why self-testing works',
                  message: 'Recalling an answer before seeing it strengthens memory more than re-reading. Keep attempts short and frequent.',
                  icon: Icons.psychology_alt_rounded,
                  color: color,
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.index,
    required this.question,
    required this.onTap,
    required this.onMenu,
  });

  final int index;
  final QuizQuestion question;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = switch (question.type) {
      QuestionType.multipleChoice => palette.accent,
      QuestionType.trueFalse => palette.warning,
      QuestionType.flashcard => palette.success,
    };
    return StudiqCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(13, 12, 8, 12),
      radius: AppRadius.panel,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: palette.isDark ? 0.18 : 0.10),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              '${index + 1}',
              style: context.text.labelMedium?.copyWith(
                fontSize: 11,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  question.prompt,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium?.copyWith(fontSize: 13.4),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Tag(label: question.type.shortLabel, color: color),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'Answer: ${question.correctLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(fontSize: 10.4),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onMenu,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Icon(
                Icons.more_vert_rounded,
                size: 17,
                color: palette.faint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
