import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/design.dart';
import '../data/models.dart';
import '../services/answer_matcher.dart';
import '../services/question_difficulty.dart';
import '../services/question_quality_validator.dart';
import '../services/quiz_deck.dart';
import '../services/study_preferences.dart';
import '../state/app_controller.dart';
import '../widgets/ui.dart';

enum QuizMode {
  multipleChoice,
  trueFalse,
  identification,
  enumeration,
  mixed,
  review,
}

extension QuizModeX on QuizMode {
  String get key => switch (this) {
    QuizMode.multipleChoice => 'mcq',
    QuizMode.trueFalse => 'tf',
    QuizMode.identification => 'ident',
    QuizMode.enumeration => 'enum',
    QuizMode.mixed => 'mixed',
    QuizMode.review => 'review',
  };

  Set<ItemType> get types => switch (this) {
    QuizMode.multipleChoice => const {ItemType.multipleChoice},
    QuizMode.trueFalse => const {ItemType.trueFalse},
    QuizMode.identification => const {ItemType.identification},
    QuizMode.enumeration => const {ItemType.enumeration},
    QuizMode.mixed => const {
      ItemType.multipleChoice,
      ItemType.trueFalse,
      ItemType.identification,
      ItemType.enumeration,
    },
    QuizMode.review => const {
      ItemType.multipleChoice,
      ItemType.trueFalse,
      ItemType.identification,
      ItemType.enumeration,
    },
  };
}

String modeLabel(String key) => switch (key) {
  'mcq' => 'Multiple choice',
  'tf' => 'True or False',
  'ident' => 'Identification',
  'enum' => 'Enumeration',
  'mixed' => 'Mixed questions',
  'matching' => 'Matching',
  'flashcards' => 'Flashcards',
  'review' => 'Review mistakes',
  _ => key,
};

List<Fact> matchableFacts(List<Fact> facts) =>
    QuestionQualityValidator.validateMatchingFacts(
      facts.where((f) => f.id != null).toList(),
    ).where((f) => f.term.length <= 90 && f.definition.length <= 140).toList();

String feedbackText(StudyItem item) {
  final parts = <String>[];
  if (item.explanation.isNotEmpty &&
      item.explanation != 'From your document.') {
    parts.add(item.explanation);
  }
  final quoted = item.explanation.contains('The source says:');
  if (item.source.isNotEmpty && !quoted) {
    parts.add('From your document: "${item.source}"');
  } else if (parts.isEmpty) {
    parts.add('From your document.');
  }
  if (item.topic.isNotEmpty) parts.add('Topic: ${item.topic}');
  return parts.join('\n\n');
}

class FlashcardScreen extends StatefulWidget {
  const FlashcardScreen({
    super.key,
    required this.materialId,
    this.limit = 10,
    this.difficulty = QuestionDifficulty.all,
    this.topic,
  });

  final int materialId;
  final int limit;
  final QuestionDifficulty difficulty;
  final String? topic;

  @override
  State<FlashcardScreen> createState() => _FlashcardScreenState();
}

class _FlashcardScreenState extends State<FlashcardScreen> {
  List<StudyItem> _all = [];
  List<StudyItem> _deck = [];
  final Map<int, int> _status = {};
  final Map<int, bool> _bookmarks = {};
  final Stopwatch _clock = Stopwatch();
  bool _loading = true;
  bool _flipped = false;
  bool _onlyLearning = false;
  bool _onlyBookmarked = false;
  bool _saved = false;
  bool _finished = false;
  int _index = 0;
  int _sessionKnown = 0;
  int _sessionLearning = 0;
  String _shortfall = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = AppScope.read(context);
    final deck = await QuizDeckLoader.load(
      c,
      materialId: widget.materialId,
      types: const {ItemType.flashcard},
      requested: widget.limit,
      difficulty: widget.difficulty,
      topic: widget.topic,
    );
    final items = deck.items;
    if (!mounted) return;
    _status.clear();
    _bookmarks.clear();
    for (final i in items) {
      _status[i.id!] = i.flashStatus;
      _bookmarks[i.id!] = i.bookmarked;
    }
    _all = items;
    _shortfall = deck.message;
    _clock.start();
    _buildDeck();
    setState(() => _loading = false);
  }

  void _buildDeck() {
    final source = _onlyBookmarked
        ? _all.where((i) => _bookmarks[i.id] == true).toList()
        : _all;
    final pending = source.where((i) => _status[i.id] != 2).toList();
    final known = source.where((i) => _status[i.id] == 2).toList();
    _deck = _onlyLearning ? pending : [...pending, ...known];
    _index = 0;
    _flipped = false;
    _finished = false;
    _saved = false;
    _sessionKnown = 0;
    _sessionLearning = 0;
  }

  Future<void> _toggleBookmark() async {
    if (_deck.isEmpty) return;
    final item = _deck[_index];
    final next = !(_bookmarks[item.id] ?? false);
    setState(() {
      _bookmarks[item.id!] = next;
      if (next) {
        _all = _all
            .map((i) => i.id == item.id ? i.copyWith(bookmarked: true) : i)
            .toList();
      } else {
        _all = _all
            .map((i) => i.id == item.id ? i.copyWith(bookmarked: false) : i)
            .toList();
      }
    });
    await AppScope.read(context).repo.setBookmarked(item.id!, next);
    if (mounted && _onlyBookmarked && !next) {
      setState(_buildDeck);
    }
  }

  Future<void> _editCard() async {
    if (_deck.isEmpty) return;
    final item = _deck[_index];
    final repo = AppScope.read(context).repo;
    final prompt = TextEditingController(text: item.prompt);
    final answer = TextEditingController(text: item.answer);
    final explanation = TextEditingController(text: item.explanation);
    final source = TextEditingController(text: item.source);
    final form = GlobalKey<FormState>();
    final saved = await showClaySheet<bool>(
      context,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Edit flashcard',
                  style: ctx.text.titleLarge?.copyWith(fontSize: 16),
                ),
                const SizedBox(height: 3),
                Text(
                  'Changes apply only to this card.',
                  style: ctx.text.bodySmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: ctx.palette.muted,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: prompt,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Front / term'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: answer,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Back / answer'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: explanation,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Explanation (optional)',
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: source,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Source excerpt (optional)',
                  ),
                ),
                const SizedBox(height: 16),
                ClayButton(
                  label: 'Save card',
                  onTap: () {
                    if (form.currentState!.validate()) {
                      Navigator.pop(ctx, true);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved == true) {
      try {
        await repo.updateFlashcard(
          itemId: item.id!,
          prompt: prompt.text.trim(),
          answer: answer.text.trim(),
          explanation: explanation.text.trim(),
          source: source.text.trim(),
        );
        if (mounted) {
          setState(() {
            _all = _all
                .map(
                  (i) => i.id == item.id
                      ? i.copyWith(
                          prompt: prompt.text.trim(),
                          answer: answer.text.trim(),
                          explanation: explanation.text.trim(),
                          source: source.text.trim(),
                        )
                      : i,
                )
                .toList();
            _deck = _deck
                .map(
                  (i) => i.id == item.id
                      ? i.copyWith(
                          prompt: prompt.text.trim(),
                          answer: answer.text.trim(),
                          explanation: explanation.text.trim(),
                          source: source.text.trim(),
                        )
                      : i,
                )
                .toList();
            _flipped = false;
          });
        }
      } catch (_) {
        if (mounted) {
          showMessage(
            context,
            'This card could not be saved. Another card may already use the '
            'same front and back.',
          );
        }
      }
    }
    prompt.dispose();
    answer.dispose();
    explanation.dispose();
    source.dispose();
  }

  Future<void> _mark(int status) async {
    if (_finished || _deck.isEmpty) return;
    final item = _deck[_index];
    final c = AppScope.read(context);
    _status[item.id!] = status;
    if (status == 2) {
      _sessionKnown++;
    } else {
      _sessionLearning++;
    }
    await c.repo.setFlashStatus(item.id!, status);
    if (!mounted) return;
    _advance();
  }

  void _advance() {
    if (_index >= _deck.length - 1) {
      setState(() => _finished = true);
      unawaited(_saveAttempt());
    } else {
      setState(() {
        _index++;
        _flipped = false;
      });
    }
  }

  Future<void> _saveAttempt() async {
    if (_saved) return;
    _saved = true;
    final c = AppScope.read(context);
    final total = _sessionKnown + _sessionLearning;
    if (total == 0) return;
    await c.repo.saveAttempt(
      materialId: widget.materialId,
      mode: 'flashcards',
      total: total,
      correct: _sessionKnown,
      durationSec: _clock.elapsed.inSeconds,
    );
  }

  void _move(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= _deck.length) return;
    setState(() {
      _index = next;
      _flipped = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.read(context);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) c.bump();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Backdrop(
          child: SafeArea(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _all.isEmpty
                ? Center(
                    child: EmptyState(
                      icon: Icons.filter_alt_off_rounded,
                      title: 'No cards at this level',
                      message: 'This deck has no flashcards at the selected difficulty. Try another level from the material screen.',
                      actionLabel: 'Go back',
                      onAction: () => Navigator.of(context).pop(),
                    ),
                  )
                : _deck.isEmpty
                ? Center(
                    child: EmptyState(
                      icon: _onlyBookmarked
                          ? Icons.bookmark_border_rounded
                          : Icons.check_circle_outline_rounded,
                      title: _onlyBookmarked
                          ? 'No bookmarked cards'
                          : 'All cards known',
                      message: _onlyBookmarked
                          ? 'Bookmark cards while studying to build a focused '
                                'review deck.'
                          : 'Every card in this deck is marked as known.',
                      actionLabel: _onlyBookmarked
                          ? 'Show all cards'
                          : 'Review all cards',
                      onAction: () => setState(() {
                        if (_onlyBookmarked) {
                          _onlyBookmarked = false;
                        } else {
                          _onlyLearning = false;
                        }
                        _buildDeck();
                      }),
                    ),
                  )
                : _finished
                ? _summary(context)
                : _playing(context),
          ),
        ),
      ),
    );
  }

  Widget _playing(BuildContext context) {
    final p = context.palette;
    final item = _deck[_index];
    final bookmarked = _bookmarks[item.id] == true;
    return Column(
      children: [
        SubHeader(
          title: 'Flashcards',
          subtitle: '${_index + 1} of ${_deck.length}',
          onBack: () => Navigator.of(context).pop(),
          trailing: [
            ClayIconButton(
              icon: bookmarked
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
              tooltip: bookmarked ? 'Remove bookmark' : 'Bookmark this card',
              color: bookmarked ? p.accent : p.muted,
              onTap: _toggleBookmark,
            ),
            const SizedBox(width: 4),
            ClayIconButton(
              icon: Icons.edit_outlined,
              tooltip: 'Edit card',
              onTap: _editCard,
            ),
          ],
        ),
        Expanded(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SlimProgress(value: (_index + 1) / _deck.length, height: 6),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        PillChip(
                          label: 'Learning only',
                          selected: _onlyLearning,
                          onTap: () => setState(() {
                            _onlyLearning = !_onlyLearning;
                            _buildDeck();
                          }),
                        ),
                        PillChip(
                          label: 'Bookmarked',
                          selected: _onlyBookmarked,
                          onTap: () => setState(() {
                            _onlyBookmarked = !_onlyBookmarked;
                            _buildDeck();
                          }),
                        ),
                      ],
                    ),
                    if (_all.length < widget.limit)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _shortfall.isEmpty
                              ? 'Requested ${widget.limit} · ${_all.length} available at this level'
                              : _shortfall,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall?.copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            height: 1.45,
                            color: p.muted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final screenH = MediaQuery.sizeOf(context).height;
                    final available = constraints.maxHeight - 62;
                    final height = math.min(
                      math.min(screenH * 0.52, 450.0),
                      math.max(140.0, available),
                    );
                    return Center(child: _card(context, height));
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: _FlashRateButton(
                        label: 'Again',
                        primary: false,
                        onTap: () => _mark(1),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _FlashRateButton(
                        label: 'Got it',
                        primary: true,
                        onTap: () => _mark(2),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                child: Row(
                  children: [
                    _MiniNavButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Previous card',
                      onTap: _index == 0 ? null : () => _move(-1),
                    ),
                    Expanded(
                      child: Text(
                        '$_sessionKnown known · $_sessionLearning marked again',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: p.muted,
                        ),
                      ),
                    ),
                    _MiniNavButton(
                      icon: Icons.arrow_forward_rounded,
                      tooltip: 'Next card',
                      onTap: _index >= _deck.length - 1 ? null : () => _move(1),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, double height) {
    final item = _deck[_index];
    final p = context.palette;
    final sourceNote = item.source.isNotEmpty && item.source != item.answer
        ? 'From your document: ${item.source}'
        : 'How well did you know it?';
    final faceInk = p.ink;

    Widget face({
      required String label,
      required String text,
      required String note,
      Gradient? gradient,
      Color? color,
    }) => Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? const Color(0xFF1B2444)) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: p.isDark ? Colors.white.withValues(alpha: 0.08) : p.border,
        ),
        boxShadow: context.softShadow,
      ),
      child: Column(
        children: [
          Caption(label),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.font,
                    fontSize: 30,
                    height: 1.22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: faceInk,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            note,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              height: 1.4,
              color: p.muted,
            ),
          ),
        ],
      ),
    );

    final front = face(
      label: 'Term',
      text: item.prompt,
      note: 'Tap the card to reveal the answer',
      color: p.isDark ? const Color(0xFF1B2444) : Colors.white,
    );
    final back = face(
      label: 'Definition',
      text: item.answer,
      note: sourceNote,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: p.isDark
            ? [const Color(0xFF4FE0A0).withValues(alpha: 0.14), p.surfaceStrong]
            : [const Color(0xB3B4EAD0), p.surface],
      ),
    );

    Widget underlay(Color color, double degrees) => Positioned.fill(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Transform.rotate(
          angle: degrees * math.pi / 180,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AppRadius.card),
              boxShadow: context.softShadow,
            ),
          ),
        ),
      ),
    );

    return SizedBox(
      height: height,
      child: Center(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            underlay(const Color(0xFF8B6FD0), 6),
            underlay(const Color(0xFF2A9D9F), -5),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _flipped = !_flipped),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: _flipped ? 1 : 0),
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) {
                    final angle = value * math.pi;
                    final showBack = value > 0.5;
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0012)
                        ..rotateY(angle),
                      child: showBack
                          ? Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()..rotateY(math.pi),
                              child: back,
                            )
                          : front,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary(BuildContext context) {
    final source = _onlyBookmarked
        ? _all.where((i) => _bookmarks[i.id] == true)
        : _all;
    final learning = source.where((i) => _status[i.id] != 2).length;
    final total = _sessionKnown + _sessionLearning;
    return ResultView(
      title: 'Flashcards · done',
      headline: 'Deck complete',
      detail:
          '$_sessionKnown known · $_sessionLearning marked again  ·  ${formatDuration(_clock.elapsed.inSeconds)}',
      ratio: total == 0 ? 0 : _sessionKnown / total,
      ringLabel: 'known',
      primaryLabel: learning > 0
          ? 'Study cards still learning'
          : 'Restart deck',
      onPrimary: () => setState(() {
        _onlyLearning = learning > 0;
        _clock
          ..reset()
          ..start();
        _buildDeck();
      }),
      onDone: () => Navigator.of(context).pop(),
    );
  }
}

class _FlashRateButton extends StatefulWidget {
  const _FlashRateButton({
    required this.label,
    required this.primary,
    required this.onTap,
  });

  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  State<_FlashRateButton> createState() => _FlashRateButtonState();
}

class _FlashRateButtonState extends State<_FlashRateButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final primary = widget.primary;
    final fg = primary ? Colors.white : const Color(0xFFD9533D);
    final edge = primary ? const Color(0xFF176366) : const Color(0xFFEFB1A6);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        height: 56,
        transform: Matrix4.translationValues(0, _down ? 4 : 0, 0),
        decoration: BoxDecoration(
          gradient: primary ? AppGradients.teal : null,
          color: primary ? null : (p.isDark ? p.surfaceStrong : Colors.white),
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: primary
              ? null
              : Border.all(color: const Color(0xFFF0705A), width: 2),
          boxShadow: [
            BoxShadow(
              color: edge,
              offset: Offset(0, _down ? 2 : 6),
              blurRadius: 0,
            ),
            BoxShadow(
              color: p.shadow.withValues(alpha: p.isDark ? 0.3 : 0.16),
              offset: const Offset(4, 10),
              blurRadius: 18,
              spreadRadius: -8,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          widget.label,
          style: TextStyle(
            fontFamily: AppTheme.font,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
            color: fg,
          ),
        ),
      ),
    );
  }
}

class _MiniNavButton extends StatelessWidget {
  const _MiniNavButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: enabled ? 1 : 0.35,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: p.isDark ? p.surfaceStrong : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: p.border),
              boxShadow: [
                BoxShadow(
                  color: p.shadow.withValues(alpha: p.isDark ? 0.35 : 0.12),
                  offset: const Offset(1, 2),
                  blurRadius: 4,
                ),
              ],
            ),
            child: Icon(icon, size: 18, color: p.muted),
          ),
        ),
      ),
    );
  }
}

class ResultView extends StatelessWidget {
  const ResultView({
    super.key,
    required this.title,
    required this.headline,
    required this.detail,
    required this.ratio,
    required this.primaryLabel,
    required this.onPrimary,
    required this.onDone,
    this.secondaryLabel,
    this.onSecondary,
    this.missed = const [],
    this.sections = const [],
    this.ringLabel = 'score',
  });

  final List<(String, List<String>)> sections;

  final String title;
  final String headline;
  final String detail;
  final double ratio;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final VoidCallback onDone;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final List<String> missed;
  final String ringLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListView(
      key: const ValueKey('result-view'),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
      children: [
        Row(
          children: [
            ClayIconButton(
              icon: Icons.arrow_back_ios_new_rounded,
              iconSize: 18,
              tooltip: 'Back to material',
              onTap: onDone,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleSmall?.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        AppCard(
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 26),
          child: Column(
            children: [
              SizedBox(
                width: 120,
                height: 120,
                child: CustomPaint(
                  painter: RingPainter(
                    progress: ratio,
                    track: p.surfaceMuted.withValues(alpha: p.isDark ? 0.7 : 1),
                    color: p.accent,
                    stroke: 11,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(ratio * 100).round()}%',
                          style: TextStyle(
                            fontFamily: AppTheme.font,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                            height: 1.05,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ringLabel,
                          style: TextStyle(
                            fontFamily: AppTheme.font,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                headline,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTheme.font,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  height: 1.2,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: context.text.bodySmall?.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                  color: p.muted,
                ),
              ),
              const SizedBox(height: 16),
              ClayButton(label: primaryLabel, onTap: onPrimary),
              if (secondaryLabel != null) ...[
                const SizedBox(height: 10),
                ClayButton(
                  label: secondaryLabel!,
                  style: ClayButtonStyle.ghost,
                  onTap: onSecondary,
                ),
              ],
              const SizedBox(height: 6),
              Center(
                child: ClayLink(label: 'Back to material', onTap: onDone),
              ),
            ],
          ),
        ),
        for (final section in sections) ...[
          SectionLabel(section.$1),
          AppCard(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.all(14),
            child: Text(
              section.$2.join('\n'),
              style: context.text.bodySmall?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],
        if (missed.isNotEmpty) ...[
          const SectionLabel('Missed this round'),
          for (final m in missed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                margin: EdgeInsets.zero,
                padding: const EdgeInsets.all(14),
                child: Text(
                  m,
                  style: context.text.bodySmall?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class QuizScreen extends StatefulWidget {
  const QuizScreen({
    super.key,
    required this.materialId,
    required this.mode,
    this.limit = 10,
    this.timerSeconds = 0,
    this.difficulty = QuestionDifficulty.all,
    this.topic,
    this.replayItems,
  });

  final int materialId;
  final QuizMode mode;
  final int limit;
  final int timerSeconds;
  final QuestionDifficulty difficulty;
  final String? topic;

  final List<StudyItem>? replayItems;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  final _rng = math.Random();
  final _input = TextEditingController();
  final Stopwatch _clock = Stopwatch();
  Timer? _countdown;

  List<StudyItem> _items = [];
  List<String> _options = [];
  final List<bool> _results = [];
  final List<StudyItem> _missed = [];
  bool _loading = true;
  bool _answered = false;
  bool _correct = false;
  bool _finished = false;
  bool _saved = false;
  bool _busy = false;
  bool _overridden = false;
  bool _closeMatch = false;
  String? _selected;
  String _shortfall = '';
  int _index = 0;
  int _left = 0;
  List<TypeReport> _reports = const [];
  List<Fact> _facts = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _countdown?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await _loadRound();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'STUDIQ could not prepare questions for this material.';
        _loading = false;
      });
    }
  }

  Future<void> _loadRound() async {
    final replay = widget.replayItems;
    if (replay != null && replay.isNotEmpty) {
      _facts = await AppScope.read(context).repo.loadFacts(widget.materialId);
      if (!mounted) return;
      setState(() {
        _items = [...replay];
        _shortfall = '';
        _results.clear();
        _missed.clear();
        _index = 0;
        _finished = false;
        _saved = false;
        _loading = false;
      });
      _clock
        ..reset()
        ..start();
      _prepare();
      return;
    }
    final c = AppScope.read(context);
    var types = widget.mode.types;
    if (widget.mode == QuizMode.mixed) {
      final prefs = c.studyPreferences;
      types = {
        if (prefs.has(StudyMethod.multipleChoice)) ItemType.multipleChoice,
        if (prefs.has(StudyMethod.trueFalse)) ItemType.trueFalse,
        if (prefs.has(StudyMethod.identification)) ItemType.identification,
        if (prefs.has(StudyMethod.enumeration)) ItemType.enumeration,
      };
    }
    final deck = await QuizDeckLoader.load(
      c,
      materialId: widget.materialId,
      types: types,
      requested: widget.limit,
      difficulty: widget.difficulty,
      topic: widget.topic,
      onlyMistakes: widget.mode == QuizMode.review,
    );
    final items = deck.items;
    _facts = await c.repo.loadFacts(widget.materialId);
    _reports = deck.reports;
    if (!mounted) return;
    setState(() {
      _items = items;
      _shortfall = deck.message;
      _results.clear();
      _missed.clear();
      _index = 0;
      _finished = false;
      _saved = false;
      _loading = false;
    });
    _clock
      ..reset()
      ..start();
    if (items.isNotEmpty) _prepare();
  }

  void _prepare() {
    final item = _items[_index];
    _answered = false;
    _correct = false;
    _overridden = false;
    _closeMatch = false;
    _selected = null;
    _input.clear();
    _options = item.type == ItemType.multipleChoice
        ? ([...item.options]..shuffle(_rng))
        : item.options;
    _countdown?.cancel();
    if (widget.timerSeconds > 0) {
      _left = widget.timerSeconds;
      _countdown = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted || _answered) {
          t.cancel();
          return;
        }
        setState(() => _left--);
        if (_left <= 0) {
          t.cancel();
          _submit(null, timedOut: true);
        }
      });
    }
  }

  Future<void> _submit(String? given, {bool timedOut = false}) async {
    if (_answered || _busy || _finished) return;
    _busy = true;
    final item = _items[_index];
    var correct = false;
    var close = false;
    if (!timedOut && given != null) {
      if (item.type == ItemType.identification) {
        final r = AnswerMatcher.check(
          given,
          item.answer,
          otherTerms: _facts.map((f) => f.term),
        );
        correct = r != MatchResult.wrong;
        close = r == MatchResult.close;
      } else if (item.type == ItemType.enumeration) {
        correct =
            AnswerMatcher.checkList(
              given,
              item.answer,
              ordered: item.options.contains('ordered'),
            ) ==
            MatchResult.correct;
      } else {
        correct = given == item.answer;
      }
    }
    _countdown?.cancel();
    setState(() {
      _answered = true;
      _correct = correct;
      _closeMatch = close;
      _selected = given;
    });
    try {
      final c = AppScope.read(context);
      await c.repo.recordAnswer(item.id!, correct);
    } finally {
      _busy = false;
    }
  }

  Future<void> _overrideCorrect() async {
    if (!_answered || _correct || _overridden) return;
    final item = _items[_index];
    setState(() {
      _correct = true;
      _overridden = true;
    });
    await AppScope.read(context).repo.overrideToCorrect(item.id!);
  }

  void _next() {
    if (!_answered) return;
    _results.add(_correct);
    if (!_correct) _missed.add(_items[_index]);
    if (_index >= _items.length - 1) {
      _countdown?.cancel();
      _clock.stop();
      setState(() => _finished = true);
      unawaited(_saveAttempt());
    } else {
      setState(() {
        _index++;
        _prepare();
      });
    }
  }

  Future<void> _saveAttempt() async {
    if (_saved) return;
    _saved = true;
    final c = AppScope.read(context);
    await c.repo.saveAttempt(
      materialId: widget.materialId,
      mode: widget.mode.key,
      total: _results.length,
      correct: _results.where((r) => r).length,
      durationSec: _clock.elapsed.inSeconds,
    );
  }

  Future<void> _leave() async {
    if (_finished || (_index == 0 && !_answered)) {
      Navigator.of(context).pop();
      return;
    }
    final ok = await confirmAction(
      context,
      title: 'Leave this round?',
      message: 'Answers you already submitted are saved.',
      confirmLabel: 'Leave',
    );
    if (ok && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.read(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _leave();
        c.bump();
      },
      child: Scaffold(
        body: Backdrop(
          child: SafeArea(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _items.isEmpty
                ? Center(
                    child: EmptyState(
                      icon: Icons.inbox_outlined,
                      title: 'Nothing to practice',
                      message: _error != null
                          ? _error!
                          : widget.mode == QuizMode.review
                          ? 'You have no mistakes to review.'
                          : _reports.isNotEmpty
                          ? _reportLines().join('\n\n')
                          : _shortfall.isNotEmpty
                          ? _shortfall
                          : 'This material has no questions for this mode.',
                      actionLabel: 'Go back',
                      onAction: () => Navigator.of(context).pop(),
                    ),
                  )
                : _finished
                ? _summary(context)
                : _question(context),
          ),
        ),
      ),
    );
  }

  Widget _summary(BuildContext context) {
    final correct = _results.where((r) => r).length;
    final total = _results.length;
    final hasMistakes = _missed.isNotEmpty;
    final replaying = widget.replayItems != null;
    final primaryLabel = hasMistakes
        ? 'Retry missed'
        : replaying
        ? 'Replay these'
        : 'Retry';
    final String? secondaryLabel = widget.mode == QuizMode.review
        ? null
        : replaying
        ? 'New full round'
        : hasMistakes
        ? 'Review all mistakes'
        : null;
    return ResultView(
      title: '${modeLabel(widget.mode.key)} · done',
      headline: '$correct of $total correct',
      detail:
          'Accuracy ${total == 0 ? 0 : (correct * 100 / total).round()}%  ·  ${formatDuration(_clock.elapsed.inSeconds)}',
      ratio: total == 0 ? 0 : correct / total,
      ringLabel: 'correct',
      missed: _missed.map(_missedText).toList(),
      sections: _breakdown(),
      primaryLabel: primaryLabel,
      onPrimary: hasMistakes ? _retryMissed : _load,
      secondaryLabel: secondaryLabel,
      onSecondary: replaying ? _startFresh : _reviewAllMistakes,
      onDone: () {
        AppScope.read(context).bump();
        Navigator.of(context).pop();
      },
    );
  }

  List<String> _reportLines() => [
    for (final r in _reports)
      [
        _typeName(r.type),
        'Requested: ${r.requested}',
        'Generated: ${r.generated}',
        'Available: ${r.available}',
        'Status: ${r.status}',
        if (r.sectionCount > 0)
          'Sections: ${r.sectionsCovered} of ${r.sectionCount}',
        if (r.objectives.isNotEmpty) 'Objectives: ${r.objectives.join(', ')}',
        if (r.rejected > 0) 'Refused by quality checks: ${r.rejected}',
        if (r.duplicates > 0) 'Skipped as repeats: ${r.duplicates}',
        if (r.reason.isNotEmpty) 'Why: ${r.reason}',
        if (r.detail.isNotEmpty) r.detail,
      ].join('\n'),
  ];

  static String _typeName(ItemType type) => switch (type) {
    ItemType.multipleChoice => 'Multiple Choice',
    ItemType.trueFalse => 'True or False',
    ItemType.identification => 'Identification',
    ItemType.enumeration => 'Enumeration',
    ItemType.flashcard => 'Flashcards',
  };

  List<(String, List<String>)> _breakdown() {
    Map<String, (int, int)> tally(String Function(StudyItem) key) {
      final out = <String, (int, int)>{};
      for (var i = 0; i < _results.length && i < _items.length; i++) {
        final name = key(_items[i]);
        final (right, total) = out[name] ?? (0, 0);
        out[name] = (right + (_results[i] ? 1 : 0), total + 1);
      }
      return out;
    }

    List<String> lines(Map<String, (int, int)> data) => [
      for (final e in data.entries) '${e.key}: ${e.value.$1}/${e.value.$2}',
    ];

    final topics = tally((i) => i.topic.isEmpty ? 'General' : i.topic);
    final weak = [
      for (final e in topics.entries)
        if (e.value.$1 < e.value.$2 * 0.6) e.key,
    ];
    return [
      ('By question type', lines(tally((i) => _typeName(i.type)))),
      ('By topic', lines(topics)),
      (
        'By difficulty',
        lines(tally((i) => QuestionDifficultyService.classify(i).shortLabel)),
      ),
      if (weak.isNotEmpty) ('Topics to review', weak),
      if (_reports.isNotEmpty) ('Question counts', _reportLines()),
    ];
  }

  String? _mistakeNote(StudyItem item) {
    final given = _selected;
    if (given == null || _correct) return null;
    if (item.type == ItemType.enumeration) {
      final missing = AnswerMatcher.missingItems(given, item.answer);
      if (missing.isNotEmpty) return 'Missing: ${missing.join(', ')}.';
      return AnswerMatcher.givenItems(given).length >
              AnswerMatcher.answerItems(item.answer).length
          ? 'You listed more items than the material has.'
          : 'All items are there, but the order is wrong.';
    }
    if (item.type == ItemType.trueFalse) return null;
    final chosen = AnswerMatcher.normalize(given);
    for (final fact in _facts) {
      if (fact.kind != 'statement' &&
          AnswerMatcher.normalize(fact.term) == chosen) {
        return 'You answered “$given”. In your material, that is described as: ${fact.definition}';
      }
    }
    return 'You answered “$given”, which does not match the source for this question.';
  }

  String _missedText(StudyItem item) {
    final buffer = StringBuffer()
      ..writeln(item.prompt)
      ..writeln('Correct answer: ${item.answer}');
    final feedback = feedbackText(item);
    if (feedback.trim().isNotEmpty) buffer.write('\n$feedback');
    return buffer.toString().trim();
  }

  void _retryMissed() {
    if (_missed.isEmpty) {
      _load();
      return;
    }
    final missed = [..._missed];
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => QuizScreen(
          materialId: widget.materialId,
          mode: widget.mode,
          limit: missed.length,
          timerSeconds: widget.timerSeconds,
          difficulty: widget.difficulty,
          topic: widget.topic,
          replayItems: missed,
        ),
      ),
    );
  }

  void _reviewAllMistakes() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => QuizScreen(
          materialId: widget.materialId,
          mode: QuizMode.review,
          limit: 0,
          timerSeconds: widget.timerSeconds,
          topic: widget.topic,
        ),
      ),
    );
  }

  void _startFresh() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => QuizScreen(
          materialId: widget.materialId,
          mode: widget.mode,
          limit: widget.limit <= 0 ? 10 : widget.limit,
          timerSeconds: widget.timerSeconds,
          difficulty: widget.difficulty,
          topic: widget.topic,
        ),
      ),
    );
  }

  Widget _question(BuildContext context) {
    final item = _items[_index];
    final p = context.palette;
    final score = _results.where((r) => r).length;
    final last = _index >= _items.length - 1;
    return Column(
      children: [
        SubHeader(
          title: modeLabel(widget.mode.key),
          subtitle: '${_index + 1} of ${_items.length}',
          onBack: _leave,
          trailing: [Pill('$score pts')],
        ),
        Expanded(
          child: ListView(
            key: ValueKey('quiz-question-${widget.mode.key}-$_index'),
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            children: [
              SlimProgress(value: _index / _items.length, height: 6),
              if (_reports.any((r) => !r.complete))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    [
                      for (final r in _reports)
                        if (!r.complete)
                          '${_typeName(r.type)}: requested ${r.requested}, '
                              'generated ${r.generated} (short by ${r.shortfall}). '
                              '${r.reason}',
                      'Insufficient valid source material',
                    ].join('\n'),
                    style: context.text.bodySmall?.copyWith(color: p.muted),
                  ),
                )
              else if (_shortfall.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _shortfall,
                    style: context.text.bodySmall?.copyWith(color: p.muted),
                  ),
                ),
              if (widget.timerSeconds > 0) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: Pill(
                    '${math.max(_left, 0)}s',
                    color: _left <= 5 ? p.danger : p.muted,
                    background: _left <= 5 ? p.dangerSoft : p.surfaceMuted,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 16),
                child: Text(
                  item.prompt,
                  style: TextStyle(
                    fontFamily: AppTheme.font,
                    fontSize: item.prompt.length > 170 ? 21 : 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    height: 1.3,
                    color: p.ink,
                  ),
                ),
              ),
              if (item.type == ItemType.multipleChoice) ..._mcq(context, item),
              if (item.type == ItemType.trueFalse) _trueFalse(context, item),
              if (item.type == ItemType.identification ||
                  item.type == ItemType.enumeration)
                _ident(context, item),
              if (_answered) ...[
                const SizedBox(height: 6),
                _feedback(context, item),
              ],
              const SizedBox(height: 16),
              if (_answered)
                ClayButton(
                  label: last ? 'See results' : 'Next question',
                  onTap: _next,
                )
              else if (item.type == ItemType.multipleChoice ||
                  item.type == ItemType.trueFalse)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'Choose the best answer.',
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                      color: p.muted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  _OptState _optionState(String option, StudyItem item) {
    if (!_answered) return _OptState.idle;
    if (option == item.answer) return _OptState.ok;
    if (option == _selected) return _OptState.no;
    return _OptState.idle;
  }

  List<Widget> _mcq(BuildContext context, StudyItem item) {
    const letters = ['A', 'B', 'C', 'D', 'E'];
    return [
      for (var i = 0; i < _options.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _QuizOption(
            keyLabel: i < letters.length ? letters[i] : '${i + 1}',
            text: _options[i],
            state: _optionState(_options[i], item),
            onTap: _answered ? null : () => _submit(_options[i]),
          ),
        ),
    ];
  }

  Widget _trueFalse(BuildContext context, StudyItem item) {
    Widget option(String key, String label) => Expanded(
      child: _QuizOption(
        keyLabel: key,
        text: label,
        state: _optionState(label, item),
        onTap: _answered ? null : () => _submit(label),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        option('T', 'True'),
        const SizedBox(width: 12),
        option('F', 'False'),
      ],
    );
  }

  Widget _ident(BuildContext context, StudyItem item) {
    final isList = item.type == ItemType.enumeration;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _input,
          enabled: !_answered,
          minLines: isList ? 3 : 1,
          maxLines: isList ? 6 : 1,
          keyboardType: isList ? TextInputType.multiline : TextInputType.text,
          textInputAction: isList
              ? TextInputAction.newline
              : TextInputAction.done,
          decoration: InputDecoration(
            hintText: isList
                ? 'Type each item on a new line, or separate with commas'
                : 'Type your answer',
            alignLabelWithHint: isList,
          ),
          onSubmitted: (v) {
            if (!isList && v.trim().isNotEmpty) _submit(v);
          },
        ),
        const SizedBox(height: 12),
        if (!_answered)
          ClayButton(
            label: 'Check answer',
            onTap: () {
              if (_input.text.trim().isEmpty) {
                showMessage(context, 'Type an answer first.');
                return;
              }
              _submit(_input.text);
            },
          ),
      ],
    );
  }

  Widget _feedback(BuildContext context, StudyItem item) {
    final p = context.palette;
    final ok = _correct;
    final note = _mistakeNote(item);
    final explanation = feedbackText(item);
    return AppCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ok ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: ok ? p.accent : p.danger,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _overridden
                      ? 'Marked correct'
                      : ok
                      ? (_closeMatch ? 'Correct (close match)' : 'Correct')
                      : (_selected == null ? 'Time is up' : 'Not quite'),
                  style: context.text.titleSmall?.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (!ok || _closeMatch) ...[
            const SizedBox(height: 8),
            Text(
              item.type == ItemType.enumeration
                  ? 'Expected items:\n${AnswerMatcher.answerItems(item.answer).map((value) => '•  $value').join('\n')}'
                  : 'Answer: ${item.answer}',
              style: context.text.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ],
          if (note != null) ...[
            const SizedBox(height: 8),
            Text(
              note,
              style: context.text.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ],
          if (explanation.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              explanation,
              style: context.text.bodySmall?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1.5,
                color: p.muted,
              ),
            ),
          ],
          if (!ok &&
              (item.type == ItemType.identification ||
                  item.type == ItemType.enumeration) &&
              _selected != null) ...[
            const SizedBox(height: 6),
            ClayLink(
              label: 'I was actually right',
              fontSize: 12.5,
              onTap: _overrideCorrect,
            ),
          ],
        ],
      ),
    );
  }
}

enum _OptState { idle, ok, no }

class _QuizOption extends StatefulWidget {
  const _QuizOption({
    required this.keyLabel,
    required this.text,
    required this.state,
    required this.onTap,
  });

  final String keyLabel;
  final String text;
  final _OptState state;
  final VoidCallback? onTap;

  @override
  State<_QuizOption> createState() => _QuizOptionState();
}

class _QuizOptionState extends State<_QuizOption> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = widget.state;
    final enabled = widget.onTap != null;
    final Color bg;
    final Color fg;
    final Color edge;
    final Color keyBg;
    final Color keyFg;
    switch (state) {
      case _OptState.ok:
        bg = const Color(0xFF2A9D9F);
        fg = Colors.white;
        edge = const Color(0xFF176366);
        keyBg = Colors.white;
        keyFg = const Color(0xFF176366);
      case _OptState.no:
        bg = p.isDark ? const Color(0xFF3A2B3C) : const Color(0xFFFBEDEA);
        fg = p.isDark ? p.danger : const Color(0xFFB33A27);
        edge = p.isDark ? const Color(0xFF1E1626) : const Color(0xFFEFB1A6);
        keyBg = p.danger;
        keyFg = Colors.white;
      case _OptState.idle:
        bg = p.isDark ? p.surfaceStrong : Colors.white;
        fg = p.ink;
        edge = p.isDark ? const Color(0xFF0C1225) : const Color(0xFFCBD3E6);
        keyBg = p.surfaceMuted;
        keyFg = p.ink;
    }
    final shadowEdge = _down ? 2.0 : 5.0;
    return Opacity(
      opacity: enabled ? 1 : 0.96,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTapUp: enabled
            ? (_) {
                setState(() => _down = false);
                widget.onTap!();
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          transform: Matrix4.translationValues(0, _down ? 3 : 0, 0),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.white.withValues(alpha: p.isDark ? 0.06 : 0.9),
                offset: const Offset(1, -2),
                blurRadius: 1,
              ),
              BoxShadow(
                color: p.shadow.withValues(alpha: p.isDark ? 0.35 : 0.12),
                offset: const Offset(2, 10),
                blurRadius: 16,
                spreadRadius: -8,
              ),
              BoxShadow(
                color: edge,
                offset: Offset(0, shadowEdge),
                blurRadius: 0,
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: keyBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  widget.keyLabel,
                  style: TextStyle(
                    fontFamily: AppTheme.font,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: keyFg,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.text,
                  style: TextStyle(
                    fontFamily: AppTheme.font,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    color: fg,
                  ),
                ),
              ),
              if (state == _OptState.ok) ...[
                const SizedBox(width: 8),
                const Icon(Icons.check_rounded, size: 22, color: Colors.white),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class MatchingScreen extends StatefulWidget {
  const MatchingScreen({
    super.key,
    required this.materialId,
    required this.facts,
    this.limit = 10,
    this.topic,
  });

  final int materialId;
  final List<Fact> facts;
  final int limit;
  final String? topic;

  @override
  State<MatchingScreen> createState() => _MatchingScreenState();
}

class _MatchingScreenState extends State<MatchingScreen> {
  final _rng = math.Random();
  final Stopwatch _clock = Stopwatch();
  Timer? _ticker;

  List<List<Fact>> _rounds = [];
  List<Fact> _left = [];
  List<Fact> _right = [];
  final Set<int> _matched = {};
  final Set<int> _wrongFacts = {};
  final Set<int> _allFacts = {};
  int? _selectedLeft;
  int? _flashRight;
  int _round = 0;
  int _wrongAttempts = 0;
  bool _finished = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _start() {
    final topic = widget.topic?.trim().toLowerCase() ?? '';
    final scoped = topic.isEmpty
        ? widget.facts
        : widget.facts
              .where((fact) => fact.heading.trim().toLowerCase() == topic)
              .toList();
    final pool = matchableFacts(scoped)..shuffle(_rng);
    final picked = pool.take(widget.limit.clamp(4, 100)).toList();
    if (picked.length < 4) {
      _rounds = const [];
      _left = [];
      _right = [];
      _allFacts.clear();
      _finished = true;
      _saved = true;
      return;
    }
    final roundCount = (picked.length / 6).ceil().clamp(1, 2);
    final size = (picked.length / roundCount).ceil();
    _rounds = [
      for (var i = 0; i < picked.length; i += size)
        picked.sublist(i, math.min(i + size, picked.length)),
    ];
    _round = 0;
    _wrongAttempts = 0;
    _wrongFacts.clear();
    _allFacts
      ..clear()
      ..addAll(picked.map((f) => f.id!));
    _finished = false;
    _saved = false;
    _clock
      ..reset()
      ..start();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_finished) setState(() {});
    });
    _setupRound();
  }

  void _setupRound() {
    final facts = _rounds[_round];
    _left = [...facts]..shuffle(_rng);
    _right = [...facts]..shuffle(_rng);
    _matched.clear();
    _selectedLeft = null;
    _flashRight = null;
  }

  void _tapLeft(Fact fact) {
    if (_matched.contains(fact.id)) return;
    setState(() => _selectedLeft = fact.id);
  }

  Future<void> _tapRight(Fact fact) async {
    final selected = _selectedLeft;
    if (selected == null || _matched.contains(fact.id) || _flashRight != null) {
      return;
    }
    if (selected == fact.id) {
      setState(() {
        _matched.add(fact.id!);
        _selectedLeft = null;
      });
      if (_matched.length == _rounds[_round].length) _roundDone();
    } else {
      setState(() {
        _wrongAttempts++;
        _wrongFacts.add(selected);
        _flashRight = fact.id;
      });
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      setState(() {
        _flashRight = null;
        _selectedLeft = null;
      });
    }
  }

  void _roundDone() {
    if (_round >= _rounds.length - 1) {
      _clock.stop();
      _ticker?.cancel();
      setState(() => _finished = true);
      unawaited(_save());
    } else {
      Future<void>.delayed(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        setState(() {
          _round++;
          _setupRound();
        });
      });
    }
  }

  Future<void> _save() async {
    if (_saved) return;
    _saved = true;
    final c = AppScope.read(context);
    for (final id in _allFacts) {
      await c.repo.recordMatching(id, !_wrongFacts.contains(id));
    }
    await c.repo.saveAttempt(
      materialId: widget.materialId,
      mode: 'matching',
      total: _allFacts.length,
      correct: _allFacts.length - _wrongFacts.length,
      durationSec: _clock.elapsed.inSeconds,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.read(context);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) c.bump();
      },
      child: Scaffold(
        body: Backdrop(
          child: SafeArea(
            child: _allFacts.isEmpty && _finished
                ? Center(
                    child: EmptyState(
                      icon: Icons.extension_off_rounded,
                      title: 'Not enough matching pairs',
                      message: widget.topic == null
                          ? 'Matching needs at least four reliable term-and-meaning pairs.'
                          : 'This topic needs at least four reliable pairs. Choose another topic or All topics.',
                      actionLabel: 'Go back',
                      onAction: () => Navigator.of(context).pop(),
                    ),
                  )
                : _finished
                ? _summary(context)
                : _board(context),
          ),
        ),
      ),
    );
  }

  Widget _summary(BuildContext context) {
    final total = _allFacts.length;
    final clean = total - _wrongFacts.length;
    return ResultView(
      title: 'Matching · done',
      headline: '$clean of $total first try',
      detail:
          'Time ${formatDuration(_clock.elapsed.inSeconds)}  ·  $_wrongAttempts wrong attempts',
      ratio: total == 0 ? 0 : clean / total,
      ringLabel: 'first try',
      primaryLabel: 'Play again',
      onPrimary: () => setState(_start),
      onDone: () => Navigator.of(context).pop(),
    );
  }

  Widget _board(BuildContext context) {
    final p = context.palette;
    Widget tile(Fact fact, String text, {required bool left}) {
      final matched = _matched.contains(fact.id);
      final selected = left && _selectedLeft == fact.id;
      final wrong = !left && _flashRight == fact.id;
      final Color bg;
      final Color fg;
      final Color border;
      final Color edge;
      if (matched) {
        bg = p.isDark ? const Color(0xFF1D3C45) : p.accentSoft;
        fg = p.isDark ? p.accent : p.accentDeep;
        border = p.accent;
        edge = p.isDark ? const Color(0xFF176366) : const Color(0xFFB8DEDD);
      } else if (wrong) {
        bg = p.dangerSoft;
        fg = p.isDark ? p.danger : const Color(0xFFB33A27);
        border = p.danger;
        edge = p.isDark ? const Color(0xFF1E1626) : const Color(0xFFEFB1A6);
      } else if (selected) {
        bg = p.accentSoft;
        fg = p.isDark ? p.accent : p.accentDeep;
        border = p.accent;
        edge = p.isDark ? const Color(0xFF176366) : const Color(0xFFB8DEDD);
      } else {
        bg = p.isDark ? p.surfaceStrong : Colors.white;
        fg = p.ink;
        border = Colors.transparent;
        edge = p.isDark ? const Color(0xFF0C1225) : const Color(0xFFCBD3E6);
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Opacity(
          opacity: matched ? 0.82 : 1,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: matched
                ? null
                : () => left ? _tapLeft(fact) : _tapRight(fact),
            child: AnimatedContainer(
              duration: AppMotion.fast,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border, width: 1.4),
                boxShadow: [
                  BoxShadow(
                    color: edge,
                    offset: const Offset(0, 4),
                    blurRadius: 0,
                  ),
                  if (!matched)
                    BoxShadow(
                      color: p.shadow.withValues(alpha: p.isDark ? 0.35 : 0.12),
                      offset: const Offset(0, 8),
                      blurRadius: 14,
                      spreadRadius: -6,
                    ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(
                        fontFamily: AppTheme.font,
                        fontSize: 13,
                        fontWeight: left ? FontWeight.w800 : FontWeight.w600,
                        height: 1.3,
                        color: fg,
                      ),
                    ),
                  ),
                  if (matched) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.check_circle_rounded, size: 18, color: fg),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        SubHeader(
          title: 'Matching',
          subtitle: 'Round ${_round + 1} of ${_rounds.length}',
          onBack: () => Navigator.of(context).pop(),
          trailing: [Pill(formatDuration(_clock.elapsed.inSeconds))],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Tap a term, then tap its meaning. ${_allFacts.length} of ${widget.limit} requested pairs available.',
                    textAlign: TextAlign.center,
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      height: 1.45,
                      color: p.muted,
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          for (final f in _left) tile(f, f.term, left: true),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        children: [
                          for (final f in _right)
                            tile(f, f.definition, left: false),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
