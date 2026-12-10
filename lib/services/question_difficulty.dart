import '../data/models.dart';

enum QuestionDifficulty { easy, medium, hard, all }

extension QuestionDifficultyLabel on QuestionDifficulty {
  String get label => switch (this) {
    QuestionDifficulty.easy => 'Easy',
    QuestionDifficulty.medium => 'Medium',
    QuestionDifficulty.hard => 'Hard',
    QuestionDifficulty.all => 'All levels',
  };
}

/// Heuristic difficulty grouping for the existing source-derived question bank.
/// It does not rewrite facts or invent harder content.
class QuestionDifficultyService {
  const QuestionDifficultyService._();

  static QuestionDifficulty classify(StudyItem item) {
    final text = '${item.prompt} ${item.answer}'.toLowerCase();
    final words = text.trim().isEmpty ? 0 : text.trim().split(RegExp(r'\s+')).length;
    final hasReasoningCue = RegExp(
      r'\b(compare|contrast|analy[sz]e|evaluate|relationship|process|'
      r'consequence|therefore|because|result|difference|explain why)\b',
    ).hasMatch(text);
    final hasComplexityCue = RegExp(r'\b(and|or|whereas|although|unless|respectively)\b').hasMatch(text);
    if (hasReasoningCue || words >= 45 || (words >= 30 && hasComplexityCue)) {
      return QuestionDifficulty.hard;
    }
    if (words >= 18 || hasComplexityCue || item.type == ItemType.multipleChoice) {
      return QuestionDifficulty.medium;
    }
    return QuestionDifficulty.easy;
  }

  static List<StudyItem> select({
    required List<StudyItem> items,
    required QuestionDifficulty difficulty,
    required int limit,
  }) {
    final selected = difficulty == QuestionDifficulty.all
        ? List<StudyItem>.from(items)
        : items.where((item) => classify(item) == difficulty).toList();
    if (limit <= 0) return selected;
    return selected.take(limit.clamp(0, 80).toInt()).toList();
  }
}
