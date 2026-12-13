import '../data/models.dart';
import '../data/repository.dart';
import '../state/app_controller.dart';
import 'question_difficulty.dart';

class QuizDeckResult {
  const QuizDeckResult({
    required this.items,
    required this.requested,
    required this.available,
    required this.shortfall,
    required this.message,
  });

  final List<StudyItem> items;
  final int requested;
  final int available;
  final bool shortfall;
  final String message;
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
    bool allowTopUp = true,
  }) async {
    final repo = controller.repo;
    var stored = await _loadStored(
      repo,
      materialId,
      types,
      topic: topic,
      onlyMistakes: onlyMistakes,
    );
    var matching = _matching(stored, difficulty);
    String? generatorMessage;

    if (allowTopUp &&
        !onlyMistakes &&
        requested > 0 &&
        matching.length < requested) {
      final needed = requested - matching.length;
      final existing = await repo.itemSignatures(materialId);
      final outcome = await controller.generateMoreItems(
        materialId: materialId,
        types: types,
        quantity: needed,
        difficulty: difficulty,
        topic: topic,
        excludeSignatures: existing,
      );
      generatorMessage = outcome.message;
      stored = await _loadStored(
        repo,
        materialId,
        types,
        topic: topic,
        onlyMistakes: false,
      );
      matching = _matching(stored, difficulty);
    }

    final selected = QuestionDifficultyService.select(
      items: matching,
      difficulty: difficulty,
      limit: requested,
      topic: topic,
    );
    final shortfall = requested > 0 && selected.length < requested;
    final message = shortfall
        ? (onlyMistakes
              ? 'Review uses only questions you previously missed. '
                    '${selected.length} of $requested are available.'
              : (generatorMessage != null && generatorMessage.trim().isNotEmpty
                    ? generatorMessage
                    : 'Only ${selected.length} of $requested source-grounded '
                          'questions are available for this topic and level. '
                          'Nothing was invented or silently padded.'))
        : '';
    return QuizDeckResult(
      items: selected,
      requested: requested,
      available: selected.length,
      shortfall: shortfall,
      message: message,
    );
  }

  static Future<List<StudyItem>> _loadStored(
    Repository repo,
    int materialId,
    Set<ItemType> types, {
    String? topic,
    bool onlyMistakes = false,
  }) async {
    if (onlyMistakes) {
      final all = await repo.loadItems(materialId, onlyMistakes: true);
      return all.where((item) => types.contains(item.type)).toList();
    }
    final result = <StudyItem>[];
    for (final type in types) {
      result.addAll(await repo.loadItems(materialId, type: type, topic: topic));
    }
    return result;
  }

  static List<StudyItem> _matching(
    List<StudyItem> items,
    QuestionDifficulty difficulty,
  ) {
    if (difficulty == QuestionDifficulty.all) return items;
    return items
        .where((item) => QuestionDifficultyService.classify(item) == difficulty)
        .toList();
  }
}
