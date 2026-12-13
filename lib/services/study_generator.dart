import 'dart:math' as math;

import '../data/models.dart';
import 'content_analysis.dart';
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
  bool get isEmpty => items.isEmpty;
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
    if (facts.isEmpty) {
      return GenerationResult(
        facts: const [],
        items: const [],
        headings: analysis.headings,
      );
    }

    final knowledge = _knowledgeFrom(analysis, facts);
    final seen = <String>{};
    final all = <StudyItem>[];
    final conceptCount = knowledge.where((k) => k.kind != 'statement').length;
    final listCount = analysis.enumerations.length;
    final quantities = <ItemType, int>{
      ItemType.flashcard: math.min(180, conceptCount),
      ItemType.multipleChoice: math.min(240, conceptCount * 3),
      ItemType.trueFalse: math.min(200, (knowledge.length * 2).clamp(0, 200)),
      ItemType.identification: math.min(180, conceptCount * 2),
      ItemType.enumeration: math.min(60, listCount * 2),
    };

    for (final type in const [
      ItemType.flashcard,
      ItemType.multipleChoice,
      ItemType.trueFalse,
      ItemType.identification,
      ItemType.enumeration,
    ]) {
      final quantity = quantities[type] ?? 0;
      if (quantity <= 0) continue;
      final session = _Session(
        analysis: analysis,
        knowledge: knowledge,
        request: GenerationRequest(
          types: {type},
          quantity: quantity,
          seed: seed,
        ),
        seen: seen,
        rng: math.Random(seed + type.index * 31),
      );
      all.addAll(session.generate());
    }

    return GenerationResult(
      facts: facts,
      items: QuestionQualityValidator.validateItems(all),
      headings: analysis.headings,
    );
  }

  static GenerationOutcome generateForRequest(
    String text,
    GenerationRequest request,
  ) {
    final quantity = request.quantity.clamp(1, _softQuestionLimit).toInt();
    final analysis = ContentAnalyzer.analyze(text);
    final facts = _factsFrom(analysis, maxFacts: 1200);
    if (facts.isEmpty) {
      return _emptyOutcome(
        quantity,
        'No reliable source-backed concepts were found. Nothing was invented.',
      );
    }
    final knowledge = _knowledgeFrom(analysis, facts);
    final seen = <String>{...request.excludeSignatures};
    final session = _Session(
      analysis: analysis,
      knowledge: knowledge,
      request: GenerationRequest(
        types: request.types,
        quantity: quantity,
        difficulty: request.difficulty,
        topic: request.topic,
        excludeSignatures: request.excludeSignatures,
        seed: request.seed,
      ),
      seen: seen,
      rng: math.Random(request.seed),
    );
    final items = session.generate();
    final topics = <String>{
      for (final item in items)
        if (item.topic.isNotEmpty) item.topic,
    }.toList();
    final shortfall = items.length < quantity;
    final topicLabel = request.topic?.trim() ?? '';
    final level = request.difficulty.shortLabel.toLowerCase();
    final reason = shortfall
        ? 'Only ${items.length} of $quantity source-grounded ${_typeLabel(request.types)} '
              '${items.length == 1 ? 'item' : 'items'} could be built'
              '${topicLabel.isEmpty ? '' : ' for "$topicLabel"'}'
              ' at $level level. Nothing was invented or silently padded; choose '
              'more source text, another topic or a different level.'
        : '';
    return GenerationOutcome(
      items: items,
      requested: quantity,
      available: items.length,
      shortfall: shortfall,
      message: reason,
      topicsCovered: topics,
    );
  }

  static GenerationOutcome _emptyOutcome(int requested, String message) =>
      GenerationOutcome(
        items: const [],
        requested: requested,
        available: 0,
        shortfall: true,
        message: message,
        topicsCovered: const [],
      );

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

  static List<_Knowledge> _knowledgeFrom(
    ContentAnalysis analysis,
    List<Fact> facts,
  ) {
    final knowledge = <_Knowledge>[];
    for (var index = 0; index < facts.length; index++) {
      final fact = facts[index];
      knowledge.add(
        _Knowledge(
          kind: fact.kind,
          term: fact.term,
          definition: fact.definition,
          source: fact.source,
          heading: fact.heading,
          factIndex: index,
        ),
      );
    }
    for (final pair in analysis.qaPairs) {
      knowledge.add(
        _Knowledge(
          kind: 'qa',
          term: pair.question,
          definition: pair.answer,
          source: pair.source,
          heading: pair.heading,
          factIndex: null,
        ),
      );
    }
    return knowledge;
  }
}

class _Knowledge {
  const _Knowledge({
    required this.kind,
    required this.term,
    required this.definition,
    required this.source,
    required this.heading,
    required this.factIndex,
  });

  final String kind;
  final String term;
  final String definition;
  final String source;
  final String heading;
  final int? factIndex;

  String get topic => heading.trim().isEmpty ? 'General' : heading.trim();
  bool get isStatement => kind == 'statement';
}

class _Lane {
  _Lane(this.type, this.pool, this.maxVariants);

  final ItemType type;
  final List<_Knowledge> pool;
  final int maxVariants;
  int _cursor = 0;
  int _variant = 0;
  int _failures = 0;
  int produced = 0;
  bool exhausted = false;

  _Knowledge? nextFact() {
    if (pool.isEmpty || exhausted) {
      exhausted = true;
      return null;
    }
    if (_cursor >= pool.length) {
      _cursor = 0;
      _variant++;
    }
    if (_variant >= maxVariants) {
      exhausted = true;
      return null;
    }
    final fact = pool[_cursor];
    _cursor++;
    if (_failures > pool.length * maxVariants + 4) {
      exhausted = true;
      return null;
    }
    return fact;
  }

  void noteFailure() => _failures++;
}

class _Session {
  _Session({
    required this.analysis,
    required this.knowledge,
    required this.request,
    required this.seen,
    required this.rng,
  }) {
    final topic = request.topic?.trim().toLowerCase() ?? '';
    final filteredKnowledge = topic.isEmpty
        ? knowledge
        : knowledge
              .where(
                (fact) =>
                    fact.topic.toLowerCase() == topic ||
                    fact.heading.toLowerCase() == topic,
              )
              .toList();
    final filteredLists = topic.isEmpty
        ? analysis.enumerations
        : analysis.enumerations
              .where(
                (list) =>
                    list.topic.toLowerCase() == topic ||
                    list.heading.toLowerCase() == topic,
              )
              .toList();
    _scope = filteredKnowledge;
    _ordered = _balancedOrder(filteredKnowledge);
    _lists = _balancedListOrder(filteredLists);
  }

  final ContentAnalysis analysis;
  final List<_Knowledge> knowledge;
  final GenerationRequest request;
  final Set<String> seen;
  final math.Random rng;

  late final List<_Knowledge> _scope;
  late final List<_Knowledge> _ordered;
  late final List<EnumeratedList> _lists;

  List<StudyItem> generate() {
    final types = request.types.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    final target = request.quantity.clamp(1, StudyGenerator._softQuestionLimit);
    final lanes = <_Lane>[];
    for (final type in types) {
      final pool = switch (type) {
        ItemType.enumeration => const <_Knowledge>[],
        ItemType.trueFalse => _ordered,
        _ => _ordered.where((fact) => !fact.isStatement).toList(),
      };
      final maxVariants = switch (type) {
        ItemType.flashcard => 3,
        ItemType.multipleChoice => 7,
        ItemType.trueFalse => 7,
        ItemType.identification => 6,
        ItemType.enumeration => 3,
      };
      lanes.add(_Lane(type, pool, maxVariants));
    }
    if (lanes.isEmpty) return const [];

    final items = <StudyItem>[];

    var attempted = true;
    var enumCursor = 0;
    while (items.length < target && attempted) {
      attempted = false;
      for (final lane in lanes) {
        if (items.length >= target) break;
        final item = _nextCandidate(lane, lane.produced, enumCursor);
        if (lane.type == ItemType.enumeration) enumCursor++;
        if (item == null) continue;
        attempted = true;
        lane.produced++;
        if (!_accept(item)) continue;
        items.add(item);
      }
    }
    return List<StudyItem>.unmodifiable(items);
  }

  StudyItem? _nextCandidate(_Lane lane, int sequence, int enumCursor) {
    if (lane.type == ItemType.enumeration) {
      if (enumCursor >= _lists.length || _lists.isEmpty) return null;
      final difficulty = _difficultyFor(sequence);
      final bloom = _bloomFor(difficulty, sequence);
      return _buildEnumeration(_lists[enumCursor], difficulty, bloom, sequence);
    }

    final fact = lane.nextFact();
    if (fact == null) return null;
    final difficulty = _difficultyFor(sequence);
    final bloom = _bloomFor(difficulty, sequence);
    final variant = lane._variant;
    final item = switch (lane.type) {
      ItemType.flashcard => _buildFlashcard(fact, difficulty, bloom, variant),
      ItemType.multipleChoice => _buildMcq(fact, difficulty, bloom, variant),
      ItemType.trueFalse => _buildTrueFalse(
        fact,
        difficulty,
        bloom,
        variant,
        sequence,
      ),
      ItemType.identification => _buildIdentification(
        fact,
        difficulty,
        bloom,
        variant,
      ),
      ItemType.enumeration => null,
    };
    if (item == null) lane.noteFailure();
    return item;
  }

  QuestionDifficulty _difficultyFor(int sequence) {
    if (request.difficulty != QuestionDifficulty.all) {
      return request.difficulty;
    }
    return switch (sequence % 3) {
      0 => QuestionDifficulty.easy,
      1 => QuestionDifficulty.medium,
      _ => QuestionDifficulty.hard,
    };
  }

  BloomLevel _bloomFor(QuestionDifficulty difficulty, int sequence) {
    final levels = difficulty.bloomLevels;
    return levels[sequence % levels.length];
  }

  bool _accept(StudyItem item) {
    if (!QuestionQualityValidator.validate(item)) return false;
    final itemSignature = item.signature;
    if (seen.contains(itemSignature)) return false;
    final promptKey = QuestionQualityValidator.normalize(item.prompt);
    final answerKey = QuestionQualityValidator.normalize(item.answer);
    for (final existing in seen) {
      if (!existing.contains('|')) continue;
      final parts = existing.split('|');
      if (parts.length < 3 || parts.first != item.type.key) continue;
      final sameAnswer = parts[2] == answerKey;
      if (parts[1] == promptKey) return false;
      if (sameAnswer && _tokenSimilarity(parts[1], promptKey) >= 0.92) {
        return false;
      }
    }
    seen.add(itemSignature);
    return true;
  }

  static double _tokenSimilarity(String a, String b) {
    final left = a.split(' ').where((word) => word.length > 2).toSet();
    final right = b.split(' ').where((word) => word.length > 2).toSet();
    if (left.isEmpty || right.isEmpty) return 0;
    return left.intersection(right).length / left.union(right).length;
  }

  StudyItem? _buildFlashcard(
    _Knowledge fact,
    QuestionDifficulty difficulty,
    BloomLevel bloom,
    int variant,
  ) {
    if (fact.isStatement) return null;
    final prompt = switch (bloom) {
      BloomLevel.remember =>
        fact.kind == 'qa' ? fact.term : 'Define: ${fact.term}',
      BloomLevel.understand =>
        fact.kind == 'qa'
            ? 'What does the source say in answer to: ${fact.term}'
            : 'What should you remember about "${fact.term}"?',
      BloomLevel.apply =>
        fact.kind == 'qa'
            ? 'Use the source to answer: ${fact.term}'
            : 'Where would you use "${fact.term}" in this topic?',
      BloomLevel.analyze =>
        'Break down the meaning of "${fact.term}" using the source.',
      BloomLevel.evaluate =>
        'Explain why "${fact.term}" matters in "${fact.topic}".',
      BloomLevel.create =>
        'Explain "${fact.term}" in your own words, then compare it with the source.',
    };
    return StudyItem(
      factIndex: fact.factIndex,
      type: ItemType.flashcard,
      prompt: prompt,
      answer: fact.definition,
      explanation: _explanation(fact),
      source: fact.source,
      difficulty: difficulty.name,
      topic: fact.topic,
      bloom: bloom.name,
    );
  }

  StudyItem? _buildMcq(
    _Knowledge fact,
    QuestionDifficulty difficulty,
    BloomLevel bloom,
    int variant,
  ) {
    if (fact.isStatement) return null;
    final useTermAnswer = switch (bloom) {
      BloomLevel.remember => variant.isEven,
      BloomLevel.understand => variant % 3 == 0,
      BloomLevel.apply => false,
      BloomLevel.analyze => false,
      BloomLevel.evaluate => false,
      BloomLevel.create => false,
    };

    if (useTermAnswer) {
      final options = _termOptions(fact);
      if (options == null) return null;
      final prompt = bloom == BloomLevel.remember
          ? 'Which term matches this definition?\n\n${fact.definition}'
          : 'Which term is best described by this source note?\n\n${fact.definition}';
      return StudyItem(
        factIndex: fact.factIndex,
        type: ItemType.multipleChoice,
        prompt: prompt,
        answer: fact.term,
        options: options,
        explanation: _explanation(fact, prefix: 'The source says:'),
        source: fact.source,
        difficulty: difficulty.name,
        topic: fact.topic,
        bloom: bloom.name,
      );
    }

    final options = _definitionOptions(fact);
    if (options == null) return null;
    final prompt = switch (bloom) {
      BloomLevel.remember => 'Which statement best defines "${fact.term}"?',
      BloomLevel.understand =>
        'In "${fact.topic}", which statement best describes "${fact.term}"?',
      BloomLevel.apply =>
        'Which source statement would you apply to explain "${fact.term}"?',
      BloomLevel.analyze =>
        'Which statement best analyses the role of "${fact.term}"?',
      BloomLevel.evaluate =>
        'Which statement is best supported by the source about "${fact.term}"?',
      BloomLevel.create =>
        'Which statement would you use to build an explanation of "${fact.term}"?',
    };
    return StudyItem(
      factIndex: fact.factIndex,
      type: ItemType.multipleChoice,
      prompt: prompt,
      answer: fact.definition,
      options: options,
      explanation: _explanation(fact, prefix: 'The source supports this:'),
      source: fact.source,
      difficulty: difficulty.name,
      topic: fact.topic,
      bloom: bloom.name,
    );
  }

  StudyItem? _buildTrueFalse(
    _Knowledge fact,
    QuestionDifficulty difficulty,
    BloomLevel bloom,
    int variant,
    int sequence,
  ) {
    if (fact.isStatement) {
      return StudyItem(
        factIndex: fact.factIndex,
        type: ItemType.trueFalse,
        prompt: 'True or False: ${fact.definition}',
        answer: 'True',
        options: const ['True', 'False'],
        explanation: 'True. This is stated directly in the source.',
        source: fact.source,
        difficulty: difficulty.name,
        topic: fact.topic,
        bloom: bloom.name,
      );
    }

    final makeFalse =
        sequence.isOdd || variant.isOdd || bloom == BloomLevel.evaluate;
    if (!makeFalse) {
      return StudyItem(
        factIndex: fact.factIndex,
        type: ItemType.trueFalse,
        prompt: 'True or False: ${fact.term} — ${fact.definition}',
        answer: 'True',
        options: const ['True', 'False'],
        explanation:
            'True. Your source says "${fact.term}": ${fact.definition}',
        source: fact.source,
        difficulty: difficulty.name,
        topic: fact.topic,
        bloom: bloom.name,
      );
    }

    final other = _falseDefinitionFor(fact, hard: bloom == BloomLevel.analyze);
    if (other == null) return null;
    return StudyItem(
      factIndex: fact.factIndex,
      type: ItemType.trueFalse,
      prompt: 'True or False: ${fact.term} — ${other.definition}',
      answer: 'False',
      options: const ['True', 'False'],
      explanation:
          'False. Your document says "${fact.term}": ${fact.definition}',
      source: fact.source,
      difficulty: difficulty.name,
      topic: fact.topic,
      bloom: bloom.name,
    );
  }

  StudyItem? _buildIdentification(
    _Knowledge fact,
    QuestionDifficulty difficulty,
    BloomLevel bloom,
    int variant,
  ) {
    if (fact.isStatement) return null;
    if (bloom == BloomLevel.remember || bloom == BloomLevel.understand) {
      if (fact.kind == 'qa') {
        return StudyItem(
          factIndex: fact.factIndex,
          type: ItemType.identification,
          prompt: 'Answer from the source:\n\n${fact.term}',
          answer: fact.definition,
          explanation: _explanation(fact),
          source: fact.source,
          difficulty: difficulty.name,
          topic: fact.topic,
          bloom: bloom.name,
        );
      }
      final masked = ContentAnalyzer.maskTerm(fact.definition, fact.term);

      if (masked.contains('_____')) {
        return StudyItem(
          factIndex: fact.factIndex,
          type: ItemType.identification,
          prompt: 'Fill in the blank from the source:\n\n$masked',
          answer: fact.term,
          explanation: _explanation(fact),
          source: fact.source,
          difficulty: difficulty.name,
          topic: fact.topic,
          bloom: bloom.name,
        );
      }
    }

    if (fact.kind == 'qa') {
      final prompt = bloom == BloomLevel.apply
          ? 'Apply the source to answer:\n\n${fact.term}'
          : 'Use evidence from the source to answer:\n\n${fact.term}';
      return StudyItem(
        factIndex: fact.factIndex,
        type: ItemType.identification,
        prompt: prompt,
        answer: fact.definition,
        explanation: _explanation(fact),
        source: fact.source,
        difficulty: difficulty.name,
        topic: fact.topic,
        bloom: bloom.name,
      );
    }

    final cloze = _keyPhraseCloze(fact);
    if (cloze != null) {
      return StudyItem(
        factIndex: fact.factIndex,
        type: ItemType.identification,
        prompt: switch (bloom) {
          BloomLevel.apply => 'Complete this source statement:\n\n${cloze.$1}',
          BloomLevel.analyze =>
            'Analyse the relationship and complete the source statement:\n\n${cloze.$1}',
          BloomLevel.evaluate =>
            'Use the source as evidence to complete the statement:\n\n${cloze.$1}',
          _ => 'Complete the missing key idea:\n\n${cloze.$1}',
        },
        answer: cloze.$2,
        explanation: _explanation(fact),
        source: fact.source,
        difficulty: difficulty.name,
        topic: fact.topic,
        bloom: bloom.name,
      );
    }

    return StudyItem(
      factIndex: fact.factIndex,
      type: ItemType.identification,
      prompt:
          'Identify the term described by this source note:\n\n${fact.definition}',
      answer: fact.term,
      explanation: _explanation(fact),
      source: fact.source,
      difficulty: difficulty.name,
      topic: fact.topic,
      bloom: bloom.name,
    );
  }

  StudyItem? _buildEnumeration(
    EnumeratedList list,
    QuestionDifficulty difficulty,
    BloomLevel bloom,
    int sequence,
  ) {
    final prompt = switch (bloom) {
      BloomLevel.remember => list.prompt,
      BloomLevel.understand =>
        'From "${list.topic}", ${_lowerFirst(list.prompt)}',
      BloomLevel.apply =>
        'Using what the source lists for "${list.topic}", complete this task: ${_lowerFirst(list.prompt)}',
      BloomLevel.analyze =>
        'Reconstruct this list from "${list.topic}" without looking back: ${_lowerFirst(list.prompt)}',
      BloomLevel.evaluate =>
        'Select and list the items the source gives for "${list.topic}": ${_lowerFirst(list.prompt)}',
      BloomLevel.create =>
        'Without looking back, reproduce the full list from "${list.topic}": ${_lowerFirst(list.prompt)}',
    };
    return StudyItem(
      factIndex: null,
      type: ItemType.enumeration,
      prompt: prompt,
      answer: list.answer,
      explanation:
          'The source lists: ${list.items.join(', ')}. Exact wording may vary, but every item must come from the source.',
      source: list.source,
      difficulty: difficulty.name,
      topic: list.topic,
      bloom: bloom.name,
    );
  }

  List<String>? _termOptions(_Knowledge fact) {
    final candidates = _distractorFacts(fact, forTerms: true);
    if (candidates.length < 3) return null;
    return _shuffle([fact.term, ...candidates.take(3).map((f) => f.term)]);
  }

  List<String>? _definitionOptions(_Knowledge fact) {
    final candidates = _distractorFacts(fact, forTerms: false);
    if (candidates.length < 3) return null;
    return _shuffle([
      fact.definition,
      ...candidates.take(3).map((f) => f.definition),
    ]);
  }

  List<_Knowledge> _distractorFacts(_Knowledge fact, {required bool forTerms}) {
    final correct = forTerms ? fact.term : fact.definition;
    final correctKey = QuestionQualityValidator.normalize(correct);
    final candidates = _scope.where((other) {
      if (identical(other, fact) || other.isStatement) return false;
      final text = forTerms ? other.term : other.definition;
      if (text.trim().length < 3) return false;
      final key = QuestionQualityValidator.normalize(text);
      if (key == correctKey) return false;
      if (key.contains(correctKey) || correctKey.contains(key)) return false;
      final lengthRatio = text.length / math.max(correct.length, 1);
      if (lengthRatio < 0.45 || lengthRatio > 2.2) return false;
      if (!forTerms) {
        final similarity = analysis.similarity(text, correct);
        if (similarity >= 0.62) return false;
      }
      return true;
    }).toList();

    candidates.sort((a, b) {
      final aTopic = a.topic == fact.topic ? 0 : 1;
      final bTopic = b.topic == fact.topic ? 0 : 1;
      if (aTopic != bTopic) return aTopic.compareTo(bTopic);
      final aText = forTerms ? a.term : a.definition;
      final bText = forTerms ? b.term : b.definition;
      return aText.length.compareTo(bText.length);
    });
    final result = <_Knowledge>[];
    final used = <String>{};
    for (final candidate in candidates) {
      final key = QuestionQualityValidator.normalize(
        forTerms ? candidate.term : candidate.definition,
      );
      if (!used.add(key)) continue;
      if (!forTerms &&
          result.any(
            (picked) =>
                analysis.similarity(picked.definition, candidate.definition) >
                0.7,
          )) {
        continue;
      }
      result.add(candidate);
      if (result.length == 3) break;
    }
    result.shuffle(rng);
    return result;
  }

  _Knowledge? _falseDefinitionFor(_Knowledge fact, {required bool hard}) {
    final candidates = _scope.where((other) {
      if (identical(other, fact) || other.isStatement) return false;
      if (other.kind != fact.kind) return false;
      if (other.definition.length > 320) return false;
      if (hard && other.topic == fact.topic) return false;
      return analysis.similarity(other.definition, fact.definition) < 0.55;
    }).toList();
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) {
      final aTopic = a.topic == fact.topic ? 0 : 1;
      final bTopic = b.topic == fact.topic ? 0 : 1;
      return aTopic.compareTo(bTopic);
    });
    return candidates[rng.nextInt(candidates.length)];
  }

  (String, String)? _keyPhraseCloze(_Knowledge fact) {
    final source = fact.source.trim();
    if (source.length < 25) return null;
    final words = analysis.significantWords(source, limit: 12);
    for (final word in words) {
      if (word.length < 5) continue;
      if (QuestionQualityValidator.normalize(word) ==
          QuestionQualityValidator.normalize(fact.term)) {
        continue;
      }
      final regex = RegExp(r'\b' + RegExp.escape(word) + r'\b');
      final matches = regex.allMatches(source).toList();
      if (matches.length != 1) continue;
      final blanked = source.replaceFirst(regex, '_____');
      if (!blanked.contains('_____')) continue;
      if (blanked.split(RegExp(r'\s+')).length < 7) continue;
      return (
        blanked,
        source.substring(matches.first.start, matches.first.end),
      );
    }
    return null;
  }

  List<String> _shuffle(List<String> values) {
    final result =
        values.toSet().where((value) => value.trim().isNotEmpty).toList()
          ..shuffle(rng);
    return result;
  }

  List<_Knowledge> _balancedOrder(List<_Knowledge> source) {
    final groups = <String, List<_Knowledge>>{};
    for (final fact in source) {
      groups.putIfAbsent(fact.topic.toLowerCase(), () => []).add(fact);
    }
    for (final group in groups.values) {
      group.shuffle(rng);
    }
    final ordered = <_Knowledge>[];
    var progressed = true;
    while (progressed) {
      progressed = false;
      for (final group in groups.values) {
        if (group.isEmpty) continue;
        ordered.add(group.removeAt(0));
        progressed = true;
      }
    }
    return ordered;
  }

  List<EnumeratedList> _balancedListOrder(List<EnumeratedList> source) {
    final groups = <String, List<EnumeratedList>>{};
    for (final list in source) {
      groups.putIfAbsent(list.topic.toLowerCase(), () => []).add(list);
    }
    for (final group in groups.values) {
      group.shuffle(rng);
    }
    final ordered = <EnumeratedList>[];
    var progressed = true;
    while (progressed) {
      progressed = false;
      for (final group in groups.values) {
        if (group.isEmpty) continue;
        ordered.add(group.removeAt(0));
        progressed = true;
      }
    }
    return ordered;
  }

  String _explanation(_Knowledge fact, {String prefix = 'From the source:'}) {
    final source = fact.source.trim();
    final excerpt = source.length <= 240
        ? source
        : '${source.substring(0, 237)}...';
    return '$prefix "$excerpt"';
  }

  static String _lowerFirst(String value) =>
      value.isEmpty ? value : value[0].toLowerCase() + value.substring(1);
}
