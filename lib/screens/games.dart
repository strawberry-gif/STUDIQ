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
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Edit flashcard', style: ctx.text.titleLarge),
                const SizedBox(height: 10),
                TextFormField(
                  controller: prompt,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Front / term'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: answer,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Back / answer'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: explanation,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Explanation (optional)',
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: source,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Source excerpt (optional)',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      if (form.currentState!.validate()) {
                        Navigator.pop(ctx, true);
                      }
                    },
                    child: const Text('Save card'),
                  ),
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
    final p = context.palette;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) c.bump();
      },
      child: Scaffold(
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
                : Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.close_rounded),
                            ),
                            Expanded(
                              child: Text(
                                'Card ${_index + 1} of ${_deck.length}',
                                textAlign: TextAlign.center,
                                style: context.text.titleSmall,
                              ),
                            ),
                            IconButton(
                              tooltip: _bookmarks[_deck[_index].id] == true
                                  ? 'Remove bookmark'
                                  : 'Bookmark this card',
                              onPressed: _toggleBookmark,
                              icon: Icon(
                                _bookmarks[_deck[_index].id] == true
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                color: _bookmarks[_deck[_index].id] == true
                                    ? p.accent
                                    : p.faint,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Edit card',
                              onPressed: _editCard,
                              icon: Icon(Icons.edit_outlined, color: p.faint),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SlimProgress(value: (_index + 1) / _deck.length),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 8,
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
                        ),
                        if (_all.length < widget.limit)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              _shortfall.isEmpty
                                  ? 'Requested ${widget.limit} · ${_all.length} available at this level'
                                  : _shortfall,
                              maxLines: 3,
                              style: context.text.bodySmall?.copyWith(
                                color: context.palette.muted,
                              ),
                            ),
                          ),
                        const SizedBox(height: 20),
                        Expanded(child: _card(context)),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _mark(1),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: p.warning,
                                ),
                                child: const Text('Still learning'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                onPressed: () => _mark(2),
                                style: FilledButton.styleFrom(
                                  backgroundColor: p.success,
                                ),
                                child: const Text('I know this'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton.outlined(
                              tooltip: 'Previous card',
                              onPressed: _index == 0 ? null : () => _move(-1),
                              icon: const Icon(Icons.arrow_back_rounded),
                            ),
                            const SizedBox(width: 16),
                            Text(
                              '${_index + 1} / ${_deck.length}',
                              style: context.text.bodySmall?.copyWith(
                                color: p.muted,
                              ),
                            ),
                            const SizedBox(width: 16),
                            IconButton.outlined(
                              tooltip: 'Next card',
                              onPressed: _index >= _deck.length - 1
                                  ? null
                                  : () => _move(1),
                              icon: const Icon(Icons.arrow_forward_rounded),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context) {
    final item = _deck[_index];
    final p = context.palette;
    Widget face(String label, String text, {String? note}) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: p.surfaceStrong,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: p.border),
        boxShadow: context.softShadow,
      ),
      child: Column(
        children: [
          Align(alignment: Alignment.centerLeft, child: Pill(label)),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: label == 'TERM'
                      ? context.text.headlineSmall
                      : context.text.titleMedium,
                ),
              ),
            ),
          ),
          if (note != null)
            Text(
              note,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: context.text.bodySmall?.copyWith(color: p.muted),
            )
          else
            Text(
              'Tap to flip',
              style: context.text.bodySmall?.copyWith(color: p.faint),
            ),
        ],
      ),
    );

    final front = face('TERM', item.prompt);
    final back = face(
      'ANSWER',
      item.answer,
      note: item.source.isNotEmpty && item.source != item.answer
          ? 'From your document: ${item.source}'
          : null,
    );
    return GestureDetector(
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
    );
  }

  Widget _summary(BuildContext context) {
    final source = _onlyBookmarked
        ? _all.where((i) => _bookmarks[i.id] == true)
        : _all;
    final learning = source.where((i) => _status[i.id] != 2).length;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: ResultView(
        title: 'Deck finished',
        headline: '$_sessionKnown known',
        detail:
            '$_sessionLearning still learning  ·  ${formatDuration(_clock.elapsed.inSeconds)}',
        ratio: (_sessionKnown + _sessionLearning) == 0
            ? 0
            : _sessionKnown / (_sessionKnown + _sessionLearning),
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListView(
      children: [
        const SizedBox(height: 12),
        Center(child: Text(title, style: context.text.titleMedium)),
        const SizedBox(height: 24),
        Center(
          child: SizedBox(
            width: 190,
            height: 190,
            child: CustomPaint(
              painter: RingPainter(
                progress: ratio,
                track: p.accentSoft,
                color: ratio >= 0.7 ? p.success : p.accent,
                stroke: 14,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${(ratio * 100).round()}%',
                      style: context.text.displayMedium,
                    ),
                    Text(headline, style: context.text.bodyMedium),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            detail,
            style: context.text.bodyMedium?.copyWith(color: p.muted),
          ),
        ),
        for (final section in sections) ...[
          SectionLabel(section.$1),
          AppCard(
            padding: const EdgeInsets.all(12),
            child: Text(section.$2.join('\n'), style: context.text.bodySmall),
          ),
        ],
        if (missed.isNotEmpty) ...[
          const SectionLabel('Missed this round'),
          for (final m in missed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: const EdgeInsets.all(12),
                child: Text(m, style: context.text.bodySmall),
              ),
            ),
        ],
        const SizedBox(height: 24),
        FilledButton(onPressed: onPrimary, child: Text(primaryLabel)),
        if (secondaryLabel != null) ...[
          const SizedBox(height: 10),
          OutlinedButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
        ],
        const SizedBox(height: 10),
        TextButton(onPressed: onDone, child: const Text('Done')),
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
    return Padding(
      padding: const EdgeInsets.all(24),
      child: ResultView(
        title: modeLabel(widget.mode.key),
        headline: '$correct of $total',
        detail:
            'Accuracy ${total == 0 ? 0 : (correct * 100 / total).round()}%  ·  ${formatDuration(_clock.elapsed.inSeconds)}',
        ratio: total == 0 ? 0 : correct / total,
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
      ),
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
        if (r.objectives.isNotEmpty)
          'Objectives: ${r.objectives.join(', ')}',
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: _leave,
                icon: const Icon(Icons.close_rounded),
              ),
              Expanded(
                child: Text(
                  'Question ${_index + 1} of ${_items.length}',
                  textAlign: TextAlign.center,
                  style: context.text.titleSmall,
                ),
              ),
              Pill('Score $score'),
            ],
          ),
          const SizedBox(height: 8),
          SlimProgress(value: _index / _items.length),
          if (_reports.any((r) => !r.complete))
            Padding(
              padding: const EdgeInsets.only(top: 6),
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
              padding: const EdgeInsets.only(top: 6),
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
                color: _left <= 5 ? p.danger : p.accentDeep,
                background: _left <= 5 ? p.dangerSoft : p.accentSoft,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              children: [
                HeroCard(
                  builder: (context) => SizedBox(
                    width: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(item.prompt, style: context.text.titleMedium),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (item.type == ItemType.multipleChoice)
                  ..._mcq(context, item),
                if (item.type == ItemType.trueFalse) _trueFalse(context, item),
                if (item.type == ItemType.identification ||
                    item.type == ItemType.enumeration)
                  _ident(context, item),
                if (_answered) ...[
                  const SizedBox(height: 16),
                  _feedback(context, item),
                ],
              ],
            ),
          ),
          if (_answered)
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _next,
                child: Text(
                  _index >= _items.length - 1 ? 'Finish' : 'Next question',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Color _optionColor(BuildContext context, String option, StudyItem item) {
    final p = context.palette;
    if (!_answered) return p.surface;
    if (option == item.answer) return p.successSoft;
    if (option == _selected) return p.dangerSoft;
    return p.surface;
  }

  List<Widget> _mcq(BuildContext context, StudyItem item) {
    final p = context.palette;
    const letters = ['A', 'B', 'C', 'D', 'E'];
    return [
      for (var i = 0; i < _options.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            color: _optionColor(context, _options[i], item),
            borderColor: _answered && _options[i] == item.answer
                ? p.success
                : null,
            onTap: _answered ? null : () => _submit(_options[i]),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: p.accentSoft,
                  child: Text(
                    letters[i],
                    style: context.text.labelMedium?.copyWith(
                      color: p.accentDeep,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(_options[i], style: context.text.bodyMedium),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  Widget _trueFalse(BuildContext context, StudyItem item) {
    Widget button(String label) => Expanded(
      child: AppCard(
        color: _optionColor(context, label, item),
        onTap: _answered ? null : () => _submit(label),
        padding: const EdgeInsets.symmetric(vertical: 22),
        child: Center(child: Text(label, style: context.text.titleMedium)),
      ),
    );
    return Row(
      children: [button('True'), const SizedBox(width: 12), button('False')],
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
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                if (_input.text.trim().isEmpty) {
                  showMessage(context, 'Type an answer first.');
                  return;
                }
                _submit(_input.text);
              },
              child: const Text('Check answer'),
            ),
          ),
      ],
    );
  }

  Widget _feedback(BuildContext context, StudyItem item) {
    final p = context.palette;
    final ok = _correct;
    return AppCard(
      color: ok ? p.successSoft : p.dangerSoft,
      borderColor: ok ? p.success : p.danger,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ok ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: ok ? p.success : p.danger,
              ),
              const SizedBox(width: 8),
              Text(
                _overridden
                    ? 'Marked correct'
                    : ok
                    ? (_closeMatch ? 'Correct (close match)' : 'Correct')
                    : (_selected == null ? 'Time is up' : 'Not quite'),
                style: context.text.titleSmall,
              ),
            ],
          ),
          if (!ok || _closeMatch) ...[
            const SizedBox(height: 8),
            Text(
              item.type == ItemType.enumeration
                  ? 'Expected items:\n${AnswerMatcher.answerItems(item.answer).map((value) => '•  $value').join('\n')}'
                  : 'Answer: ${item.answer}',
              style: context.text.bodyMedium,
            ),
          ],
          if (_mistakeNote(item) case final note?) ...[
            const SizedBox(height: 8),
            Text(note, style: context.text.bodyMedium),
          ],
          const SizedBox(height: 8),
          Text(
            feedbackText(item),
            style: context.text.bodySmall?.copyWith(color: p.muted),
          ),
          if (!ok &&
              (item.type == ItemType.identification ||
                  item.type == ItemType.enumeration) &&
              _selected != null)
            TextButton(
              onPressed: _overrideCorrect,
              child: const Text('I was actually right'),
            ),
        ],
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
    return Padding(
      padding: const EdgeInsets.all(24),
      child: ResultView(
        title: 'Matching',
        headline: '$clean of $total first try',
        detail:
            'Time ${formatDuration(_clock.elapsed.inSeconds)}  ·  $_wrongAttempts wrong attempts',
        ratio: total == 0 ? 0 : clean / total,
        primaryLabel: 'Play again',
        onPrimary: () => setState(_start),
        onDone: () => Navigator.of(context).pop(),
      ),
    );
  }

  Widget _board(BuildContext context) {
    final p = context.palette;
    Widget tile(Fact fact, String text, {required bool left}) {
      final matched = _matched.contains(fact.id);
      final selected = left && _selectedLeft == fact.id;
      final wrong = !left && _flashRight == fact.id;
      Color? bg;
      Color? border;
      if (matched) {
        bg = p.successSoft;
        border = p.success;
      } else if (wrong) {
        bg = p.dangerSoft;
        border = p.danger;
      } else if (selected) {
        bg = p.accentSoft;
        border = p.accent;
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          color: bg,
          borderColor: border,
          padding: const EdgeInsets.all(12),
          onTap: matched ? null : () => left ? _tapLeft(fact) : _tapRight(fact),
          child: Text(
            text,
            style: left ? context.text.titleSmall : context.text.bodySmall,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
              Expanded(
                child: Text(
                  'Round ${_round + 1} of ${_rounds.length}',
                  textAlign: TextAlign.center,
                  style: context.text.titleSmall,
                ),
              ),
              Pill(formatDuration(_clock.elapsed.inSeconds)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Tap a term, then tap its meaning. ${_allFacts.length} of ${widget.limit} requested pairs available.',
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(color: p.muted),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: SingleChildScrollView(
              child: Row(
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
            ),
          ),
        ],
      ),
    );
  }
}
