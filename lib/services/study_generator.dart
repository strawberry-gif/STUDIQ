import 'dart:math' as math;

import '../data/models.dart';
import 'content_analysis.dart';
import 'question_builder.dart';
import 'question_difficulty.dart';
import 'question_quality_validator.dart';

class GenerationResult {
  const GenerationResult({
    required this.facts,
    required this.items,
    required this.headings,
  });

  final List<Fact> facts;
  final List<StudyItem> items;
  final List<String> headings;

  int get definitionCount =>
      facts.where((fact) => fact.kind != 'statement').length;
  bool get isEmpty => items.isEmpty && facts.isEmpty;
}

class GenerationRequest {
  const GenerationRequest({
    required this.types,
    required this.quantity,
    this.difficulty = QuestionDifficulty.all,
    this.topic,
    this.excludeSignatures = const <String>{},
    this.seed = 7,
  });

  final Set<ItemType> types;
  final int quantity;
  final QuestionDifficulty difficulty;
  final String? topic;
  final Set<String> excludeSignatures;
  final int seed;
}

class GenerationOutcome {
  const GenerationOutcome({
    required this.items,
    required this.requested,
    required this.available,
    required this.shortfall,
    required this.message,
    required this.topicsCovered,
  });

  final List<StudyItem> items;
  final int requested;
  final int available;
  final bool shortfall;
  final String message;
  final List<String> topicsCovered;

  int get generated => items.length;
  bool get complete => items.length >= requested;
}

class QuestionBank {
  const QuestionBank(this.items, this.rejections);

  final List<StudyItem> items;
  final Map<ItemType, Map<String, int>> rejections;
}

class StudyGenerator {
  const StudyGenerator._();

  static const int _softQuestionLimit = 500;

  static List<String> outline(String text) => ContentAnalyzer.headings(text);

  static GenerationResult generate(
    String text, {
    int seed = 7,
    int maxFacts = 400,
  }) {
    final analysis = ContentAnalyzer.analyze(text);
    final facts = _factsFrom(analysis, maxFacts: maxFacts);
    final all = QuestionBuilder(analysis, facts).build();
    const caps = {
      ItemType.flashcard: 200,
      ItemType.multipleChoice: 240,
      ItemType.trueFalse: 200,
      ItemType.identification: 200,
      ItemType.enumeration: 60,
    };
    return GenerationResult(
      facts: facts,
      items: [
        for (final entry in caps.entries)
          ..._select(
            all.where((i) => i.type == entry.key).toList(),
            entry.value,
            math.Random(seed + entry.key.index),
          ),
      ],
      headings: analysis.headings,
    );
  }

  static QuestionBank bank(String text) {
    final analysis = ContentAnalyzer.analyze(text);
    final builder = QuestionBuilder(
      analysis,
      _factsFrom(analysis, maxFacts: 1200),
    );
    return QuestionBank(builder.build(), builder.rejections);
  }

  static List<StudyItem> pick(
    List<StudyItem> bank, {
    required Set<ItemType> types,
    required int quantity,
    QuestionDifficulty difficulty = QuestionDifficulty.all,
    String? topic,
    Set<String> excludeSignatures = const {},
    Set<String> avoid = const {},
    Map<String, int>? stats,
    int seed = 7,
  }) {
    final wanted = topic?.trim().toLowerCase() ?? '';
    return _select(
      [
        for (final item in bank)
          if (types.contains(item.type) &&
              !excludeSignatures.contains(item.signature) &&
              (wanted.isEmpty || item.topic.toLowerCase() == wanted) &&
              (difficulty == QuestionDifficulty.all ||
                  item.difficulty == difficulty.name))
            item,
      ],
      quantity,
      math.Random(seed),
      avoid: avoid,
      stats: stats,
    );
  }

  static GenerationOutcome generateForRequest(
    String text,
    GenerationRequest request,
  ) {
    final quantity = request.quantity.clamp(1, _softQuestionLimit).toInt();
    final topic = request.topic?.trim() ?? '';
    final items = pick(
      bank(text).items,
      types: request.types,
      quantity: quantity,
      difficulty: request.difficulty,
      topic: request.topic,
      excludeSignatures: request.excludeSignatures,
      seed: request.seed,
    );
    final shortfall = items.length < quantity;
    final level = request.difficulty.shortLabel.toLowerCase();
    final hardHint = request.difficulty == QuestionDifficulty.hard
        ? ' Hard questions need two connected statements, such as a '
              'definition plus a cause, contrast or example that uses it.'
        : '';
    return GenerationOutcome(
      items: items,
      requested: quantity,
      available: items.length,
      shortfall: shortfall,
      message: shortfall
          ? 'Only ${items.length} of $quantity ${_typeLabel(request.types)} '
                '${items.length == 1 ? 'item' : 'items'} could be built'
                '${topic.isEmpty ? '' : ' for "$topic"'} at $level level: the '
                'source material does not contain enough content. Nothing was '
                'invented or repeated to fill the gap.$hardHint'
          : '',
      topicsCovered: {for (final item in items) item.topic}.toList(),
    );
  }

  static List<StudyItem> _select(
    List<StudyItem> candidates,
    int limit,
    math.Random rng, {
    Set<String> avoid = const {},
    Map<String, int>? stats,
  }) {
    final topics = <String, Map<String, List<StudyItem>>>{};
    for (final item in candidates) {
      final objective = item.focus.split('|').first;
      final answer = item.type == ItemType.trueFalse ? item.answer : '';
      topics
          .putIfAbsent(item.topic, () => {})
          .putIfAbsent(
            '${item.type.index}|${item.difficulty}|$objective|$answer',
            () => [],
          )
          .add(item);
    }
    int rank(List<StudyItem> g) =>
        QuestionDifficultyParse.parse(g.first.difficulty)?.index ?? 0;
    final queues = <List<List<StudyItem>>>[];
    for (final groups in topics.values) {
      for (final group in groups.values) {
        final order = {
          for (final i in group) i: i.weight + rng.nextDouble() * 4,
        };
        group.sort((a, b) => order[a]!.compareTo(order[b]!));
        if (avoid.isNotEmpty) {
          final used = group.where((i) => avoid.contains(i.focus)).toList();
          group.removeWhere((i) => avoid.contains(i.focus));
          group.insertAll(0, used);
        }
      }
      queues.add(
        groups.values.toList()..sort((a, b) => rank(b).compareTo(rank(a))),
      );
    }
    final result = <StudyItem>[];
    final seen = <String>{};
    final chosen = <String, List<(Set<String>, Set<String>)>>{};
    final turns = List<int>.filled(queues.length, 0);
    final passages = <String>{};
    var progressed = true;
    while (result.length < limit && progressed) {
      progressed = false;
      for (var t = 0; t < queues.length && result.length < limit; t++) {
        final groups = queues[t];
        for (var tried = 0; tried < groups.length; tried++) {
          final group = groups[turns[t]++ % groups.length];
          StudyItem? picked;
          while (group.isNotEmpty && picked == null) {
            var at = group.lastIndexWhere((i) => !passages.contains(i.source));
            if (at < 0) at = group.length - 1;
            final item = group.removeAt(at);
            if (_isDuplicate(item, seen, chosen)) {
              stats?.update('duplicate', (n) => n + 1, ifAbsent: () => 1);
            } else {
              picked = item;
            }
          }
          if (picked == null) continue;
          passages.add(picked.source);
          result.add(_shuffled(picked, rng));
          progressed = true;
          break;
        }
      }
    }
    return result;
  }

  static bool _isDuplicate(
    StudyItem item,
    Set<String> seen,
    Map<String, List<(Set<String>, Set<String>)>> chosen,
  ) {
    final type = item.type.key;
    final signature = item.signature;
    final focus = item.focus.isEmpty ? null : '$type|focus|${item.focus}';
    if (seen.contains(signature) || (focus != null && seen.contains(focus))) {
      return true;
    }
    final answer = item.type == ItemType.trueFalse
        ? ''
        : QuestionQualityValidator.normalize(item.answer);
    final peers = chosen.putIfAbsent('$type|$answer', () => []);
    final prompt = _tokens(item.prompt);
    final evidence = _tokens(item.source);
    final parts = item.focus.split('|');
    final concept = parts.length > 1 && const {'def', 'fact'}.contains(parts[0])
        ? '$type|concept|${parts[1]}'
        : null;
    if (concept != null &&
        (chosen[concept] ?? const []).any(
          (p) => _containment(p.$2, evidence) >= 0.8,
        )) {
      return true;
    }
    final asked = _tokens(item.prompt).difference(_questionWords);
    if (answer.isNotEmpty) {
      if (peers.length >= 3) return true;
      if (peers.any((p) => _overlap(_tokens2(p.$1), asked) >= 0.6)) return true;
      if (peers.any((p) => _containment(p.$2, evidence) >= 0.75)) return true;
    } else if (peers.any(
      (p) => _overlap(p.$1, prompt) >= 0.8 && _overlap(p.$2, evidence) >= 0.8,
    )) {
      return true;
    }
    peers.add((prompt, evidence));
    if (concept != null) {
      chosen.putIfAbsent(concept, () => []).add((prompt, evidence));
    }
    seen.add(signature);
    if (focus != null) seen.add(focus);
    return false;
  }

  static const _questionWords = {
    'what',
    'which',
    'who',
    'where',
    'when',
    'how',
    'according',
    'material',
    'name',
    'identify',
    'term',
    'describes',
    'described',
    'being',
    'here',
    'give',
    'complete',
    'statement',
    'blank',
    'fill',
    'these',
    'one',
    'does',
    'the',
    'and',
    'for',
    'that',
    'this',
    'with',
  };

  static Set<String> _tokens2(Set<String> prompt) =>
      prompt.difference(_questionWords);

  static Set<String> _tokens(String value) =>
      QuestionQualityValidator.normalize(value)
          .split(' ')
          .where((w) => w.length > 2 || RegExp(r'\d').hasMatch(w))
          .map(
            (w) => w.length > 4
                ? w.replaceFirst(RegExp(r'(ing|ed|es|s)$'), '')
                : w,
          )
          .toSet();

  static double _overlap(Set<String> a, Set<String> b) {
    if (a.isEmpty || b.isEmpty) return 0;
    final shared = a.where(b.contains).length;
    return shared / (a.length + b.length - shared);
  }

  static double _containment(Set<String> a, Set<String> b) {
    if (a.isEmpty || b.isEmpty) return 0;
    return a.where(b.contains).length / math.min(a.length, b.length);
  }

  static StudyItem _shuffled(StudyItem item, math.Random rng) {
    if (item.type != ItemType.multipleChoice) return item;
    return StudyItem(
      factIndex: item.factIndex,
      type: item.type,
      prompt: item.prompt,
      answer: item.answer,
      options: [...item.options]..shuffle(rng),
      explanation: item.explanation,
      source: item.source,
      difficulty: item.difficulty,
      topic: item.topic,
      bloom: item.bloom,
      focus: item.focus,
      weight: item.weight,
    );
  }

  static String _typeLabel(Set<ItemType> types) {
    if (types.length == 1) return types.first.label.toLowerCase();
    return 'study';
  }

  static List<Fact> _factsFrom(
    ContentAnalysis analysis, {
    required int maxFacts,
  }) {
    final facts = <Fact>[];
    final seenTerms = <String>{};
    for (final concept in analysis.concepts) {
      final key = concept.term.toLowerCase().trim();
      if (key.isEmpty || !seenTerms.add(key)) continue;
      facts.add(
        Fact(
          kind: concept.kind,
          term: concept.term,
          definition: concept.definition,
          source: concept.source,
          heading: concept.heading,
        ),
      );
      if (facts.length >= maxFacts) break;
    }
    final statementBudget = math.min(200, math.max(20, maxFacts ~/ 2));
    var statements = 0;
    final seenSources = <String>{};
    for (final statement in analysis.statements) {
      if (statements >= statementBudget) break;
      final key = statement.source.toLowerCase().trim();
      if (!seenSources.add(key)) continue;
      facts.add(
        Fact(
          kind: 'statement',
          term: statement.heading.trim().isEmpty
              ? 'Key point'
              : statement.heading,
          definition: statement.text,
          source: statement.source,
          heading: statement.heading,
        ),
      );
      statements++;
    }
    return facts;
  }
}
