import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../data/models/reviewer.dart';
import '../../navigation.dart';
import '../../state/app_state.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/fields.dart';
import '../../widgets/surfaces.dart';

class ReviewersScreen extends StatefulWidget {
  const ReviewersScreen({super.key});

  @override
  State<ReviewersScreen> createState() => _ReviewersScreenState();
}

class _ReviewersScreenState extends State<ReviewersScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Reviewer> _filtered(AppState state) {
    final query = _query.trim().toLowerCase();
    final list = state.reviewers.where((reviewer) {
      if (query.isEmpty) return true;
      final subject = state.subjectById(reviewer.subjectId)?.name ?? '';
      return reviewer.title.toLowerCase().contains(query) ||
          reviewer.description.toLowerCase().contains(query) ||
          subject.toLowerCase().contains(query);
    }).toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  Future<void> _menu(Reviewer reviewer) async {
    final state = AppScope.read(context);
    await showActionMenu(
      context,
      title: reviewer.title,
      items: [
        ActionMenuItem(
          label: 'Open reviewer',
          icon: Icons.style_rounded,
          onTap: () => pushReviewerDetail(context, reviewer),
        ),
        ActionMenuItem(
          label: 'Start quiz',
          icon: Icons.play_arrow_rounded,
          color: context.palette.success,
          onTap: () => pushQuizRunner(context, reviewer),
        ),
        ActionMenuItem(
          label: 'Edit reviewer',
          icon: Icons.edit_rounded,
          onTap: () => openReviewerForm(context, reviewer: reviewer),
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
            if (confirmed) await state.deleteReviewer(reviewer.id!);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final reviewers = _filtered(state);
    final totalQuestions = state.reviewers.fold<int>(
      0,
      (sum, reviewer) => sum + state.questionsFor(reviewer.id!).length,
    );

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
                  title: 'Reviewers',
                  eyebrow: plural(state.reviewers.length, 'deck'),
                  subtitle: 'Build question decks and quiz yourself offline, as often as you like.',
                  onBack: () => Navigator.of(context).pop(),
                  actions: [
                    CircleIconButton(
                      icon: Icons.add_rounded,
                      filled: true,
                      onPressed: () => openReviewerForm(context),
                      tooltip: 'New reviewer',
                    ),
                  ],
                ),
                if (state.reviewers.isNotEmpty)
                  StudiqCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: StatBlock(
                            value: '${state.reviewers.length}',
                            label: 'Decks',
                            icon: Icons.style_rounded,
                          ),
                        ),
                        Expanded(
                          child: StatBlock(
                            value: '$totalQuestions',
                            label: 'Questions',
                            icon: Icons.help_outline_rounded,
                            color: palette.accent,
                          ),
                        ),
                        Expanded(
                          child: StatBlock(
                            value: '${state.quizResults.length}',
                            label: 'Quizzes taken',
                            icon: Icons.emoji_events_outlined,
                            color: palette.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (state.reviewers.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SearchInput(
                    controller: _search,
                    hint: 'Search reviewers',
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ],
                SectionHeader(
                  title: 'Your decks',
                  subtitle: reviewers.isEmpty
                      ? 'No reviewers match your search.'
                      : 'Tap a deck to manage questions or start a quiz.',
                ),
                if (reviewers.isEmpty)
                  EmptyState(
                    icon: Icons.style_rounded,
                    title: state.reviewers.isEmpty
                        ? 'No reviewers yet'
                        : 'No matches',
                    message: state.reviewers.isEmpty
                        ? 'Create a deck for a subject, add multiple choice, true or false and flashcard questions, then test yourself.'
                        : 'Try a different search term.',
                    actionLabel: state.reviewers.isEmpty
                        ? 'Create a reviewer'
                        : null,
                    onAction: state.reviewers.isEmpty
                        ? () => openReviewerForm(context)
                        : null,
                  )
                else
                  for (final reviewer in reviewers)
                    _ReviewerCard(
                      reviewer: reviewer,
                      subjectName: state.subjectById(reviewer.subjectId)?.name,
                      subjectColorIndex:
                          state.subjectById(reviewer.subjectId)?.color ?? 0,
                      questionCount: state.questionsFor(reviewer.id!).length,
                      bestScore: state.bestScoreFor(reviewer.id!),
                      attemptCount: state.resultsFor(reviewer.id!).length,
                      onTap: () => pushReviewerDetail(context, reviewer),
                      onPlay: () => pushQuizRunner(context, reviewer),
                      onMenu: () => _menu(reviewer),
                    ),
                const SizedBox(height: 12),
                PremiumBanner(
                  title: 'Practice without pressure',
                  message: 'Every quiz is scored on this device. Results are for you — not a leaderboard, not a cloud account.',
                  icon: Icons.lock_outline_rounded,
                  color: palette.success,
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

class _ReviewerCard extends StatelessWidget {
  const _ReviewerCard({
    required this.reviewer,
    required this.subjectName,
    required this.subjectColorIndex,
    required this.questionCount,
    required this.bestScore,
    required this.attemptCount,
    required this.onTap,
    required this.onPlay,
    required this.onMenu,
  });

  final Reviewer reviewer;
  final String? subjectName;
  final int subjectColorIndex;
  final int questionCount;
  final double? bestScore;
  final int attemptCount;
  final VoidCallback onTap;
  final VoidCallback onPlay;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = subjectColor(subjectColorIndex);
    return StudiqCard(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.fromLTRB(14, 13, 9, 13),
      radius: AppRadius.panel,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 50,
            height: 54,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  color.withValues(alpha: palette.isDark ? 0.35 : 0.24),
                  color.withValues(alpha: palette.isDark ? 0.18 : 0.10),
                ],
              ),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              Icons.style_rounded,
              color: context.isDark
                  ? Color.lerp(color, Colors.white, 0.35)
                  : color,
              size: 23,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reviewer.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium?.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    if (subjectName != null) ...[
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          subjectName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall?.copyWith(
                            fontSize: 10.6,
                          ),
                        ),
                      ),
                      Text(
                        ' · ',
                        style: context.text.bodySmall?.copyWith(
                          fontSize: 10.6,
                          color: palette.faint,
                        ),
                      ),
                    ],
                    Text(
                      '$questionCount ${questionCount == 1 ? 'question' : 'questions'}',
                      style: context.text.bodySmall?.copyWith(fontSize: 10.6),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (bestScore != null)
                      Tag(
                        label: 'Best ${bestScore!.round()}%',
                        color: bestScore! >= 75
                            ? palette.success
                            : palette.warning,
                      )
                    else
                      Tag(label: 'Not attempted', color: palette.faint),
                    const SizedBox(width: 6),
                    if (attemptCount > 0)
                      Text(
                        '$attemptCount ${attemptCount == 1 ? 'attempt' : 'attempts'}',
                        style: context.text.bodySmall?.copyWith(fontSize: 9.8),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: questionCount == 0 ? null : onPlay,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: questionCount == 0
                    ? palette.surfaceMuted
                    : palette.accent,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.play_arrow_rounded,
                size: 21,
                color: questionCount == 0 ? palette.faint : Colors.white,
              ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onMenu,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              child: Icon(
                Icons.more_vert_rounded,
                size: 18,
                color: palette.faint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
