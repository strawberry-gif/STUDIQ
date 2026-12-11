import '../data/models.dart';

enum QuestionDifficulty { easy, medium, hard, all }

extension QuestionDifficultyLabel on QuestionDifficulty {
  String get label => switch (this) {
    QuestionDifficulty.easy => 'Easy',
    QuestionDifficulty.medium => 'Medium',
    QuestionDifficulty.hard => 'Hard',
    QuestionDifficulty.all => 'Mixed difficulty',
  };
}

/// Heuristic difficulty grouping for the existing source-derived question bank.
/// It does not rewrite facts or invent harder content.
class QuestionDifficultyService {
  const QuestionDifficultyService._();

  static QuestionDifficulty classify(StudyItem item) {
    final text = '${item.prompt} ${item.answer}'.toLowerCase();

    final hardCue = RegExp(
      r'\b(apply|application|analy[sz]e|evaluate|cause|causes?|effect|'
      r'consequence|therefore|because|predict|infer|interpret|relationship|'
      r'process|procedure|sequence|steps?|solve|result|compare|difference|'
      r'contrast|why|reason)\b',
    ).hasMatch(text);
    if (hardCue) return QuestionDifficulty.hard;

    final mediumCue = RegExp(
      r'\b(explain|describe|classification|classify|categor[yi]|definition|'
      r'purpose|function|role|example|similar|distinguish|summary|understand)\b',
    ).hasMatch(text);
    if (mediumCue ||
        (item.type == ItemType.multipleChoice &&
            (text.contains('which statement') ||
                text.contains('which description') ||
                text.contains('explain')))) {
      return QuestionDifficulty.medium;
    }

    if (item.type == ItemType.identification) {
      if (item.prompt.contains('_____') ||
          item.answer.split(RegExp(r'\s+')).length <= 5) {
        return QuestionDifficulty.easy;
      }
    }
    return QuestionDifficulty.easy;
  }

  static List<StudyItem> select({
    required List<StudyItem> items,
    required QuestionDifficulty difficulty,
    required int limit,
  }) {
    final filtered = difficulty == QuestionDifficulty.all
        ? List<StudyItem>.from(items)
        : items.where((item) => classify(item) == difficulty).toList();
    if (limit <= 0) return filtered;

    final target = limit.clamp(0, 50).toInt();
    if (target == 0) return const [];

    final groups = <String, List<StudyItem>>{};
    for (final item in filtered) {
      final key = item.source.trim().isEmpty
          ? '<no-source>'
          : item.source.trim().toLowerCase();
      groups.putIfAbsent(key, () => []).add(item);
    }

    final selected = <StudyItem>[];
    var progressed = true;
    while (selected.length < target && progressed) {
      progressed = false;
      for (final group in groups.values) {
        if (selected.length >= target) break;
        if (group.isEmpty) continue;
        selected.add(group.removeAt(0));
        progressed = true;
      }
    }
    return selected;
  }
}
