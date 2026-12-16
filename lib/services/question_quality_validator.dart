import '../data/models.dart';
import 'answer_matcher.dart';

class TruthClaim {
  const TruthClaim({
    required this.truth,
    this.right,
    this.wrong,
    this.anchors = const [],
    this.ordered = false,
  });

  final bool ordered;

  final String truth;
  final String? right;
  final String? wrong;
  final List<List<String>> anchors;

  String get statement =>
      wrong == null ? truth : truth.replaceFirst(right!, wrong!);
}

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
    if (item.answer.trim().split(RegExp(r'\s+')).length > 8) return false;
    return !RegExp(
      r'^(true|false|yes|no|it|this|that|one)$',
      caseSensitive: false,
    ).hasMatch(item.answer.trim());
  }

  static bool revealsAnswer(StudyItem item) {
    if (item.type == ItemType.trueFalse || item.type == ItemType.enumeration) {
      return false;
    }
    final answer = normalize(item.answer);
    return answer.isNotEmpty &&
        ' ${normalize(item.prompt)} '.contains(' $answer ');
  }

  static const _frame = {
    'true',
    'false',
    'unlike',
    'when',
    'then',
    'indirectly',
    'lead',
    'leads',
    'comes',
    'immediately',
    'after',
    'example',
    'sequence',
    'under',
    'stages',
    'steps',
    'phases',
    'that',
    'solution',
  };

  static Set<String> _words(String value) =>
      normalize(value).split(' ').where((w) => w.length > 3).toSet();

  static bool _quotes(String text, String phrase) =>
      ' ${normalize(text)} '.contains(' ${normalize(phrase)} ');

  static bool isSupported(StudyItem item) {
    final lines = item.source.split('\n');
    if (item.type == ItemType.trueFalse) {
      final statement = item.prompt.replaceFirst('True or False: ', '');
      var truth = statement;
      if (item.answer == 'False') {
        final m = RegExp(r'Correct statement: (.+)')
            .firstMatch(item.explanation);
        if (m == null) return false;
        truth = m.group(1)!;
        if (normalize(truth) == normalize(statement) ||
            lines.any((line) => _quotes(line, statement))) {
          return false;
        }
      }
      final known = {..._words(item.source), ..._words(item.topic), ..._frame};
      return _words(truth)
          .every((w) => known.contains(w) || known.contains('${w}s'));
    }
    final parts = item.type == ItemType.enumeration
        ? AnswerMatcher.answerItems(item.answer)
        : item.answer.split('\n');
    final alias = RegExp(r'\s*\(([^)]+)\)');
    return parts.every(
      (part) =>
          lines.any((line) => _quotes(line, part)) ||
          [
            part.replaceAll(alias, ''),
            for (final m in alias.allMatches(part)) m.group(1)!,
          ].every((piece) => lines.any((line) => _quotes(line, piece))),
    );
  }

  static bool matchesLevel(StudyItem item, [List<String> bridge = const []]) {
    if (item.difficulty != 'hard') return true;
    final lines = item.source.split('\n').toSet().toList();
    if (lines.length < 2 || bridge.isEmpty) return false;
    for (final term in bridge) {
      if (lines.where((line) => _mentions(line, term)).length < 2 ||
          _mentions(item.prompt, term)) {
        return false;
      }
    }
    final asked = _words(item.prompt).difference(_frame);
    if (asked.isEmpty) return false;
    return !lines.any(
      (line) =>
          (item.type == ItemType.trueFalse || _quotes(line, item.answer)) &&
          asked.intersection(_words(line)).length >= asked.length * 0.9,
    );
  }

  static bool _mentions(String text, String term) {
    String stem(String v) =>
        normalize(v)
            .split(' ')
            .map((w) => w.length > 3 ? w.replaceFirst(RegExp(r's$'), '') : w)
            .join(' ');
    return ' ${stem(text)} '.contains(' ${stem(term)} ');
  }

  static bool verifyTruth(TruthClaim claim, String source, String corpus) {
    final lines = source.split('\n');
    for (final group in claim.anchors) {
      if (!lines.any((line) => group.every((p) => _mentions(line, p)))) {
        return false;
      }
    }
    if (claim.anchors.isEmpty &&
        !lines.any((line) => _quotes(line, claim.truth))) {
      return false;
    }
    if (claim.ordered &&
        claim.anchors.any((group) {
          final text = normalize(source);
          var at = 0;
          for (final phrase in group) {
            at = text.indexOf(normalize(phrase), at);
            if (at < 0) return true;
          }
          return false;
        })) {
      return false;
    }
    final figures = RegExp(r'\d+');
    final known = figures.allMatches(source).map((m) => m.group(0)).toSet();
    if (figures
        .allMatches(claim.truth)
        .any((m) => !known.contains(m.group(0)))) {
      return false;
    }
    final denial = RegExp(r"\b(not|no|never|cannot|none)\b|n't\b");
    int denials(String v) => denial.allMatches(v.toLowerCase()).length;
    if (denials(claim.truth) > denials(source)) return false;
    if (claim.wrong == null) return true;
    final right = claim.right!;
    final statement = claim.statement;
    return claim.truth.contains(right) &&
        normalize(claim.wrong!) != normalize(right) &&
        normalize(statement) != normalize(claim.truth) &&
        !_quotes(corpus, statement);
  }

  static bool hasNamedError(StudyItem item) {
    if (item.type != ItemType.trueFalse || item.answer != 'False') return true;
    final error = RegExp(r'Error: “(.+?)” should be “(.+?)”\.')
        .firstMatch(item.explanation);
    final fix = RegExp(r'Correct statement: (.+)').firstMatch(item.explanation);
    if (error == null || fix == null) return false;
    final statement = item.prompt.replaceFirst('True or False: ', '');
    return normalize(
          statement.replaceFirst(error.group(1)!, error.group(2)!),
        ) ==
        normalize(fix.group(1)!);
  }

  static bool hasFairChoices(String answer, List<String> options) {
    Set<String> stems(String v) =>
        normalize(v)
            .split(' ')
            .map((w) => w.length > 3 ? w.replaceFirst(RegExp(r's$'), '') : w)
            .toSet();
    for (var i = 0; i < options.length; i++) {
      for (var j = i + 1; j < options.length; j++) {
        final a = stems(options[i]);
        final b = stems(options[j]);
        final shared = a.intersection(b).length;
        if (shared / (a.length + b.length - shared) > 0.85) return false;
      }
    }
    final others = [
      for (final o in options)
        if (o != answer) o.length,
    ]..sort();
    if (others.isEmpty) return false;
    return answer.length <= others.last * 2 + 12 &&
        others.first <= answer.length * 2 + 12;
  }

  static bool validateMcq(StudyItem item) {
    if (item.type != ItemType.multipleChoice) return false;
    if (!isGrounded(item) || item.options.length != 4) return false;
    if (!hasFairChoices(item.answer, item.options)) return false;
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

  static bool validate(StudyItem item, {List<String> bridge = const []}) =>
      rejection(item, bridge: bridge) == null;

  static String? rejection(StudyItem item, {List<String> bridge = const []}) {
    if (revealsAnswer(item)) return 'leak';
    if (!isSupported(item)) return 'evidence';
    if (!matchesLevel(item, bridge) || !levelFits(item, bridge)) {
      return 'difficulty';
    }
    if (!hasNamedError(item)) return 'claim';
    return _validateType(item) ? null : 'format';
  }

  static bool levelFits(StudyItem item, List<String> bridge) {
    final passages = item.source.split('\n').toSet().length;
    final objective = item.focus.split('|').first;
    const relational = {
      'contrast',
      'example',
      'cause',
      'seq',
      'compare',
      'chain',
    };
    return switch (item.difficulty) {
      'easy' =>
        passages == 1 && bridge.isEmpty && !relational.contains(objective),
      'medium' =>
        bridge.isEmpty &&
            (passages >= 2 ||
                relational.contains(objective) ||
                item.type == ItemType.enumeration),
      'hard' => bridge.isNotEmpty && passages >= 2,
      _ => false,
    };
  }

  static bool _validateType(StudyItem item) => switch (item.type) {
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
