import '../data/models.dart';
import 'answer_matcher.dart';

class QuestionQualityValidator {
  const QuestionQualityValidator._();

  static String normalize(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');

  static bool isGrounded(StudyItem item) {
    if (item.prompt.trim().length < 8) return false;
    if (item.answer.trim().length < 2) return false;
    if (item.source.trim().length < 8) return false;
    return item.explanation.trim().isNotEmpty;
  }

  static bool validateIdentification(StudyItem item) {
    if (item.type != ItemType.identification) return false;
    if (!isGrounded(item)) return false;
    if (normalize(item.answer).length < 3) return false;
    if (RegExp(
      r'^(true|false|yes|no|it|this|that|one)$',
      caseSensitive: false,
    ).hasMatch(item.answer.trim())) {
      return false;
    }
    if (item.prompt.contains('_____')) return true;
    if (item.prompt.split(RegExp(r'\s+')).length <= 12) return true;
    final lead = item.prompt.toLowerCase();
    return lead.startsWith('identify') ||
        lead.startsWith('answer from the source') ||
        lead.startsWith('apply the source') ||
        lead.startsWith('use evidence from the source');
  }

  static bool validateMcq(StudyItem item) {
    if (item.type != ItemType.multipleChoice) return false;
    if (!isGrounded(item) || item.options.length != 4) return false;
    final correct = normalize(item.answer);
    if (correct.isEmpty) return false;
    final choices = item.options
        .map(normalize)
        .where((v) => v.isNotEmpty)
        .toList();
    if (choices.toSet().length != 4) return false;
    if (choices.where((v) => v == correct).length != 1) return false;

    final distractors = choices.where((v) => v != correct);
    for (final distractor in distractors) {
      if (distractor == correct ||
          distractor.contains(correct) ||
          correct.contains(distractor)) {
        return false;
      }
      if (distractor.length < 3) return false;
    }
    return true;
  }

  static bool validateTrueFalse(StudyItem item) {
    if (item.type != ItemType.trueFalse) return false;
    if (!isGrounded(item)) return false;
    final answer = item.answer.trim().toLowerCase();
    if (answer != 'true' && answer != 'false') return false;
    if (answer == 'false') {
      final correction = normalize(item.explanation);
      return correction.contains('false') &&
          (correction.contains('document') ||
              correction.contains('source') ||
              correction.contains('passage'));
    }
    return true;
  }

  static bool validateEnumeration(StudyItem item) {
    if (item.type != ItemType.enumeration) return false;
    if (!isGrounded(item)) return false;
    final expected = AnswerMatcher.answerItems(item.answer);
    if (expected.length < 2) return false;
    if (expected.any((value) => normalize(value).length < 2)) return false;
    final unique = expected.map(normalize).toSet();
    if (unique.length != expected.length) return false;
    return item.prompt.split(RegExp(r'\s+')).length >= 4;
  }

  static bool validateFlashcard(StudyItem item) {
    if (item.type != ItemType.flashcard) return false;
    if (!isGrounded(item)) return false;
    if (item.prompt.trim().length < 3 || item.answer.trim().length < 4) {
      return false;
    }
    return !normalize(item.prompt).startsWith(normalize(item.answer));
  }

  static bool validate(StudyItem item) => switch (item.type) {
    ItemType.multipleChoice => validateMcq(item),
    ItemType.trueFalse => validateTrueFalse(item),
    ItemType.identification => validateIdentification(item),
    ItemType.flashcard => validateFlashcard(item),
    ItemType.enumeration => validateEnumeration(item),
  };

  static List<StudyItem> validateItems(List<StudyItem> items) {
    final result = <StudyItem>[];
    final seen = <String>{};
    for (final item in items) {
      if (!validate(item)) continue;
      final key =
          '${item.type.key}|${normalize(item.prompt)}|${normalize(item.answer)}';
      if (!seen.add(key)) continue;
      result.add(item);
    }
    return result;
  }

  static bool validateFact(Fact fact) {
    if (fact.term.trim().length < 2 || fact.term.trim().length > 90) {
      return false;
    }
    if (fact.definition.trim().length < 8 ||
        fact.definition.trim().length > 400) {
      return false;
    }
    if (fact.source.trim().length < 8) return false;
    return normalize(fact.term) != normalize(fact.definition);
  }

  static List<Fact> validateMatchingFacts(List<Fact> facts) {
    final result = <Fact>[];
    final seenTerms = <String>{};
    final seenDefinitions = <String>{};
    for (final fact in facts) {
      if (fact.kind == 'statement' || !validateFact(fact)) continue;
      final term = normalize(fact.term);
      final definition = normalize(fact.definition);
      if (term.length < 3 || definition.length < 8) continue;
      if (!seenTerms.add(term) || !seenDefinitions.add(definition)) continue;
      if (definition.contains(term) || term.contains(definition)) continue;
      result.add(fact);
    }
    return result;
  }
}
