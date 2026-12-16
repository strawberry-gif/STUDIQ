import 'dart:math' as math;

import '../data/models.dart';
import '../state/app_controller.dart';
import 'question_difficulty.dart';
import 'study_generator.dart';

class TypeReport {
  const TypeReport({
    required this.type,
    required this.requested,
    required this.generated,
    this.reason = '',
    this.detail = '',
  });

  final String reason;
  final String detail;

  final ItemType type;
  final int requested;
  final int generated;

  bool get complete => generated >= requested;

  String get status =>
      complete ? 'Complete' : 'Insufficient valid source material';
}

class QuizDeckResult {
  const QuizDeckResult({
    required this.items,
    required this.requested,
    required this.available,
    required this.shortfall,
    required this.message,
    this.reports = const [],
  });

  final List<StudyItem> items;
  final int requested;
  final int available;
  final bool shortfall;
  final String message;
  final List<TypeReport> reports;
}

class QuizDeckLoader {
  const QuizDeckLoader._();

  static Future<QuizDeckResult> load(
    AppController controller, {
    required int materialId,
    required Set<ItemType> types,
    required int requested,
    required QuestionDifficulty difficulty,
    String? topic,
    bool onlyMistakes = false,
  }) async {
    if (onlyMistakes) {
      final missed = await controller.repo.loadItems(
        materialId,
        onlyMistakes: true,
      );
      final selected = QuestionDifficultyService.select(
        items: missed.where((item) => types.contains(item.type)).toList(),
        difficulty: difficulty,
        limit: requested,
        topic: topic,
      );
      return _result(selected, requested, const []);
    }
    if (types.contains(ItemType.flashcard)) {
      return _flashcards(controller, materialId, requested, difficulty, topic);
    }

    final bank = await controller.questionBank(materialId);
    final seed = DateTime.now().millisecondsSinceEpoch % 100000;
    final stored = <StudyItem>[];
    final reports = <TypeReport>[];
    final used = <String>{};
    for (final type in types) {
      final stats = <String, int>{};
      final items = StudyGenerator.pick(
        bank.items,
        types: {type},
        quantity: requested,
        difficulty: difficulty,
        topic: topic,
        avoid: used,
        stats: stats,
        seed: seed + type.index,
      );
      used.addAll(items.map((item) => item.focus));
      final saved = await controller.repo.syncItems(materialId, items);
      stored.addAll(saved);
      reports.add(
        TypeReport(
          type: type,
          requested: requested,
          generated: saved.length,
          reason: saved.length < requested
              ? _reason(bank, type, difficulty, topic, saved.length)
              : '',
          detail: _detail(bank, type, saved, stats),
        ),
      );
    }
    if (types.length > 1) stored.shuffle(math.Random(seed));
    return _result(stored, requested * types.length, reports);
  }

  static String _detail(
    QuestionBank bank,
    ItemType type,
    List<StudyItem> saved,
    Map<String, int> stats,
  ) {
    if (saved.isEmpty) return '';
    final topics = {for (final i in bank.items) i.topic};
    final used = {for (final i in saved) i.topic};
    final levels = <String>[
      for (final level in const ['easy', 'medium', 'hard'])
        if (saved.any((i) => i.difficulty == level))
          '${saved.where((i) => i.difficulty == level).length} $level',
    ];
    const names = {
      'choices': 'too few safe wrong choices',
      'evidence': 'not clearly supported by one passage',
      'leak': 'revealed their own answer',
      'difficulty': 'did not fit the level',
      'claim': 'false statement without a provable error',
      'format': 'failed type checks',
    };
    final refused = [
      for (final e in (bank.rejections[type] ?? const <String, int>{}).entries)
        '${e.value} ${names[e.key] ?? e.key}',
      if ((stats['duplicate'] ?? 0) > 0)
        '${stats['duplicate']} repeated a fact',
    ];
    return 'Sections covered: ${used.length} of ${topics.length}. Levels: ${levels.join(', ')}.'
        '${refused.isEmpty ? '' : ' Set aside: ${refused.join('; ')}.'}';
  }

  static String _reason(
    QuestionBank bank,
    ItemType type,
    QuestionDifficulty difficulty,
    String? topic,
    int generated,
  ) {
    final wanted = topic?.trim().toLowerCase() ?? '';
    final candidates = bank.items
        .where(
          (item) =>
              item.type == type &&
              (wanted.isEmpty || item.topic.toLowerCase() == wanted) &&
              (difficulty == QuestionDifficulty.all ||
                  item.difficulty == difficulty.name),
        )
        .length;
    final need = switch (type) {
      ItemType.multipleChoice => 'Each question needs one supported answer and three wrong choices of the same kind.',
      ItemType.trueFalse => 'Each statement must be verifiable against a definite, unhedged passage.',
      ItemType.identification => 'Each clue must point to exactly one answer.',
      ItemType.enumeration => 'Each question needs a complete list.',
      ItemType.flashcard => '',
    };
    final hard = difficulty == QuestionDifficulty.hard
        ? ' Hard also needs a linking idea across two passages.'
        : '';
    final refused = type == ItemType.multipleChoice
        ? (bank.rejections[type] ?? const {})['choices'] ?? 0
        : 0;
    final unsafe = refused > 0
        ? ' $refused ideas were skipped for lack of three safe wrong choices.'
        : '';
    final repeats = candidates > generated
        ? ' ${candidates - generated} more repeated a fact already used.'
        : '';
    return '$need$hard$repeats$unsafe';
  }

  static Future<QuizDeckResult> _flashcards(
    AppController controller,
    int materialId,
    int requested,
    QuestionDifficulty difficulty,
    String? topic,
  ) async {
    Future<List<StudyItem>> stored() => controller.repo.loadItems(
      materialId,
      type: ItemType.flashcard,
      topic: topic,
    );
    var cards = await stored();
    final matching = QuestionDifficultyService.select(
      items: cards,
      difficulty: difficulty,
      limit: 0,
    );
    if (matching.length < requested) {
      final used = {
        for (final card in cards) '${card.difficulty}|${card.source}',
      };
      final bank = await controller.questionBank(materialId);
      final extra = StudyGenerator.pick(
        [
          for (final item in bank.items)
            if (!used.contains('${item.difficulty}|${item.source}')) item,
        ],
        types: const {ItemType.flashcard},
        quantity: requested - matching.length,
        difficulty: difficulty,
        topic: topic,
      );
      await controller.repo.insertItems(materialId, extra);
      cards = await stored();
    }
    final selected = QuestionDifficultyService.select(
      items: cards,
      difficulty: difficulty,
      limit: requested,
      topic: topic,
    );
    return _result(selected, requested, const []);
  }

  static QuizDeckResult _result(
    List<StudyItem> items,
    int requested,
    List<TypeReport> reports,
  ) {
    final shortfall = requested > 0 && items.length < requested;
    return QuizDeckResult(
      items: items,
      requested: requested,
      available: items.length,
      shortfall: shortfall,
      reports: reports,
      message: shortfall
          ? 'Requested $requested, available ${items.length}. The source material does not contain enough valid content. Nothing was invented or repeated.'
          : '',
    );
  }
}
