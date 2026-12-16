import 'dart:async';

import 'package:flutter/material.dart';

import '../core/design.dart';
import '../data/models.dart';
import '../services/study_generator.dart';
import '../services/question_difficulty.dart';
import '../services/study_advisor.dart';
import '../services/study_preferences.dart';
import '../state/app_controller.dart';
import '../widgets/ui.dart';
import 'games.dart';

class _MaterialData {
  const _MaterialData({
    required this.summary,
    required this.material,
    required this.counts,
    required this.mistakes,
    required this.facts,
    required this.attempts,
    required this.stats,
    required this.difficultTopics,
    required this.topics,
    required this.sourceConcepts,
    required this.sourceStatements,
    required this.sourceEnumerations,
  });

  final MaterialSummary summary;
  final StudyMaterial material;
  final Map<ItemType, int> counts;
  final int mistakes;
  final List<Fact> facts;
  final List<Attempt> attempts;
  final StudyAttemptStats stats;
  final List<TopicPerformance> difficultTopics;
  final List<String> topics;
  final int sourceConcepts;
  final int sourceStatements;
  final int sourceEnumerations;
}

class MaterialScreen extends StatefulWidget {
  const MaterialScreen({super.key, required this.materialId});

  final int materialId;

  @override
  State<MaterialScreen> createState() => _MaterialScreenState();
}

class _MaterialScreenState extends State<MaterialScreen> {
  int _timer = 0;
  int _flashcardLimit = 10;
  int _matchingPairs = 10;
  final TextEditingController _flashcardCountController = TextEditingController(
    text: '10',
  );
  final TextEditingController _matchingCountController = TextEditingController(
    text: '10',
  );
  final Map<QuizMode, TextEditingController> _limitControllers = {
    QuizMode.multipleChoice: TextEditingController(text: '10'),
    QuizMode.trueFalse: TextEditingController(text: '10'),
    QuizMode.identification: TextEditingController(text: '10'),
    QuizMode.enumeration: TextEditingController(text: '10'),
    QuizMode.mixed: TextEditingController(text: '10'),
    QuizMode.review: TextEditingController(text: '10'),
  };
  QuestionDifficulty _flashcardDifficulty = QuestionDifficulty.all;
  final Map<QuizMode, int> _limits = {
    QuizMode.multipleChoice: 10,
    QuizMode.trueFalse: 10,
    QuizMode.identification: 10,
    QuizMode.enumeration: 10,
    QuizMode.mixed: 10,
    QuizMode.review: 10,
  };
  final Map<QuizMode, QuestionDifficulty> _difficulties = {
    QuizMode.multipleChoice: QuestionDifficulty.all,
    QuizMode.trueFalse: QuestionDifficulty.all,
    QuizMode.identification: QuestionDifficulty.all,
    QuizMode.enumeration: QuestionDifficulty.all,
    QuizMode.mixed: QuestionDifficulty.all,
    QuizMode.review: QuestionDifficulty.all,
  };
  List<String> _topics = [];
  String _topic = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _restoreQuizOptions();
  }

  static int _maxFor(QuizMode mode) => switch (mode) {
    QuizMode.review => 200,
    _ => 50,
  };

  Future<void> _restoreQuizOptions() async {
    final settings = await AppScope.read(context).repo.loadSettings();
    if (!mounted) return;
    int readCount(String key, int fallback, int min, int max) {
      final n = int.tryParse(settings[key] ?? '');
      return n == null ? fallback : n.clamp(min, max);
    }

    QuestionDifficulty readDifficulty(String key) =>
        QuestionDifficulty.values.firstWhere(
          (v) => v.name == settings[key],
          orElse: () => QuestionDifficulty.all,
        );
    setState(() {
      _flashcardLimit = readCount(
        'quiz_flashcard_limit',
        _flashcardLimit,
        1,
        200,
      );
      _matchingPairs = readCount('quiz_matching_pairs', _matchingPairs, 4, 100);
      _flashcardCountController.text = '$_flashcardLimit';
      _matchingCountController.text = '$_matchingPairs';
      _flashcardDifficulty = readDifficulty('quiz_flashcard_difficulty');
      _timer = int.tryParse(settings['quiz_timer_seconds'] ?? '') ?? _timer;
      _topic = settings['quiz_topic_${widget.materialId}'] ?? '';
      for (final mode in QuizMode.values) {
        _limits[mode] = readCount(
          'quiz_limit_${mode.key}',
          _limits[mode] ?? 10,
          1,
          _maxFor(mode),
        );
        _limitControllers[mode]?.text = '${_limits[mode]}';
        _difficulties[mode] = readDifficulty('quiz_difficulty_${mode.key}');
      }
    });
  }

  Future<void> _saveQuizOption(String key, String value) =>
      AppScope.read(context).repo.saveSetting(key, value);

  @override
  void dispose() {
    _flashcardCountController.dispose();
    _matchingCountController.dispose();
    for (final controller in _limitControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<_MaterialData?> _load(AppController c) async {
    final summary = await c.repo.summaryFor(widget.materialId);
    final material = await c.repo.getMaterial(widget.materialId);
    if (summary == null || material == null) return null;
    final analysis = await c.analysisFor(widget.materialId, material.text);
    final facts = await c.repo.loadFacts(widget.materialId);
    final topics = <String>[];
    final seen = <String>{};
    for (final heading in [
      ...analysis.headings,
      ...facts.map((fact) => fact.heading),
    ]) {
      final value = heading.trim();
      if (value.isEmpty || !seen.add(value.toLowerCase())) continue;
      topics.add(value);
    }
    _topics = topics;
    if (_topic.isNotEmpty &&
        !topics.any((topic) => topic.toLowerCase() == _topic.toLowerCase())) {
      _topic = '';
    }
    return _MaterialData(
      summary: summary,
      material: material,
      counts: await c.repo.typeCounts(widget.materialId),
      mistakes: await c.repo.mistakeCount(widget.materialId),
      facts: facts,
      attempts: await c.repo.recentAttempts(widget.materialId, limit: 8),
      stats: await c.repo.attemptStats(materialId: widget.materialId),
      difficultTopics: await c.repo.difficultTopics(widget.materialId),
      topics: topics,
      sourceConcepts: analysis.concepts.length,
      sourceStatements: analysis.statements.length,
      sourceEnumerations: analysis.enumerations.length,
    );
  }

  void _open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  Future<void> _menu(String action, _MaterialData data) async {
    final c = AppScope.read(context);
    switch (action) {
      case 'rename':
        final title = await promptText(
          context,
          title: 'Rename material',
          initial: data.summary.title,
        );
        if (title != null && title.isNotEmpty) {
          await c.renameMaterial(widget.materialId, title);
        }
      case 'regen':
        final ok = await confirmAction(
          context,
          title: 'Regenerate activities?',
          message: 'STUDIQ will rebuild the questions from the saved text. Your progress for this material will be reset.',
          confirmLabel: 'Regenerate',
        );
        if (!ok) return;
        setState(() => _busy = true);
        final result = await c.regenerate(widget.materialId);
        if (!mounted) return;
        setState(() => _busy = false);
        showMessage(
          context,
          result == null
              ? 'No reliable questions could be generated.'
              : 'Rebuilt ${result.items} activities.',
        );
      case 'reset':
        final ok = await confirmAction(
          context,
          title: 'Reset progress?',
          message: 'Known cards, mistakes and past scores for this material will be cleared.',
          confirmLabel: 'Reset',
          destructive: true,
        );
        if (ok) await c.resetProgress(widget.materialId);
      case 'delete':
        final ok = await confirmAction(
          context,
          title: 'Delete this material?',
          message: 'The extracted text, activities and progress will be removed from this device.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (!ok) return;
        await c.deleteMaterial(widget.materialId);
        if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _editStudyMethods() async {
    final controller = AppScope.read(context);
    final selected = {...controller.studyPreferences.enabled};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final method in StudyMethod.values)
                  SwitchListTile(
                    title: Text(method.label),
                    value: selected.contains(method),
                    onChanged: selected.length == 1 && selected.contains(method)
                        ? null
                        : (on) {
                            setSheet(() {
                              on
                                  ? selected.add(method)
                                  : selected.remove(method);
                            });
                            unawaited(
                              controller.setStudyMethods({...selected}),
                            );
                          },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Loader<_MaterialData?>(
            load: () => _load(c),
            builder: (context, data) {
              if (data == null) {
                return Center(
                  child: EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Material not found',
                    message: 'It may have been deleted.',
                    actionLabel: 'Go back',
                    onAction: () => Navigator.of(context).pop(),
                  ),
                );
              }
              return _body(context, data);
            },
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, _MaterialData data) {
    final p = context.palette;
    final s = data.summary;

    final safeTopic =
        _topics.any((topic) => topic.toLowerCase() == _topic.toLowerCase())
        ? _topic
        : '';
    final matchable = matchableFacts(data.facts).length;
    final mcq = data.counts[ItemType.multipleChoice] ?? 0;
    final tf = data.counts[ItemType.trueFalse] ?? 0;
    final ident = data.counts[ItemType.identification] ?? 0;
    final enumeration = data.counts[ItemType.enumeration] ?? 0;
    final cards = data.counts[ItemType.flashcard] ?? 0;

    final prefs = AppScope.of(context).studyPreferences;
    final mixedCount =
        (prefs.has(StudyMethod.multipleChoice) ? mcq : 0) +
        (prefs.has(StudyMethod.trueFalse) ? tf : 0) +
        (prefs.has(StudyMethod.identification) ? ident : 0) +
        (prefs.has(StudyMethod.enumeration) ? enumeration : 0);

    final advice = StudyAdvice.from(
      answered: s.answered,
      accuracy: s.accuracy,
      mistakes: data.mistakes,
      preferences: prefs,
    );

    Widget mode({
      required IconData icon,
      required String title,
      required String detail,
      required bool enabled,
      required VoidCallback onTap,
      Color? tint,
    }) {
      return AppCard(
        onTap: enabled ? onTap : null,
        color: enabled ? null : p.surfaceMuted,
        padding: const EdgeInsets.all(14),
        child: Opacity(
          opacity: enabled ? 1 : 0.55,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: tint ?? p.accent),
              const SizedBox(height: 10),
              Text(title, style: context.text.titleSmall),
              const SizedBox(height: 2),
              Text(
                detail,
                style: context.text.bodySmall?.copyWith(color: p.muted),
              ),
            ],
          ),
        ),
      );
    }

    final modes = <Widget>[
      if (prefs.has(StudyMethod.flashcards))
        mode(
          icon: Icons.style_rounded,
          title: 'Flashcards',
          detail: cards == 0 ? 'No cards' : '$cards cards',
          enabled: cards > 0,
          onTap: () => _open(
            FlashcardScreen(
              materialId: widget.materialId,
              limit: _flashcardLimit,
              difficulty: _flashcardDifficulty,
              topic: _topic.isEmpty ? null : _topic,
            ),
          ),
        ),
      if (prefs.has(StudyMethod.multipleChoice))
        mode(
          icon: Icons.checklist_rounded,
          title: 'Multiple choice',
          detail: mcq == 0
              ? (data.sourceConcepts > 0
                    ? 'Build ${data.sourceConcepts} source options'
                    : 'Needs more terms')
              : '$mcq questions',
          enabled: mcq > 0 || data.sourceConcepts >= 4,
          onTap: () => _startQuiz(QuizMode.multipleChoice),
        ),
      if (prefs.has(StudyMethod.trueFalse))
        mode(
          icon: Icons.rule_rounded,
          title: 'True or False',
          detail: tf == 0
              ? (data.sourceStatements > 0 || data.sourceConcepts > 1
                    ? 'Build from source statements'
                    : 'No statements')
              : '$tf statements',
          enabled:
              tf > 0 || data.sourceStatements > 0 || data.sourceConcepts > 1,
          onTap: () => _startQuiz(QuizMode.trueFalse),
        ),
      if (prefs.has(StudyMethod.identification))
        mode(
          icon: Icons.edit_note_rounded,
          title: 'Identification',
          detail: ident == 0
              ? (data.sourceConcepts > 0
                    ? 'Build from source terms'
                    : 'No prompts')
              : '$ident prompts',
          enabled: ident > 0 || data.sourceConcepts > 0,
          onTap: () => _startQuiz(QuizMode.identification),
        ),
      if (prefs.has(StudyMethod.enumeration))
        mode(
          icon: Icons.format_list_numbered_rounded,
          title: 'Enumeration',
          detail: enumeration == 0 && data.sourceEnumerations == 0
              ? 'Needs a source list'
              : enumeration > 0
              ? '$enumeration lists'
              : '${data.sourceEnumerations} source lists',
          enabled: enumeration > 0 || data.sourceEnumerations > 0,
          onTap: () => _startQuiz(QuizMode.enumeration),
        ),
      if (prefs.has(StudyMethod.matching))
        mode(
          icon: Icons.extension_rounded,
          title: 'Matching',
          detail: matchable < 4 ? 'Needs 4+ terms' : '$matchable pairs',
          enabled: matchable >= 4,
          onTap: () => _open(
            MatchingScreen(
              materialId: widget.materialId,
              facts: data.facts,
              limit: _matchingPairs,
              topic: _topic.isEmpty ? null : _topic,
            ),
          ),
        ),
      if (prefs.has(StudyMethod.mixed))
        mode(
          icon: Icons.shuffle_rounded,
          title: 'Mixed questions',
          detail: mixedCount > 0
              ? '$mixedCount available'
              : data.sourceConcepts > 0
              ? 'Built on demand from source'
              : 'Enable a question type',
          enabled:
              mixedCount > 0 ||
              data.sourceConcepts > 0 ||
              data.sourceEnumerations > 0,
          onTap: () => _startQuiz(QuizMode.mixed),
        ),
      if (prefs.has(StudyMethod.review))
        mode(
          icon: Icons.replay_rounded,
          title: 'Review mistakes',
          detail: data.mistakes == 0
              ? 'Nothing to review'
              : '${data.mistakes} to retry',
          enabled: data.mistakes > 0,
          tint: p.danger,
          onTap: () => _startQuiz(QuizMode.review),
        ),
    ];

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const Spacer(),
                PopupMenuButton<String>(
                  onSelected: (v) => _menu(v, data),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Rename')),
                    PopupMenuItem(
                      value: 'regen',
                      child: Text('Regenerate activities'),
                    ),
                    PopupMenuItem(
                      value: 'reset',
                      child: Text('Reset progress'),
                    ),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
            Text(s.title, style: context.text.headlineMedium),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                Pill(s.fileType.toUpperCase()),
                if (data.material.pageCount > 0)
                  Pill('${data.material.pageCount} pages'),
                Pill('${s.factCount} key items'),
              ],
            ),
            const SizedBox(height: 18),
            AppCard(
              child: Row(
                children: [
                  _Stat(label: 'Known', value: '${(s.mastery * 100).round()}%'),
                  _Stat(
                    label: 'Accuracy',
                    value: s.answered == 0
                        ? '--'
                        : '${(s.accuracy * 100).round()}%',
                  ),
                  _Stat(label: 'Answered', value: '${s.answered}'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            HeroCard(
              builder: (context) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Caption('Suggested next step'),
                  const SizedBox(height: 6),
                  Text(advice.message, style: context.text.titleSmall),
                  if (advice.method == StudyMethod.review) ...[
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () => _startQuiz(QuizMode.review),
                      child: const Text('Review mistakes'),
                    ),
                  ],
                ],
              ),
            ),
            const SectionLabel('Choose a mode'),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _editStudyMethods,
                icon: const Icon(Icons.tune_rounded),
                label: Text(
                  prefs.chosen
                      ? 'Edit study methods'
                      : 'Choose your study methods',
                ),
              ),
            ),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                mainAxisExtent: 152,
              ),
              itemCount: modes.length,
              itemBuilder: (context, index) => modes[index],
            ),
            const SectionLabel('Options'),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Caption('Session setup'),
                  if (_topics.length > 1) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      key: ValueKey(
                        'focus_topic_${safeTopic}_${_topics.length}',
                      ),
                      isExpanded: true,
                      initialValue: safeTopic,
                      decoration: const InputDecoration(
                        labelText: 'Focus topic',
                        helperText: 'Coverage is balanced across topics unless you choose one.',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('All topics (balanced)'),
                        ),
                        for (final topic in _topics)
                          DropdownMenuItem(value: topic, child: Text(topic)),
                      ],
                      onChanged: (value) {
                        setState(() => _topic = value ?? '');
                        unawaited(
                          _saveQuizOption(
                            'quiz_topic_${widget.materialId}',
                            _topic,
                          ),
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Caption('Question quantity and difficulty per type'),
                  const SizedBox(height: 8),
                  if (prefs.has(StudyMethod.flashcards)) ...[
                    Text('Flashcards / Q&A', style: context.text.titleSmall),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _flashcardCountController,
                            keyboardType: TextInputType.number,
                            autovalidateMode:
                                AutovalidateMode.onUserInteraction,
                            decoration: const InputDecoration(
                              labelText: 'Cards (1–200)',
                              isDense: true,
                            ),
                            onChanged: (value) {
                              final n = int.tryParse(value);
                              if (n != null && n >= 1 && n <= 200) {
                                setState(() => _flashcardLimit = n);
                                unawaited(
                                  _saveQuizOption('quiz_flashcard_limit', '$n'),
                                );
                              }
                            },
                            validator: (value) {
                              final n = int.tryParse(value ?? '');
                              return n == null || n < 1 || n > 200
                                  ? 'Enter 1–200'
                                  : null;
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<QuestionDifficulty>(
                            isExpanded: true,
                            initialValue: _flashcardDifficulty,
                            decoration: const InputDecoration(
                              labelText: 'Level',
                              isDense: true,
                            ),
                            items: QuestionDifficulty.values
                                .map(
                                  (v) => DropdownMenuItem(
                                    value: v,
                                    child: Text(v.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _flashcardDifficulty = v);
                                unawaited(
                                  _saveQuizOption(
                                    'quiz_flashcard_difficulty',
                                    v.name,
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (prefs.has(StudyMethod.matching)) ...[
                    Text('Matching Type', style: context.text.titleSmall),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _matchingCountController,
                      keyboardType: TextInputType.number,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      decoration: const InputDecoration(
                        labelText: 'Pairs (4–100)',
                        isDense: true,
                      ),
                      onChanged: (value) {
                        final n = int.tryParse(value);
                        if (n != null && n >= 4 && n <= 100) {
                          setState(() => _matchingPairs = n);
                          unawaited(
                            _saveQuizOption('quiz_matching_pairs', '$n'),
                          );
                        }
                      },
                      validator: (value) {
                        final n = int.tryParse(value ?? '');
                        return n == null || n < 4 || n > 100
                            ? 'Enter 4–100'
                            : null;
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  for (final entry in [
                    if (prefs.has(StudyMethod.multipleChoice))
                      (QuizMode.multipleChoice, 'Multiple Choice'),
                    if (prefs.has(StudyMethod.identification))
                      (QuizMode.identification, 'Identification'),
                    if (prefs.has(StudyMethod.enumeration))
                      (QuizMode.enumeration, 'Enumeration'),
                    if (prefs.has(StudyMethod.trueFalse))
                      (QuizMode.trueFalse, 'True or False'),
                    if (prefs.has(StudyMethod.mixed))
                      (QuizMode.mixed, 'Mixed Questions'),
                    if (prefs.has(StudyMethod.review))
                      (QuizMode.review, 'Review mistakes'),
                  ]) ...[
                    Text(entry.$2, style: context.text.titleSmall),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _limitControllers[entry.$1],
                            keyboardType: TextInputType.number,
                            autovalidateMode:
                                AutovalidateMode.onUserInteraction,
                            decoration: InputDecoration(
                              labelText: entry.$1 == QuizMode.mixed
                                  ? 'Per type (1–50)'
                                  : 'Questions (1–${_maxFor(entry.$1)})',
                              isDense: true,
                            ),
                            onChanged: (value) {
                              final n = int.tryParse(value);
                              if (n != null &&
                                  n >= 1 &&
                                  n <= _maxFor(entry.$1)) {
                                setState(() => _limits[entry.$1] = n);
                                unawaited(
                                  _saveQuizOption(
                                    'quiz_limit_${entry.$1.key}',
                                    '$n',
                                  ),
                                );
                              }
                            },
                            validator: (value) {
                              final n = int.tryParse(value ?? '');
                              return n == null || n < 1 || n > _maxFor(entry.$1)
                                  ? 'Enter 1–${_maxFor(entry.$1)}'
                                  : null;
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<QuestionDifficulty>(
                            isExpanded: true,
                            initialValue: _difficulties[entry.$1],
                            decoration: const InputDecoration(
                              labelText: 'Level',
                              isDense: true,
                            ),
                            items: QuestionDifficulty.values
                                .map(
                                  (v) => DropdownMenuItem(
                                    value: v,
                                    child: Text(v.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _difficulties[entry.$1] = v);
                                unawaited(
                                  _saveQuizOption(
                                    'quiz_difficulty_${entry.$1.key}',
                                    v.name,
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    'Levels follow Bloom’s taxonomy and change how each question is built. '
                    'If the source cannot support the full quantity, STUDIQ says so '
                    'instead of inventing facts or silently reducing the count.',
                    style: context.text.bodySmall?.copyWith(color: p.muted),
                  ),
                  const SizedBox(height: 14),
                  const Caption('Time per question'),
                  const SizedBox(height: 8),
                  PillSegments<int>(
                    options: const [
                      PillOption(0, 'Off'),
                      PillOption(15, '15s'),
                      PillOption(30, '30s'),
                      PillOption(60, '60s'),
                    ],
                    selected: _timer,
                    onChanged: (v) {
                      setState(() => _timer = v);
                      unawaited(_saveQuizOption('quiz_timer_seconds', '$v'));
                    },
                  ),
                ],
              ),
            ),
            const SectionLabel('Study statistics'),
            AppCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      _Stat(
                        label: 'Game rounds',
                        value: '${data.stats.attempts}',
                      ),
                      _Stat(
                        label: 'Accuracy',
                        value: data.stats.questions == 0
                            ? '--'
                            : '${(data.stats.accuracy * 100).round()}%',
                      ),
                      _Stat(label: 'Correct', value: '${data.stats.correct}'),
                      _Stat(
                        label: 'Incorrect',
                        value: '${data.stats.incorrect}',
                      ),
                    ],
                  ),
                  if (data.stats.lastAt != null) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Last round ${relativeDay(data.stats.lastAt!)}  ·  '
                        '${data.stats.questions} results recorded',
                        style: context.text.bodySmall?.copyWith(color: p.muted),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (data.difficultTopics.isNotEmpty) ...[
              const SizedBox(height: 10),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Most difficult topics',
                      style: context.text.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Ranked by recorded wrong answers. Topic labels come '
                      'from the document.',
                      style: context.text.bodySmall?.copyWith(color: p.muted),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < data.difficultTopics.length; i++) ...[
                      if (i > 0) const Divider(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              data.difficultTopics[i].topic,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodyMedium,
                            ),
                          ),
                          Text(
                            '${data.difficultTopics[i].wrong} wrong',
                            style: context.text.bodySmall?.copyWith(
                              color: p.warning,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (data.attempts.isNotEmpty) ...[
              const SectionLabel('Recent rounds'),
              for (final a in data.attempts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            modeLabel(a.mode),
                            style: context.text.titleSmall,
                          ),
                        ),
                        Text(
                          '${a.correct}/${a.total}  ·  ${(a.accuracy * 100).round()}%',
                          style: context.text.bodyMedium,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          relativeDay(a.createdAt),
                          style: context.text.bodySmall?.copyWith(
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            const SectionLabel('Inside this material'),
            _KeyTerms(facts: data.facts),
            const SizedBox(height: 10),
            _Outline(text: data.material.text),
            const SizedBox(height: 10),
            _TextPreview(text: data.material.text),
          ],
        ),
        if (_busy)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black26,
              child: const Center(child: CircularProgressIndicator()),
            ),
          ),
      ],
    );
  }

  void _startQuiz(QuizMode mode) {
    _open(
      QuizScreen(
        materialId: widget.materialId,
        mode: mode,
        limit: _limits[mode] ?? 10,
        timerSeconds: _timer,
        difficulty: _difficulties[mode] ?? QuestionDifficulty.all,
        topic: _topic.isEmpty ? null : _topic,
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: context.text.headlineSmall),
          const SizedBox(height: 2),
          Text(
            label,
            style: context.text.bodySmall?.copyWith(
              color: context.palette.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _KeyTerms extends StatefulWidget {
  const _KeyTerms({required this.facts});

  final List<Fact> facts;

  @override
  State<_KeyTerms> createState() => _KeyTermsState();
}

class _KeyTermsState extends State<_KeyTerms> {
  int _shown = 30;

  @override
  Widget build(BuildContext context) {
    final terms = widget.facts.where((f) => f.kind != 'statement').toList();
    final p = context.palette;
    return AppCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(
          'Key terms (${terms.length})',
          style: context.text.titleSmall,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (terms.isEmpty)
            Text('No terms were found.', style: context.text.bodySmall),
          for (final f in terms.take(_shown))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(f.term, style: context.text.titleSmall),
                  Text(
                    f.definition,
                    style: context.text.bodySmall?.copyWith(color: p.muted),
                  ),
                ],
              ),
            ),
          if (terms.length > _shown)
            TextButton(
              onPressed: () => setState(() => _shown += 30),
              child: const Text('Show more'),
            ),
        ],
      ),
    );
  }
}

class _Outline extends StatelessWidget {
  const _Outline({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final headings = StudyGenerator.outline(text);
    return AppCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(
          'Headings (${headings.length})',
          style: context.text.titleSmall,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (headings.isEmpty)
            Text('No headings were detected.', style: context.text.bodySmall),
          for (final h in headings.take(80))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('•  $h', style: context.text.bodyMedium),
            ),
        ],
      ),
    );
  }
}

class _TextPreview extends StatelessWidget {
  const _TextPreview({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    const limit = 6000;
    final shown = text.length > limit ? text.substring(0, limit) : text;
    return AppCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text('Extracted text', style: context.text.titleSmall),
        subtitle: Text(
          '${text.length} characters saved on this device',
          style: context.text.bodySmall,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            shown.replaceAll(RegExp(r'^# ', multiLine: true), ''),
            style: context.text.bodySmall,
          ),
          if (text.length > limit)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Showing the first $limit characters.',
                style: context.text.bodySmall?.copyWith(
                  color: context.palette.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
