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
    this.available = 0,
    int? valid,
    this.rejected = 0,
    this.duplicates = 0,
    this.sectionsCovered = 0,
    this.sectionCount = 0,
    this.objectives = const [],
    this.reason = '',
    this.detail = '',
  }) : valid = valid ?? available;

  final ItemType type;
  final int requested;
  final int generated;

  /// Valid bank items that matched the type, topic and difficulty before
  /// de-duplication.
  final int available;

  final int valid;

  /// Candidates refused by the quality validator while building the bank.
  final int rejected;

  /// Candidates skipped as repeats or beyond the per-passage reuse cap.
  final int duplicates;

  /// Distinct source sections represented by the delivered items.
  final int sectionsCovered;

  /// Distinct source sections that contain valid items of this type.
  final int sectionCount;

  /// Focus objectives represented by the delivered items.
  final List<String> objectives;

  final String reason;
  final String detail;

  int get shortfall => requested > generated ? requested - generated : 0;
  bool get complete => generated >= requested;

  String get status =>
      complete ? 'Complete' : 'Insufficient valid source material';
}

/// Deterministic, per-type selection plan for a quiz round.
///
/// [requested] is the count requested **per type**, matching the quiz screens.
/// Each type is filled independently; a shortage in one type is never padded
/// with items from another type.
class DeckPlan {
  const DeckPlan({
    required this.byType,
    required this.reports,
    required this.requested,
    required this.seed,
  });

  final Map<ItemType, List<StudyItem>> byType;
  final List<TypeReport> reports;

  /// Total requested across all requested types.
  final int requested;
  final int seed;

  List<StudyItem> get items => [
    for (final type in ItemType.values) ...?byType[type],
  ];

  int get available =>
      reports.fold<int>(0, (sum, report) => sum + report.available);
  int get valid => reports.fold<int>(0, (sum, report) => sum + report.valid);
  int get rejected => reports.fold<int>(0, (sum, report) => sum + report.rejected);
  int get duplicates =>
      reports.fold<int>(0, (sum, report) => sum + report.duplicates);

  bool get shortfall => items.length < requested;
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

  /// Total requested across all requested types.
  final int requested;

  /// Total valid candidates that existed before de-duplication.
  final int available;
  final bool shortfall;
  final String message;
  final List<TypeReport> reports;

  int get valid => reports.isEmpty
      ? available
      : reports.fold<int>(0, (sum, report) => sum + report.valid);
  int get rejected =>
      reports.fold<int>(0, (sum, report) => sum + report.rejected);
  int get duplicates =>
      reports.fold<int>(0, (sum, report) => sum + report.duplicates);
}

class QuizDeckLoader {
  const QuizDeckLoader._();

  static const Map<String, String> _refusalNames = {
    'choices': 'too few safe wrong choices',
    'evidence': 'not clearly supported by one passage',
    'leak': 'revealed their own answer',
    'difficulty': 'did not fit the level',
    'claim': 'false statement without a provable error',
    'format': 'failed type checks',
    'ambiguous': 'had more than one defensible answer',
    'completeness': 'did not match a complete source list',
  };

  /// Builds a deterministic selection plan without touching the database.
  static DeckPlan buildDeck(
    QuestionBank bank, {
    required Set<ItemType> types,
    required int requested,
    QuestionDifficulty difficulty = QuestionDifficulty.all,
    String? topic,
    int seed = 7,
    Set<String> excludeSignatures = const {},
    Set<String> avoid = const {},
  }) {
    final quantity = requested.clamp(0, 500).toInt();
    final ordered = [
      for (final type in ItemType.values)
        if (types.contains(type)) type,
    ];
    final byType = <ItemType, List<StudyItem>>{};
    final reports = <TypeReport>[];
    final used = <String>{...avoid};
    var requestedTotal = 0;
    for (final type in ordered) {
      requestedTotal += quantity;
      final candidates = StudyGenerator.eligible(
        bank,
        types: {type},
        difficulty: difficulty,
        topic: topic,
        excludeSignatures: excludeSignatures,
      );
      final stats = <String, int>{};
      final picked = quantity == 0
          ? <StudyItem>[]
          : StudyGenerator.pick(
              bank.items,
              types: {type},
              quantity: quantity,
              difficulty: difficulty,
              topic: topic,
              excludeSignatures: excludeSignatures,
              avoid: used,
              stats: stats,
              seed: seed + type.index,
            );
      used.addAll(picked.map((item) => item.focus));
      byType[type] = picked;
      final rejected = (bank.rejections[type] ?? const <String, int>{})
          .values
          .fold<int>(0, (sum, value) => sum + value);
      final sectionsCovered = {for (final item in picked) item.topic}.length;
      final sectionCount = {
        for (final item in bank.items)
          if (item.type == type) item.topic,
      }.length;
      final objectives = {
        for (final item in picked)
          if (item.focus.trim().isNotEmpty) item.focus.split('|').first,
      }.toList()..sort();
      reports.add(
        TypeReport(
          type: type,
          requested: quantity,
          generated: picked.length,
          available: candidates.length,
          valid: candidates.length,
          rejected: rejected,
          duplicates: stats['duplicate'] ?? 0,
          sectionsCovered: sectionsCovered,
          sectionCount: sectionCount,
          objectives: objectives,
          reason: picked.length < quantity
              ? _reason(
                  type: type,
                  difficulty: difficulty,
                  requested: quantity,
                  generated: picked.length,
                  available: candidates.length,
                  rejected: rejected,
                )
              : '',
          detail: _detail(
            sectionsCovered: sectionsCovered,
            sectionCount: sectionCount,
            objectives: objectives,
            picked: picked,
            rejected: bank.rejections[type] ?? const <String, int>{},
            duplicates: stats['duplicate'] ?? 0,
          ),
        ),
      );
    }
    return DeckPlan(
      byType: byType,
      reports: reports,
      requested: requestedTotal,
      seed: seed,
    );
  }

  static Future<QuizDeckResult> load(
    AppController controller, {
    required int materialId,
    required Set<ItemType> types,
    required int requested,
    required QuestionDifficulty difficulty,
    String? topic,
    bool onlyMistakes = false,
    int? seed,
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

    final runSeed = seed ?? DateTime.now().millisecondsSinceEpoch % 100000;
    final bank = await controller.questionBank(materialId);
    if (types.length == 1 && types.contains(ItemType.flashcard)) {
      return _flashcards(
        controller,
        materialId,
        requested,
        difficulty,
        topic,
        bank: bank,
        seed: runSeed,
      );
    }

    final plan = buildDeck(
      bank,
      types: types,
      requested: requested,
      difficulty: difficulty,
      topic: topic,
      seed: runSeed,
    );
    final stored = <StudyItem>[];
    final reports = <TypeReport>[];
    for (final entry in plan.byType.entries) {
      final type = entry.key;
      final planned = plan.reports.firstWhere((report) => report.type == type);
      final saved = await controller.repo.syncItems(materialId, entry.value);
      stored.addAll(saved);
      final sectionsCovered = {for (final item in saved) item.topic}.length;
      final objectives = {
        for (final item in saved)
          if (item.focus.trim().isNotEmpty) item.focus.split('|').first,
      }.toList()..sort();
      reports.add(
        TypeReport(
          type: type,
          requested: planned.requested,
          generated: saved.length,
          available: planned.available,
          valid: planned.valid,
          rejected: planned.rejected,
          duplicates: planned.duplicates,
          sectionsCovered: sectionsCovered,
          sectionCount: planned.sectionCount,
          objectives: objectives,
          reason: saved.length < planned.requested
              ? _reason(
                  type: type,
                  difficulty: difficulty,
                  requested: planned.requested,
                  generated: saved.length,
                  available: planned.available,
                  rejected: planned.rejected,
                )
              : '',
          detail: _detail(
            sectionsCovered: sectionsCovered,
            sectionCount: planned.sectionCount,
            objectives: objectives,
            picked: saved,
            rejected: bank.rejections[type] ?? const <String, int>{},
            duplicates: planned.duplicates,
          ),
        ),
      );
    }
    if (reports.length > 1) stored.shuffle(math.Random(runSeed));
    return _result(stored, plan.requested, reports);
  }

  static String _reason({
    required ItemType type,
    required QuestionDifficulty difficulty,
    required int requested,
    required int generated,
    required int available,
    required int rejected,
  }) {
    final need = switch (type) {
      ItemType.multipleChoice =>
        'Each question needs one supported answer and three safe wrong '
            'choices of the same kind.',
      ItemType.trueFalse =>
        'Each statement must be verifiable against a definite, unhedged '
            'passage.',
      ItemType.identification => 'Each clue must point to exactly one answer.',
      ItemType.enumeration => 'Each question needs a complete, exhaustive list.',
      ItemType.flashcard => '',
    };
    final hard = difficulty == QuestionDifficulty.hard
        ? ' Hard questions also need a linking idea across two passages.'
        : '';
    final supply = available < requested
        ? ' The material only contains $available valid ${type.label.toLowerCase()} '
              'for this request.'
        : ' $available valid ${type.label.toLowerCase()} exist, but only '
              '$generated can be used without repeating a passage or fact.';
    final refused = rejected > 0
        ? ' $rejected candidate${rejected == 1 ? '' : 's'} were refused by the '
              'quality checks.'
        : '';
    return '$need$hard$supply$refused';
  }

  static String _detail({
    required int sectionsCovered,
    required int sectionCount,
    required List<String> objectives,
    required List<StudyItem> picked,
    required Map<String, int> rejected,
    required int duplicates,
  }) {
    final levels = <String>[
      for (final level in const [
        QuestionDifficulty.easy,
        QuestionDifficulty.medium,
        QuestionDifficulty.hard,
      ])
        if (picked.any(
          (item) => QuestionDifficultyService.classify(item) == level,
        ))
          '${picked.where((item) => QuestionDifficultyService.classify(item) == level).length} '
              '${level.shortLabel.toLowerCase()}',
    ];
    final refused = [
      for (final entry in rejected.entries)
        '${entry.value} ${_refusalNames[entry.key] ?? entry.key}',
      if (duplicates > 0) '$duplicates repeated a fact or passage',
    ];
    final covered = sectionCount == 0
        ? 'Sections covered: none'
        : 'Sections covered: $sectionsCovered of $sectionCount';
    final goals = objectives.isEmpty
        ? ''
        : ' Objectives: ${objectives.join(', ')}.';
    return '$covered. Levels: ${levels.isEmpty ? 'none' : levels.join(', ')}.$goals'
        '${refused.isEmpty ? '' : ' Set aside: ${refused.join('; ')}.'}';
  }

  static Future<QuizDeckResult> _flashcards(
    AppController controller,
    int materialId,
    int requested,
    QuestionDifficulty difficulty,
    String? topic, {
    required QuestionBank bank,
    required int seed,
  }) async {
    final plan = buildDeck(
      bank,
      types: const {ItemType.flashcard},
      requested: requested,
      difficulty: difficulty,
      topic: topic,
      seed: seed,
    );
    await controller.repo.syncItems(
      materialId,
      plan.byType[ItemType.flashcard] ?? const [],
    );
    final cards = await controller.repo.loadItems(
      materialId,
      type: ItemType.flashcard,
      topic: topic,
    );
    final selected = QuestionDifficultyService.select(
      items: cards,
      difficulty: difficulty,
      limit: requested,
      topic: topic,
    );
    final planned = plan.reports.first;
    final report = TypeReport(
      type: ItemType.flashcard,
      requested: requested,
      generated: selected.length,
      available: planned.available,
      valid: planned.valid,
      rejected: planned.rejected,
      duplicates: planned.duplicates,
      sectionsCovered: {for (final item in selected) item.topic}.length,
      sectionCount: planned.sectionCount,
      objectives: planned.objectives,
      reason: selected.length < requested
          ? _reason(
              type: ItemType.flashcard,
              difficulty: difficulty,
              requested: requested,
              generated: selected.length,
              available: planned.available,
              rejected: planned.rejected,
            )
          : '',
      detail: _detail(
        sectionsCovered: {for (final item in selected) item.topic}.length,
        sectionCount: planned.sectionCount,
        objectives: planned.objectives,
        picked: selected,
        rejected: bank.rejections[ItemType.flashcard] ?? const <String, int>{},
        duplicates: planned.duplicates,
      ),
    );
    return _result(selected, requested, [report]);
  }

  static QuizDeckResult _result(
    List<StudyItem> items,
    int requested,
    List<TypeReport> reports,
  ) {
    final shortfall = requested > 0 && items.length < requested;
    final gaps = [
      for (final report in reports)
        if (!report.complete)
          '${report.shortfall} ${report.type.label.toLowerCase()}',
    ];
    final available = reports.isEmpty
        ? items.length
        : reports.fold<int>(0, (sum, report) => sum + report.available);
    return QuizDeckResult(
      items: items,
      requested: requested,
      available: available,
      shortfall: shortfall,
      reports: reports,
      message: shortfall
          ? 'Requested $requested questions, but only ${items.length} could be '
                'built${gaps.isEmpty ? '' : ' (short by ${gaps.join(', ')})'}. '
                'The source material does not contain enough valid content for '
                'every requested type. Nothing was invented, substituted, or '
                'repeated to fill the gap.'
          : '',
    );
  }
}
