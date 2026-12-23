import '../data/models.dart';
import 'answer_matcher.dart';
import 'content_analysis.dart';
import 'question_difficulty.dart';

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

/// Validates generated study items against the source they cite.
///
/// Optional [ContentAnalysis] and corpus text let the validator check claims
/// that need more than word presence: exhaustive enumeration lists, concept
/// ambiguity, synonym options, and distractors that appear in the corpus.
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

  static final RegExp _bannedAnswers = RegExp(
    r'^(true|false|yes|no|it|this|that|one)$',
    caseSensitive: false,
  );

  static const Set<String> _promptFrame = {
    'what',
    'which',
    'who',
    'whom',
    'whose',
    'where',
    'when',
    'why',
    'how',
    'is',
    'are',
    'was',
    'were',
    'be',
    'being',
    'been',
    'do',
    'does',
    'did',
    'of',
    'in',
    'on',
    'at',
    'to',
    'for',
    'from',
    'by',
    'with',
    'as',
    'and',
    'or',
    'the',
    'a',
    'an',
    'this',
    'that',
    'these',
    'those',
    'it',
    'its',
    'material',
    'according',
    'describe',
    'describes',
    'described',
    'mean',
    'means',
    'called',
    'name',
    'identify',
    'give',
    'complete',
    'statement',
    'blank',
    'fill',
    'following',
    'one',
    'term',
    'concept',
    'answer',
    'question',
    'here',
    'true',
    'false',
    'correct',
    'best',
    'choice',
    'choices',
    'select',
    'choose',
    'option',
    'options',
    'use',
    'uses',
    'used',
    'into',
    'during',
    'about',
    'above',
    'below',
    'item',
    'items',
    'thing',
    'things',
    'definition',
    'description',
    'tell',
    'me',
    'say',
    'says',
    'topic',
    'regarding',
    'related',
  };

  static bool _isVaguePrompt(String prompt) {
    final text = normalize(prompt);
    if (text.isEmpty) return true;
    final words = text.split(' ');
    if (words.length < 3) return true;
    final content = {
      for (final word in words)
        if (!_promptFrame.contains(word)) word,
    };
    return content.isEmpty;
  }

  /// Answer variants: the full answer, the answer without a parenthetical
  /// alias, and each parenthetical alias.
  static List<String> _answerNames(String answer) {
    final names = <String>{answer.trim()};
    final stripped = answer.replaceAll(RegExp(r'\s*\([^)]*\)'), ' ').trim();
    if (stripped.isNotEmpty) names.add(stripped);
    for (final match in RegExp(r'\(([^)]+)\)').allMatches(answer)) {
      final inner = match.group(1)!.trim();
      if (inner.isNotEmpty) names.add(inner);
    }
    return names.where((name) => name.isNotEmpty).toList();
  }

  static Concept? _conceptFor(ContentAnalysis analysis, String text) {
    final keys = _answerNames(text).map(normalize).toSet();
    for (final concept in analysis.concepts) {
      for (final name in _answerNames(concept.term)) {
        if (keys.contains(normalize(name))) return concept;
      }
    }
    return null;
  }

  static Set<String> _aliasesOf(String answer, ContentAnalysis? analysis) {
    final out = <String>{};
    void add(String value) {
      final key = normalize(value);
      if (key.isNotEmpty) out.add(key);
    }

    for (final name in _answerNames(answer)) {
      add(name);
    }
    if (analysis != null) {
      final concept = _conceptFor(analysis, answer);
      if (concept != null) {
        for (final name in _answerNames(concept.term)) {
          add(name);
        }
      }
    }
    return out;
  }

  static double _jaccard(Set<String> a, Set<String> b) {
    if (a.isEmpty || b.isEmpty) return 0;
    final shared = a.intersection(b).length;
    return shared / (a.length + b.length - shared);
  }

  static bool validateIdentification(
    StudyItem item, {
    ContentAnalysis? analysis,
  }) => _identificationRejection(item, analysis) == null;

  static String? _identificationRejection(
    StudyItem item,
    ContentAnalysis? analysis,
  ) {
    if (item.type != ItemType.identification) return 'format';
    if (!isGrounded(item)) return 'format';
    if (normalize(item.answer).length < 3) return 'format';
    if (item.answer.trim().split(RegExp(r'\s+')).length > 8) return 'format';
    if (_bannedAnswers.hasMatch(item.answer.trim())) return 'format';
    if (_isVaguePrompt(item.prompt)) return 'format';
    if (analysis == null) return null;
    final objective = item.focus.split('|').first;
    if (objective != 'def' && objective.isNotEmpty) return null;
    final answerConcept = _conceptFor(analysis, item.answer);
    if (answerConcept == null) return null;
    final answerAliases = {
      for (final name in _answerNames(answerConcept.term))
        if (normalize(name).isNotEmpty) normalize(name),
    };
    final clue = analysis.keywords(answerConcept.definition);
    for (final other in analysis.concepts) {
      if (identical(other, answerConcept)) continue;
      if (normalize(other.term) == normalize(answerConcept.term)) continue;
      final otherAliases = {
        for (final name in _answerNames(other.term))
          if (normalize(name).isNotEmpty) normalize(name),
      };
      if (answerAliases.any(otherAliases.contains)) return 'ambiguous';
      if (_jaccard(clue, analysis.keywords(other.definition)) >= 0.6) {
        return 'ambiguous';
      }
    }
    return null;
  }

  static bool revealsAnswer(StudyItem item) {
    if (item.type == ItemType.trueFalse || item.type == ItemType.enumeration) {
      return false;
    }
    final prompt = ' ${normalize(item.prompt)} ';
    for (final name in _answerNames(item.answer)) {
      final key = normalize(name);
      if (key.isNotEmpty && prompt.contains(' $key ')) return true;
    }
    return false;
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

  static final RegExp _hedge = RegExp(
    r'\b(may|might|could|possibly|probably|perhaps|usually|often|sometimes|generally|typically|occasionally|rarely|likely)\b',
    caseSensitive: false,
  );

  static bool _hedgesSupported(String claim, String source) {
    for (final match in _hedge.allMatches(claim)) {
      if (!_quotes(source, match.group(0)!)) return false;
    }
    return true;
  }

  static List<List<String>> _proofAnchors(String explanation) {
    final match = RegExp(
      r'^Proof: (.+)$',
      multiLine: true,
    ).firstMatch(explanation);
    if (match == null) return const [];
    final raw = match.group(1)!.trim();
    if (raw.isEmpty) return const [];
    final groups = <List<String>>[];
    for (final group in raw.split(' | ')) {
      final phrases = [
        for (final phrase in group.split(' + '))
          if (phrase.trim().isNotEmpty) phrase.trim(),
      ];
      if (phrases.isNotEmpty) groups.add(phrases);
    }
    return groups;
  }

  static String _stripPeriod(String value) =>
      value.trim().replaceFirst(RegExp(r'[.\s]+$'), '');

  static String? _stripTrueFalsePrefix(String prompt) {
    const prefix = 'True or False: ';
    if (!prompt.startsWith(prefix)) return null;
    return _stripPeriod(prompt.substring(prefix.length));
  }

  /// Parses a True/False item's claim from its prompt and explanation.
  /// Returns null when the explanation does not identify the error,
  /// correction, or proof anchors for the stated answer.
  static TruthClaim? _trueFalseClaim(StudyItem item) {
    final statement = _stripTrueFalsePrefix(item.prompt);
    if (statement == null || statement.isEmpty) return null;
    final anchors = _proofAnchors(item.explanation);
    final answer = item.answer.trim().toLowerCase();
    if (answer == 'true') {
      if (!item.explanation.trimLeft().toLowerCase().startsWith('true')) {
        return null;
      }
      return TruthClaim(truth: statement, anchors: anchors);
    }
    if (answer != 'false') return null;
    if (!item.explanation.trimLeft().toLowerCase().startsWith('false')) {
      return null;
    }
    final error = RegExp(
      r'Error: “(.+?)” should be “(.+?)”\.',
    ).firstMatch(item.explanation);
    final fix = RegExp(
      r'^Correct statement: ([^\n]+)$',
      multiLine: true,
    ).firstMatch(item.explanation);
    if (error == null || fix == null) return null;
    return TruthClaim(
      truth: _stripPeriod(fix.group(1)!),
      right: error.group(2)!.trim(),
      wrong: error.group(1)!.trim(),
      anchors: anchors,
    );
  }

  static bool isSupported(
    StudyItem item, {
    ContentAnalysis? analysis,
    String? corpus,
  }) {
    final lines = item.source.split('\n');
    final body = corpus ?? item.source;
    if (item.type == ItemType.trueFalse) {
      final claim = _trueFalseClaim(item);
      if (claim == null) return false;
      if (!verifyTruth(claim, item.source, body)) return false;
      return _hedgesSupported(claim.truth, item.source);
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
    final statementDenials = denials(statement);
    if (statementDenials > denials(source) + 1 ||
        statementDenials > denials(corpus) + 1) {
      return false;
    }
    return claim.truth.contains(right) &&
        normalize(claim.wrong!) != normalize(right) &&
        normalize(statement) != normalize(claim.truth) &&
        !_quotes(corpus, statement);
  }

  static bool hasNamedError(StudyItem item) {
    if (item.type != ItemType.trueFalse || item.answer != 'False') return true;
    final error = RegExp(
      r'Error: “(.+?)” should be “(.+?)”\.',
    ).firstMatch(item.explanation);
    final fix = RegExp(r'Correct statement: ([^\n]+)').firstMatch(
      item.explanation,
    );
    if (error == null || fix == null) return false;
    final statement = _stripTrueFalsePrefix(item.prompt);
    if (statement == null) return false;
    final wrong = error.group(1)!;
    final right = error.group(2)!;
    if (!_quotes(statement, wrong) || normalize(wrong) == normalize(right)) {
      return false;
    }
    final corrected = statement.replaceFirst(wrong, right);
    return normalize(corrected) == normalize(fix.group(1)!) &&
        normalize(corrected) != normalize(statement);
  }

  static String? _tfStructureProblem(StudyItem item) {
    if (item.type != ItemType.trueFalse) return 'format';
    if (!isGrounded(item)) return 'format';
    final answer = item.answer.trim().toLowerCase();
    if (answer != 'true' && answer != 'false') return 'format';
    final statement = _stripTrueFalsePrefix(item.prompt);
    if (statement == null || statement.isEmpty) return 'format';
    if (answer == 'false') {
      if (!hasNamedError(item)) return 'claim';
      final claim = _trueFalseClaim(item);
      if (claim == null) return 'claim';
      if (normalize(claim.truth) == normalize(claim.statement)) return 'claim';
      return null;
    }
    if (_trueFalseClaim(item) == null) return 'claim';
    return null;
  }

  static String _bare(String value) => value
      .replaceAll(RegExp(r'\s*\([^)]*\)'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static bool hasFairChoices(String answer, List<String> options) {
    double similarity(String a, String b) {
      Set<String> stems(String v) => normalize(v)
          .split(' ')
          .map((w) => w.length > 3 ? w.replaceFirst(RegExp(r's$'), '') : w)
          .toSet();
      final left = stems(a);
      final right = stems(b);
      final shared = left.intersection(right).length;
      final union = left.length + right.length - shared;
      return union == 0 ? 0 : shared / union;
    }

    for (var i = 0; i < options.length; i++) {
      for (var j = i + 1; j < options.length; j++) {
        if (similarity(options[i], options[j]) > 0.85) return false;
      }
    }
    final own = _bare(answer).length;
    final others = [
      for (final o in options)
        if (normalize(o) != normalize(answer)) _bare(o).length,
    ]..sort();
    if (others.isEmpty) return false;
    return own <= others.last * 2 + 12 && others.first <= own * 2 + 12;
  }

  static const Set<String> _fillers = {
    'all of the above',
    'none of the above',
    'both a and b',
    'both a and c',
    'both b and c',
    'all the above',
    'none of these',
    'all of these',
    'none',
    'both',
    'all',
    'neither',
    'a and b',
    'b and c',
    'a and c',
    'cannot be determined',
    'not enough information',
  };

  static String? _mcqRejection(
    StudyItem item,
    ContentAnalysis? analysis,
    String? corpus,
  ) {
    if (item.type != ItemType.multipleChoice) return 'format';
    if (!isGrounded(item)) return 'format';
    if (item.options.length != 4) return 'choices';
    final options = [for (final option in item.options) option.trim()];
    if (options.any((option) => option.isEmpty)) return 'choices';
    final normalized = [for (final option in options) normalize(option)];
    if (normalized.toSet().length != 4) return 'choices';
    if (_isVaguePrompt(item.prompt)) return 'format';

    final matching = [
      for (final option in options)
        if (AnswerMatcher.equivalent(option, item.answer)) option,
    ];
    if (matching.isEmpty) return 'choices';
    if (matching.length > 1) return 'ambiguous';
    final correctOption = matching.first;
    final correct = normalize(item.answer);
    final aliases = _aliasesOf(item.answer, analysis);

    for (final option in options) {
      if (option == correctOption) continue;
      final key = normalize(option);
      if (_fillers.contains(key)) return 'choices';
      if (AnswerMatcher.equivalent(option, item.answer)) return 'ambiguous';
      if (aliases.contains(key)) return 'ambiguous';
      if (key.contains(correct) || correct.contains(key)) return 'ambiguous';
      if (key.length < 3) return 'choices';
    }

    final distractors = [
      for (final option in options)
        if (option != correctOption) option,
    ];
    for (var i = 0; i < distractors.length; i++) {
      for (var j = i + 1; j < distractors.length; j++) {
        if (AnswerMatcher.equivalent(distractors[i], distractors[j])) {
          return 'choices';
        }
      }
    }

    final prompt = ' ${normalize(item.prompt)} ';
    for (final option in options) {
      if (option == correctOption) continue;
      for (final name in _answerNames(option)) {
        final key = normalize(name);
        if (key.isNotEmpty && prompt.contains(' $key ')) return 'choices';
      }
    }
    final negatives = options
        .where(
          (option) => RegExp(
            r"^(not|no|never|cannot|can't|except)\b",
            caseSensitive: false,
          ).hasMatch(option),
        )
        .length;
    if (negatives == 1) return 'choices';
    if (!hasFairChoices(correctOption, options)) return 'choices';

    if (corpus != null) {
      final haystack = ' ${normalize(corpus)} ';
      for (final option in options) {
        if (option == correctOption) continue;
        final attested = _answerNames(option).any((name) {
          final key = normalize(name);
          return key.isNotEmpty && haystack.contains(' $key ');
        });
        if (!attested) return 'choices';
      }
    }

    if (analysis != null) {
      final answerConcept = _conceptFor(analysis, item.answer);
      if (answerConcept != null) {
        final clue = analysis.keywords(answerConcept.definition);
        if (clue.isNotEmpty) {
          for (final option in options) {
            if (option == correctOption) continue;
            final other = _conceptFor(analysis, option);
            if (other == null || identical(other, answerConcept)) continue;
            final score = _jaccard(clue, analysis.keywords(other.definition));
            if (score >= 0.6) return 'ambiguous';
          }
        }
      }
    }
    return null;
  }

  static bool validateMcq(
    StudyItem item, {
    ContentAnalysis? analysis,
    String? corpus,
  }) => _mcqRejection(item, analysis, corpus) == null;

  static bool validateTrueFalse(StudyItem item) {
    if (_tfStructureProblem(item) != null) return false;
    return _trueFalseClaim(item) != null;
  }

  static const Map<String, int> _countWords = {
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'seven': 7,
    'eight': 8,
    'nine': 9,
    'ten': 10,
    'eleven': 11,
    'twelve': 12,
  };

  static const String _countToken =
      r'(one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|1[0-9]|20|[2-9])';

  static Set<int> _promptCounts(String prompt) {
    final text = prompt.toLowerCase();
    final counts = <int>{};
    void collect(RegExp pattern) {
      for (final match in pattern.allMatches(text)) {
        final raw = match.group(1)!.toLowerCase();
        final value = _countWords[raw] ?? int.tryParse(raw);
        if (value != null) counts.add(value);
      }
    }

    collect(
      RegExp(
        '\\b(?:list|lists|name|names|enumerate|enumerates|identify|identifies|give|gives|state|states)\\b'
        '\\s*:?\\s*(?:the\\s+|these\\s+|those\\s+|all\\s+(?:the\\s+)?)?'
        '$_countToken\\s+[a-z][a-z\'-]*',
      ),
    );
    collect(
      RegExp(
        '\\b(?:the|these|those|all)\\s+(?:the\\s+)?$_countToken\\s+[a-z][a-z\'-]*',
      ),
    );
    collect(
      RegExp(
        '\\b(?:of|in|into|from|with|for|as|across|within|among)\\s+'
        '(?:the\\s+|these\\s+|those\\s+|all\\s+(?:the\\s+)?)?'
        '$_countToken\\s+[a-z][a-z\'-]*',
      ),
    );
    return counts;
  }

  static String? _enumerationRejection(
    StudyItem item,
    ContentAnalysis? analysis,
  ) {
    if (item.type != ItemType.enumeration) return 'format';
    if (!isGrounded(item)) return 'format';
    final expected = AnswerMatcher.answerItems(item.answer);
    if (expected.length < 2) return 'completeness';
    if (expected.any((value) => normalize(value).length < 2)) return 'format';
    for (var i = 0; i < expected.length; i++) {
      for (var j = i + 1; j < expected.length; j++) {
        if (AnswerMatcher.equivalent(expected[i], expected[j])) {
          return 'completeness';
        }
      }
    }
    if (item.prompt.trim().split(RegExp(r'\s+')).length < 4) return 'format';
    if (_isVaguePrompt(item.prompt)) return 'format';
    final stated = _promptCounts(item.prompt);
    if (stated.length > 1) return 'completeness';
    if (stated.length == 1 && stated.first != expected.length) {
      return 'completeness';
    }
    if (analysis == null) return null;
    final sourceKey = normalize(item.source);
    final matching = [
      for (final list in analysis.enumerations)
        if (normalize(list.source) == sourceKey) list,
    ];
    if (matching.isEmpty) return 'completeness';
    final exhaustive = matching.where((list) => list.exhaustive).toList();
    if (exhaustive.isEmpty) return 'completeness';
    final expectedKeys = expected.map(normalize).toSet();
    final matches = exhaustive.any((list) {
      final keys = list.items.map(normalize).toSet();
      return keys.length == expectedKeys.length &&
          keys.containsAll(expectedKeys);
    });
    return matches ? null : 'completeness';
  }

  static bool validateEnumeration(
    StudyItem item, {
    ContentAnalysis? analysis,
  }) => _enumerationRejection(item, analysis) == null;

  static bool validateFlashcard(StudyItem item) {
    if (item.type != ItemType.flashcard) return false;
    if (!isGrounded(item)) return false;
    if (item.prompt.trim().length < 3 || item.answer.trim().length < 4) {
      return false;
    }
    if (_isVaguePrompt(item.prompt)) return false;
    return !normalize(item.prompt).startsWith(normalize(item.answer));
  }

  static bool validate(
    StudyItem item, {
    List<String> bridge = const [],
    ContentAnalysis? analysis,
    String? corpus,
  }) => rejection(
    item,
    bridge: bridge,
    analysis: analysis,
    corpus: corpus,
  ) ==
      null;

  static String? rejection(
    StudyItem item, {
    List<String> bridge = const [],
    ContentAnalysis? analysis,
    String? corpus,
  }) {
    if (revealsAnswer(item)) return 'leak';
    if (item.type == ItemType.trueFalse) {
      final structure = _tfStructureProblem(item);
      if (structure != null) return structure;
    }
    if (!isSupported(item, analysis: analysis, corpus: corpus)) {
      return 'evidence';
    }
    if (!matchesLevel(item, bridge) || !levelFits(item, bridge)) {
      return 'difficulty';
    }
    return switch (item.type) {
      ItemType.multipleChoice => _mcqRejection(item, analysis, corpus),
      ItemType.trueFalse => null,
      ItemType.identification => _identificationRejection(item, analysis),
      ItemType.flashcard => validateFlashcard(item) ? null : 'format',
      ItemType.enumeration => _enumerationRejection(item, analysis),
    };
  }

  static bool levelFits(StudyItem item, List<String> bridge) {
    final estimate = QuestionDifficultyService.estimate(item);
    final passages = QuestionDifficultyService.passageCount(item.source);
    final fits = switch (item.difficulty) {
      'easy' => estimate == QuestionDifficulty.easy && bridge.isEmpty,
      'medium' => estimate == QuestionDifficulty.medium && bridge.isEmpty,
      'hard' => estimate == QuestionDifficulty.hard && bridge.isNotEmpty,
      _ => false,
    };
    if (!fits) return false;
    if (item.difficulty == 'hard' && passages < 2) return false;
    return true;
  }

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
