import '../data/models.dart';
import 'answer_matcher.dart';
import 'content_analysis.dart';
import 'evidence_index.dart';
import 'question_difficulty.dart';
import 'question_quality_validator.dart';

class QuestionBuilder {
  QuestionBuilder(this.analysis, this.facts)
    : _text = [for (final s in analysis.sections) ...s.lines].join('\n');

  final ContentAnalysis analysis;
  final List<Fact> facts;
  final String _text;
  final List<StudyItem> _out = [];
  final Map<ItemType, Map<String, int>> rejections = {};
  final Set<String> _keys = {};
  final Set<String> _signatures = {};
  final Map<QuestionDifficulty, int> _balance = {};
  final Map<Concept, List<String>> _siblingCache = {};
  final Map<Concept, Set<String>> _keywords = {};
  final Map<String, String> _lowered = {};
  final Map<String, bool> _commonWords = {};
  late final Map<String, List<Concept>> _byTopic = analysis.conceptsByTopic;
  late final Map<String, int> _factRows = {
    for (var i = facts.length - 1; i >= 0; i--)
      if (facts[i].kind != 'statement') facts[i].source: i,
  };
  late final Map<String, Concept> _byName = {
    for (final c in _concepts.reversed)
      for (final name in _names(c.term)) _stem(name): c,
  };

  static final _paren = RegExp(r'\s*\(([^)]+)\)');

  static List<String> _names(String term) => [
    term,
    term.replaceAll(_paren, ''),
    for (final m in _paren.allMatches(term)) m.group(1)!,
  ];

  static String _canonical(String term) {
    final short = _paren.firstMatch(term)?.group(1);
    return short != null && RegExp(r'^[A-Z0-9]{2,8}$').hasMatch(short)
        ? short
        : term.replaceAll(_paren, '');
  }

  static final _personNoun = RegExp(
    r'\b(writer|president|leader|adviser|advisor|scientist|author|hero|king|queen|inventor|philosopher|painter|composer|teacher|doctor|founder|senator|governor|physicist|chemist|economist|philosopher|poet|explorer|soldier|revolutionary|reformer|priest|artist|mathematician)\b',
    caseSensitive: false,
  );

  late final List<String> _people = {
    for (final f in analysis.facts)
      if (f.kind == 'agent') f.object,
    for (final c in _concepts)
      if (_isPerson(c)) c.term.replaceAll(_paren, ''),
  }.toList();

  bool _isPerson(Concept c) {
    final head = c.definition
        .split(RegExp(r'\s+(?:of|who|whose|that|which|in|by|from|during)\s+'))
        .first
        .trim();
    return head.split(' ').length <= 6 &&
        _personNoun.hasMatch(head.split(' ').last);
  }

  bool _mentionsAnswer(String name, String answer) {
    final about = _about(name);
    return _names(answer).any((n) {
      final words = analysis.keywords(n);
      return words.isNotEmpty && about.containsAll(words);
    });
  }

  void _reject(ItemType type, String reason) => rejections
      .putIfAbsent(type, () => {})
      .update(reason, (n) => n + 1, ifAbsent: () => 1);

  static final Map<String, String> _keyCache = {};

  late final EvidenceIndex _evidence = EvidenceIndex(analysis);

  List<Concept> get _concepts => analysis.concepts;

  List<StudyItem> build() {
    _keyCache.clear();
    _definitions();
    _factQuestions();
    _comparisonQuestions();
    _qaPairs();
    _contrasts();
    _examples();
    _causes();
    _chains();
    _lists();
    _keyCache.clear();
    return _out;
  }

  static int _variant(String source, int count) =>
      source.codeUnits.fold<int>(0, (a, b) => a + b) % count;

  bool _isBroader(Concept a, Concept b) {
    final own = _words(a);
    return !identical(a, b) &&
        own.isNotEmpty &&
        own.length < _words(b).length &&
        _words(b).containsAll(own);
  }

  static String _kindOf(Concept c) {
    final head = c.definition
        .replaceFirst(RegExp(r'^(a|an|the)\s+', caseSensitive: false), '')
        .split(RegExp(r'\s+'))
        .take(3)
        .join(' ')
        .toLowerCase();
    return RegExp(
          r'\b\w+(ing|tion|sion|ment|sis)\b|\b(increase|decrease|rise|fall|growth|flow|change)\b',
        ).hasMatch(head)
        ? 'process'
        : 'thing';
  }

  static String _verbClass(String verb) => switch (verb) {
    'has' || 'have' => 'has',
    'states that' || 'state that' => 'states',
    'are' || 'were' => 'plural',
    _ => 'single',
  };

  late final Map<String, int> _spread = () {
    final out = <String, int>{};
    for (final words in _statementsAbout.values) {
      for (final w in words) {
        out.update(w, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    return out;
  }();

  final Map<Concept, Set<String>> _rareWords = {};

  Set<String> _distinct(Concept c) => _rareWords.putIfAbsent(
    c,
    () => {
      for (final w in _words(c))
        if ((_spread[w] ?? 0) <= 2) w,
    },
  );

  bool _coversClue(String name, Concept c) {
    final rare = _distinct(c);
    if (rare.isEmpty) return true;
    final own = _about(name);
    return own.where(rare.contains).length * 2 >= rare.length;
  }

  late final Set<Concept> _vague = {
    for (final c in _concepts)
      if (_words(c).length < 2 ||
          _near(_byTopic[c.topic] ?? const [], c).any((o) => _isBroader(c, o)))
        c,
  };

  void _definitions() {
    for (final c in _concepts) {
      if (_has(c.definition, c.term) || _vague.contains(c)) continue;
      const level = QuestionDifficulty.easy;
      final focus = 'def|${_stem(_canonical(c.term))}';
      final term = _lower(c.term);
      final described = _lower(c.definition);
      final named = c.verb != 'has' && c.verb != 'have';
      final v = _variant(c.source, 4);
      final opens = c.source.toLowerCase().indexOf(c.term.toLowerCase());
      final cloze = opens >= 0 && opens <= 4
          ? 'Complete the statement: “_____${c.source.substring(opens + c.term.length)}”'
          : null;
      final past = c.verb == 'was' || c.verb == 'were';
      final states = c.verb.startsWith('state');
      final person = _isPerson(c);
      var mcq = named
          ? [
              'Which term does the material use for $described?',
              'The material describes something as $described. What is it called?',
              'Which of these is $described?',
              cloze ?? 'Which term matches this description: $described?',
            ][v]
          : 'According to the material, which of these has $described?';
      var identify = named
          ? [
              'Identify the term: $described.',
              'Name what the material describes as $described.',
              'What is being described here: $described?',
              cloze ?? 'Give the term for $described.',
            ][v]
          : 'What is described as having $described? (Give the term.)';
      if (states) {
        mcq = 'Which one states that $described?';
        identify = 'Name the principle or rule which states that $described.';
      } else if (person) {
        mcq = 'Who is described as $described?';
        identify = 'Who is described as $described?';
      } else if (past) {
        mcq = 'Which of these matches this description: $described?';
        identify = 'Identify what the material describes as $described.';
      }
      final wrong = [
        for (final name in _siblings(c))
          if (!_coversClue(name, c) && !_mentionsAnswer(name, c.term)) name,
      ];
      _mcq(c.term, mcq, wrong, level, c.source, c.heading, focus);
      _add(
        ItemType.identification,
        level,
        identify,
        c.term,
        c.source,
        c.heading,
        focus,
      );
      _add(
        ItemType.flashcard,
        level,
        states
            ? 'What does the $term state?'
            : past
            ? 'How does the material describe “$term”?'
            : named
            ? 'What does the material mean by “$term”?'
            : 'What does the material say is true of “$term”?',
        c.definition,
        c.source,
        c.heading,
        focus,
      );
      _trueFalse(
        level,
        _flipClaim(c.source) ?? TruthClaim(truth: c.source),
        c.source,
        c.heading,
        focus,
      );
    }
  }

  late final Map<String, String> _phrases = () {
    final out = <String, String>{};
    void add(String name, String source) {
      final key = _stem(name);
      if (key.isEmpty || out.containsKey(key)) return;
      final pattern = RegExp(
        '(?:^|[\\s(])((?:(?:a|an|the)\\s+)?${RegExp.escape(name)})(?![A-Za-z0-9])',
        caseSensitive: false,
      );
      final match = pattern.firstMatch(source.trim());
      if (match == null) {
        out[key] = _cap(name);
        return;
      }
      out[key] = _cap(match.group(1)!.trim());
    }

    for (final c in _concepts) {
      add(c.term, c.source);
    }
    for (final f in analysis.facts) {
      add(f.subject, f.source);
    }
    for (final c in analysis.comparisons) {
      add(c.subject, c.source);
      add(c.other, c.source);
    }
    return out;
  }();

  /// Noun phrase for a comparison term, keeping the article used in the
  /// source ("A cheetah", "An astronomical unit", "Earth").
  String _phrase(String name) => _phrases[_stem(name)] ?? _cap(name);

  static bool _isProcess(String name) =>
      RegExp(r'(tion|sis|sm|ing|ment|ance|ence)$').hasMatch(name.toLowerCase());

  bool _exclusive(FactLink f) =>
      (f.kind == 'date' || f.kind == 'quantity' || f.kind == 'agent') &&
      analysis.facts
              .where(
                (o) =>
                    o.kind == f.kind &&
                    o.unit == f.unit &&
                    _same(o.subject, f.subject),
              )
              .map((o) => _stem(o.object))
              .toSet()
              .length ==
          1;

  void _factQuestions() {
    for (final f in analysis.facts) {
      final at = f.source.indexOf(' ${f.verb} ');
      final subject = _lower(at > 0 ? f.source.substring(0, at) : f.subject);
      final clause = f.source.replaceAll(RegExp(r'[.!\s]+$'), '');
      final rivals = {
        for (final o in _factsByObject[_stem(f.object)] ?? const <FactLink>[])
          if (_same(o.verb, f.verb)) _stem(o.subject),
      };
      final peers = _factPeers(f);
      final objects = _sameKind(f);
      final focus =
          'fact|${_stem(_canonical(f.subject))}|${_stem(f.verb)}|${_stem(f.object)}';
      const level = QuestionDifficulty.easy;
      final singleValued =
          !f.answersObject || f.kind == 'location' || _exclusive(f);

      if (f.answersObject && singleValued) {
        final blank = clause.replaceFirst(f.object, '_____');
        final natural = subject.startsWith(RegExp(r'[a-z]'))
            ? _askObject(f, subject)
            : null;
        final question = natural ?? 'Fill in the blank: “$blank.”';
        _mcq(f.object, question, objects, level, f.source, f.heading, focus);
        _add(
          ItemType.identification,
          level,
          question,
          f.object,
          f.source,
          f.heading,
          focus,
        );
        _add(
          ItemType.flashcard,
          level,
          question,
          f.object,
          f.source,
          f.heading,
          focus,
        );
      } else if (!f.answersObject && rivals.length == 1) {
        final predicate = '${f.verb} ${f.object}';
        final singular = f.number == 'singular';
        final question = [
          'According to the material, which of these $predicate?',
          'Which one does the material say $predicate?',
          if (singular) 'What $predicate, according to the material?',
        ];
        final stem = question[_variant(f.source, question.length)];
        _mcq(f.subject, stem, peers, level, f.source, f.heading, focus);
        _add(
          ItemType.identification,
          level,
          singular && _variant(f.source, 2) == 0
              ? 'What $predicate, according to the material?'
              : 'Fill in the blank: “_____ $predicate.”',
          f.subject,
          f.source,
          f.heading,
          focus,
        );
        _add(
          ItemType.flashcard,
          level,
          'What does the material state about “$subject”?',
          clause,
          f.source,
          f.heading,
          focus,
        );
      }

      if (!singleValued) continue;
      TruthClaim? claim = _flipClaim(clause);
      if (claim == null &&
          f.kind != 'agent' &&
          _exclusive(f) &&
          objects.isNotEmpty) {
        claim = TruthClaim(
          truth: clause,
          right: f.object,
          wrong: objects[_variant(f.source, objects.length)],
        );
      }
      _trueFalse(
        level,
        claim ?? TruthClaim(truth: clause),
        f.source,
        f.heading,
        focus,
      );
      _combine(f, objects, focus);
    }
  }

  void _combine(FactLink f, List<String> objects, String focus) {
    final concept = _byName[_stem(f.subject)];
    if (concept == null ||
        concept.source == f.source ||
        _vague.contains(concept)) {
      return;
    }
    final np = _describe(concept);
    if (np == null ||
        analysis
            .keywords(np)
            .intersection(analysis.keywords('${f.verb} ${f.object}'))
            .isNotEmpty) {
      return;
    }
    const level = QuestionDifficulty.medium;
    final evidence = '${concept.source}\n${f.source}';
    final predicate = '${f.verb} ${f.object}';

    if (f.answersObject) {
      final ask = _askObject(f, 'it');
      if (ask != null && (f.kind == 'location' || _exclusive(f))) {
        final question = 'Consider $np. $ask';
        _mcq(f.object, question, objects, level, evidence, f.heading, focus);
        _add(
          ItemType.identification,
          level,
          question,
          f.object,
          evidence,
          f.heading,
          focus,
        );
        _add(
          ItemType.flashcard,
          level,
          question,
          f.object,
          evidence,
          f.heading,
          focus,
        );
      }
    } else {
      final others = [
        for (final o in _topicFacts(f))
          if (!o.answersObject &&
              !_same(o.subject, f.subject) &&
              o.number == f.number)
            '${o.verb} ${o.object}',
      ];
      final question =
          'Think of $np. Which of these does the material also state about it?';
      _mcq(predicate, question, others, level, evidence, f.heading, focus);
      _add(
        ItemType.flashcard,
        level,
        question,
        predicate,
        evidence,
        f.heading,
        focus,
      );
    }

    final truth = '${_cap(np)} $predicate';
    final anchors = [
      [concept.term, concept.definition],
      [f.subject, f.object],
    ];
    var claim = TruthClaim(truth: truth, anchors: anchors);
    if (f.kind != 'agent' && _exclusive(f) && objects.isNotEmpty) {
      claim = TruthClaim(
        truth: truth,
        right: f.object,
        wrong: objects.first,
        anchors: anchors,
      );
    } else {
      final flipped = _flipClaim(predicate);
      if (flipped != null) {
        claim = TruthClaim(
          truth: truth,
          right: flipped.right,
          wrong: flipped.wrong,
          anchors: anchors,
        );
      }
    }
    _trueFalse(level, claim, evidence, f.heading, focus);
  }

  String? _askObject(FactLink f, String subject) {
    final aux = f.number == 'plural' ? 'do' : 'does';
    switch (f.kind) {
      case 'agent':
        final past = f.verb.split(' ')[1];
        return 'According to the material, who ${past == 'written' ? 'wrote' : past} $subject?';
      case 'location':
        if (f.verb.startsWith('take')) {
          return 'According to the material, where $aux $subject take place?';
        }
        if (f.verb.startsWith('occur') || f.verb.startsWith('happen')) {
          return 'According to the material, where $aux $subject ${f.verb.startsWith('occur') ? 'occur' : 'happen'}?';
        }
        final be = f.number == 'plural' ? 'are' : 'is';
        return 'According to the material, where $be $subject ${f.verb.split(' ').skip(1).join(' ').replaceFirst(RegExp(r' (in|on|at|inside|within)$'), '')}?';
      case 'date':
        final words = f.verb.split(' ');
        return 'According to the material, when ${words.first} $subject ${words[1]}?';
      case 'quantity':
        return 'According to the material, how many ${f.unit} $aux $subject have?';
    }
    return null;
  }

  late final Map<String, List<FactLink>> _factsByTopic = _group(
    analysis.facts,
    (f) => _topicOf(f.heading),
  );
  late final Map<String, List<FactLink>> _factsByObject = _group(
    analysis.facts,
    (f) => _stem(f.object),
  );
  late final Map<String, List<FactLink>> _factsByKind = _group(
    analysis.facts,
    (f) => f.kind == 'quantity' ? 'quantity ${f.unit}' : f.kind,
  );

  static Map<String, List<FactLink>> _group(
    List<FactLink> facts,
    String Function(FactLink) key,
  ) {
    final out = <String, List<FactLink>>{};
    for (final f in facts) {
      out.putIfAbsent(key(f), () => []).add(f);
    }
    return out;
  }

  Iterable<FactLink> _neighbours(FactLink f, List<FactLink> list) {
    final at = list.indexOf(f);
    return list.skip(at < 30 ? 0 : at - 30).take(60);
  }

  Iterable<FactLink> _topicFacts(FactLink f) =>
      _neighbours(f, _factsByTopic[_topicOf(f.heading)] ?? const []);

  late final Map<String, Set<String>> _statementsAbout = () {
    final out = <String, Set<String>>{};
    void add(String name, String text) =>
        out.putIfAbsent(_stem(name), () => {}).addAll(analysis.keywords(text));
    for (final c in _concepts) {
      add(c.term, c.definition);
    }
    for (final f in analysis.facts) {
      add(f.subject, f.object);
    }
    return out;
  }();

  Set<String> _about(String name) => _statementsAbout[_stem(name)] ?? const {};

  List<String> _factPeers(FactLink f) {
    final taken = {
      for (final o in _factsByObject[_stem(f.object)] ?? const <FactLink>[])
        _stem(o.subject),
      for (final o in _topicFacts(f))
        if (_overlaps(o.object, f.object)) _stem(o.subject),
    };
    final names = <String>{
      for (final o in _topicFacts(f))
        if (o.number == f.number && o.kind == f.kind) o.subject,
      for (final c in _near(_byTopic[_topicOf(f.heading)] ?? const [], null))
        if (_isPlural(c) == (f.number == 'plural')) c.term,
    };
    final out = <String>[];
    for (final name in names) {
      if (!_overlaps(name, f.subject) &&
          _isProcess(name) == _isProcess(f.subject) &&
          !taken.contains(_stem(name)) &&
          _about(name).intersection(analysis.keywords(f.object)).isEmpty &&
          !_mentionsAnswer(name, f.subject) &&
          !_has(f.object, name)) {
        out.add(name);
        if (out.length == 8) break;
      }
    }
    return out;
  }

  List<String> _sameKind(FactLink f) {
    if (!f.answersObject) return const [];
    if (f.kind == 'agent') {
      final own = {
        for (final o in analysis.facts)
          if (o.kind == 'agent' && _same(o.subject, f.subject)) _stem(o.object),
      };
      return [
        for (final name in _people)
          if (!own.contains(_stem(name)) && !_overlaps(name, f.object)) name,
      ];
    }
    final values = <String>[];
    final all =
        _factsByKind[f.kind == 'quantity' ? 'quantity ${f.unit}' : f.kind] ??
        const <FactLink>[];
    for (final o in [
      ..._topicFacts(f).where((o) => o.kind == f.kind && o.unit == f.unit),
      ..._neighbours(f, all),
    ]) {
      if (_overlaps(o.object, f.object) ||
          values.any((v) => _same(v, o.object))) {
        continue;
      }
      if (_same(o.subject, f.subject) && f.kind == 'location') continue;
      values.add(o.object);
      if (values.length == 6) break;
    }
    return values;
  }

  void _comparisonQuestions() {
    final links = analysis.comparisons;
    for (final c in links) {
      final clause = c.source.replaceAll(RegExp(r'[.!\s]+$'), '');
      final focus = 'compare|${_stem(c.subject)}|${_stem(c.other)}';
      final reversed =
          '${_cap(c.otherPhrase)} is ${c.word} than ${_lower(c.subjectPhrase)}';
      _trueFalse(
        QuestionDifficulty.medium,
        TruthClaim(
          truth: clause,
          right: clause,
          wrong: reversed,
          anchors: [
            [c.subject, c.other],
          ],
        ),
        c.source,
        c.heading,
        focus,
      );
      if (links
              .where((o) => o.word == c.word && _same(o.other, c.other))
              .length ==
          1) {
        final ask =
            'According to the material, what is ${c.word} than ${_lower(c.otherPhrase)}?';
        _add(
          ItemType.identification,
          QuestionDifficulty.medium,
          ask,
          c.subject,
          c.source,
          c.heading,
          focus,
        );
        _add(
          ItemType.flashcard,
          QuestionDifficulty.medium,
          ask,
          c.subject,
          c.source,
          c.heading,
          focus,
        );
      }
      for (final next in links) {
        if (next.scale != c.scale ||
            !_same(c.lesser, next.greater) ||
            _same(c.greater, next.lesser) ||
            links.any(
              (o) =>
                  (_same(o.subject, c.greater) &&
                      _same(o.other, next.lesser)) ||
                  (_same(o.other, c.greater) && _same(o.subject, next.lesser)),
            )) {
          continue;
        }
        final word = ComparisonLink.scales.entries
            .firstWhere((e) => e.value == (c.scale, true))
            .key;
        final top = _phrase(c.greater);
        final bottom = _phrase(next.lesser);
        final truth = '$top is $word than ${_lower(bottom)}';
        _trueFalse(
          QuestionDifficulty.hard,
          TruthClaim(
            truth: truth,
            right: truth,
            wrong: '$bottom is $word than ${_lower(top)}',
            anchors: [
              [c.greater, c.lesser],
              [next.greater, next.lesser],
            ],
          ),
          '${c.source}\n${next.source}',
          c.heading,
          'compare|${_stem(c.greater)}|${_stem(next.lesser)}',
          [c.lesser],
        );
      }
    }
  }

  void _qaPairs() {
    for (final q in analysis.qaPairs) {
      const level = QuestionDifficulty.easy;
      final focus = 'qa|${_key(q.question)}';
      _add(
        ItemType.flashcard,
        level,
        q.question,
        q.answer,
        q.source,
        q.heading,
        focus,
      );
      if (q.answer.split(' ').length <= 6) {
        _add(
          ItemType.identification,
          level,
          q.question,
          q.answer,
          q.source,
          q.heading,
          focus,
        );
      }
    }
  }

  /// Contrast predicates copied from "differs from ... in that ..." can start
  /// with the subject ("weather describes ..."). Strip the repeated subject so
  /// "Unlike climate, weather describes ..." does not become
  /// "Unlike climate, weather weather describes ...".
  static String _contrastPredicate(Contrast c) {
    final predicate = c.predicate.trim();
    final pattern = RegExp(
      '^${RegExp.escape(c.subject.trim())}\\b[\\s,]*',
      caseSensitive: false,
    );
    final stripped = predicate.replaceFirst(pattern, '').trim();
    return stripped.isEmpty ? predicate : stripped;
  }

  void _contrasts() {
    const medium = QuestionDifficulty.medium;
    for (final c in analysis.contrasts) {
      final answer = _named(c.subject);
      final other = _lower(c.other);
      final subject = _lower(c.subject);
      final predicate = _contrastPredicate(c);
      final focus = 'contrast|${_stem(c.subject)}|${_stem(c.other)}';
      final unique =
          analysis.contrasts
              .where(
                (o) =>
                    _same(o.other, c.other) &&
                    _sameIdea(o.predicate, c.predicate),
              )
              .length ==
          1;
      if (unique) {
        _add(
          ItemType.identification,
          medium,
          'Complete the comparison: “Unlike $other, _____ $predicate.”',
          answer,
          c.source,
          c.heading,
          focus,
        );
      }
      _trueFalse(
        medium,
        TruthClaim(
          truth: 'Unlike $other, $subject $predicate',
          right: '$other, $subject',
          wrong: '$subject, $other',
          anchors: [
            [c.other, c.subject, predicate],
          ],
        ),
        c.source,
        c.heading,
        focus,
      );
      _add(
        ItemType.flashcard,
        medium,
        'How does $subject differ from $other?',
        c.source,
        c.source,
        c.heading,
        focus,
      );

      final known = _concept(c.other);
      final np = known == null || _vague.contains(known)
          ? null
          : _describe(known);
      if (!unique || known == null || np == null) continue;
      final evidence = '${known.source}\n${c.source}';
      final question =
          'Consider $np. The material contrasts it with another concept that $predicate. Which concept is that?';
      _add(
        ItemType.identification,
        medium,
        question,
        answer,
        evidence,
        c.heading,
        focus,
      );
    }
  }

  void _examples() {
    const medium = QuestionDifficulty.medium;
    const hard = QuestionDifficulty.hard;
    for (final e in analysis.examples) {
      final concept = _concept(e.concept);
      final name = concept?.term ?? e.concept;
      final example = _lower(e.example);
      if (_has(e.example, name)) continue;
      if (analysis.examples.any(
        (o) => _same(o.example, e.example) && !_same(o.concept, e.concept),
      )) {
        continue;
      }
      final focus = 'example|${_stem(e.example)}';
      final siblings = <String>{
        for (final o in analysis.examples)
          if (!_same(o.concept, e.concept)) _named(o.concept),
        for (final peer in _peers(name))
          if (_lower(peer).split(' ').last == _lower(name).split(' ').last)
            peer,
      }.toList();
      final prompt = [
        'The material gives “$example” as an example. What is it an example of?',
        'According to the material, “$example” illustrates which concept?',
      ][_variant('${e.source}$example', 2)];
      _mcq(name, prompt, siblings, medium, e.source, e.heading, focus);
      _add(
        ItemType.identification,
        medium,
        prompt,
        name,
        e.source,
        e.heading,
        focus,
      );

      final rival = analysis.contrasts
          .where((c) => _same(c.subject, name) || _same(c.other, name))
          .map((c) => _same(c.subject, name) ? c.other : c.subject)
          .firstOrNull;
      final plural = RegExp(r'[^siu]s$').hasMatch(e.example);
      final link = plural ? 'are examples of' : 'is an example of';
      _trueFalse(
        medium,
        TruthClaim(
          truth: '${_cap(e.example)} $link ${_lower(name)}',
          right: rival == null ? null : _lower(name),
          wrong: rival == null ? null : _lower(rival),
          anchors: [
            [e.example, e.concept],
          ],
        ),
        e.source,
        e.heading,
        focus,
      );

      for (final c in analysis.contrasts.where((c) => _same(c.subject, name))) {
        final evidence = '${e.source}\n${c.source}';
        final bridge = [e.concept];
        final truth = '${_cap(e.example)} ${c.predicate}';
        final flipped = _flipClaim(c.predicate);
        _trueFalse(
          hard,
          TruthClaim(
            truth: truth,
            right: flipped?.right,
            wrong: flipped?.wrong,
            anchors: [
              [e.example, e.concept],
              [c.subject, c.predicate],
            ],
          ),
          evidence,
          e.heading,
          focus,
          bridge,
        );
        final ask =
            'The material gives $example as an example of a certain concept. Which concept does it contrast with that one?';
        final opposite = _named(c.other);
        _add(
          ItemType.identification,
          medium,
          ask,
          opposite,
          evidence,
          e.heading,
          'contrast|${_stem(e.concept)}|${_stem(c.other)}',
        );
      }
    }
  }

  void _causes() {
    const medium = QuestionDifficulty.medium;
    const hard = QuestionDifficulty.hard;
    for (final link in analysis.causes) {
      final cause = _lower(link.cause);
      final effect = _lower(link.effect);
      final focus = 'cause|${_key(link.source)}';
      final single = !analysis.causes.any(
        (o) =>
            _key(o.cause) == _key(link.cause) &&
            _key(o.effect) != _key(link.effect),
      );
      final distractors = <String>[
        ..._variants(effect),
        for (final other in analysis.causes)
          if (other.source != link.source &&
              !_sameIdea(other.effect, effect) &&
              !_sameIdea(other.effect, link.cause) &&
              analysis.similarity(other.effect, link.cause) < 0.6)
            _lower(other.effect),
        if (link.conditional)
          for (final other in analysis.causes)
            if (other.conditional &&
                _sameTopic(other.heading, link.heading) &&
                _key(other.cause) != _key(link.cause) &&
                analysis.similarity(other.cause, link.cause) >= 0.5 &&
                !_sameIdea(other.effect, effect))
              _lower(other.effect),
      ];
      final ask = link.conditional
          ? 'According to the material, what happens when $cause?'
          : 'According to the material, what is a result of $cause?';
      if (single) {
        _mcq(
          effect,
          ask,
          distractors,
          medium,
          link.source,
          link.heading,
          focus,
        );
        _add(
          ItemType.flashcard,
          medium,
          ask,
          link.effect,
          link.source,
          link.heading,
          focus,
        );
      }
      final truth = link.conditional
          ? 'When $cause, $effect'
          : link.source.replaceAll(RegExp(r'[.!\s]+$'), '');
      final flipped = link.conditional && single ? _flipClaim(effect) : null;
      _trueFalse(
        medium,
        TruthClaim(
          truth: truth,
          right: flipped?.right,
          wrong: flipped?.wrong,
          anchors: [
            [link.cause, link.effect],
          ],
        ),
        link.source,
        link.heading,
        focus,
      );

      if (!link.conditional ||
          analysis.causes.any(
            (o) =>
                _key(o.effect) == _key(link.effect) &&
                _key(o.cause) != _key(link.cause),
          )) {
        continue;
      }
      for (final c in _concepts) {
        if (!_has(link.cause, c.term)) continue;
        final whole = RegExp(
          '(?:\\b(?:a|an|the)\\s+|^)${RegExp.escape(c.term)}\\b',
          caseSensitive: false,
        );
        if (!whole.hasMatch(link.cause)) continue;
        final masked = link.cause.replaceFirst(whole, '_____');
        _add(
          ItemType.identification,
          medium,
          'You observe that $effect. Using the material, complete the condition that explains it: “${_cap(masked)}”.',
          c.term,
          link.source,
          link.heading,
          focus,
        );

        final np = _vague.contains(c) ? null : _describe(c);
        if (np == null || !single) continue;
        final scenario = _lower(link.cause.replaceFirst(whole, np));
        final evidence = '${c.source}\n${link.source}';
        final bridge = [c.term];
        final question =
            'Scenario: $scenario. Based on the material, what should you expect?';
        _mcq(
          effect,
          question,
          distractors,
          hard,
          evidence,
          link.heading,
          focus,
          bridge,
        );
        _trueFalse(
          hard,
          TruthClaim(
            truth: 'If $scenario, then $effect',
            right: flipped?.right,
            wrong: flipped?.wrong,
            anchors: [
              [c.term, c.definition],
              [c.term, link.effect],
            ],
          ),
          evidence,
          link.heading,
          focus,
          bridge,
        );
        _add(
          ItemType.flashcard,
          hard,
          question,
          link.effect,
          evidence,
          link.heading,
          focus,
          bridge: bridge,
        );
        break;
      }
    }
  }

  bool _follows(CauseLink start, String effect) {
    final reached = [start.effect];
    for (var i = 0; i < reached.length && i < 12; i++) {
      for (final link in analysis.causes) {
        if (_sameIdea(reached[i], link.cause) &&
            !reached.contains(link.effect)) {
          reached.add(link.effect);
        }
      }
    }
    return reached.any((value) => _sameIdea(value, effect));
  }

  void _chains() {
    const hard = QuestionDifficulty.hard;
    for (final first in analysis.causes) {
      for (final second in analysis.causes) {
        if (first.source == second.source ||
            !_sameTopic(first.heading, second.heading) ||
            !_sameIdea(first.effect, second.cause) ||
            _sameIdea(first.cause, second.effect)) {
          continue;
        }
        final a = _lower(first.cause);
        final c = _lower(second.effect);
        final evidence = '${first.source}\n${second.source}';
        final focus = 'chain|${_key(a)}|${_key(c)}';
        final bridge = [
          second.cause.length <= first.effect.length
              ? second.cause
              : first.effect,
        ];
        final ask =
            'Following the chain of effects in the material, what can $a eventually lead to?';
        _mcq(
          c,
          ask,
          [
            ..._variants(c),
            for (final other in analysis.causes)
              if (_sameTopic(other.heading, first.heading) &&
                  !_has(other.effect, first.cause) &&
                  !_sameIdea(other.effect, c) &&
                  !_follows(first, other.effect))
                _lower(other.effect),
          ],
          hard,
          evidence,
          first.heading,
          focus,
          bridge,
        );
        _trueFalse(
          hard,
          TruthClaim(
            truth: '${_cap(a)} can indirectly lead to $c',
            anchors: [
              [first.cause, first.effect],
              [second.cause, second.effect],
            ],
          ),
          evidence,
          first.heading,
          focus,
          bridge,
        );
        _add(
          ItemType.flashcard,
          hard,
          ask,
          second.effect,
          evidence,
          first.heading,
          focus,
          bridge: bridge,
        );
      }
    }
  }

  void _lists() {
    for (final list in analysis.enumerations) {
      if (!list.exhaustive) continue;
      final subject = _listSubject(list);
      final count = list.items.length;
      if (list.items.map(_key).toSet().length != count) continue;
      final examples = analysis.examples.any((e) => e.source == list.source);
      final classified =
          subject != null &&
          const {
            'types',
            'kinds',
            'categories',
            'classes',
          }.contains(subject.$1);
      final base = subject == null
          ? 'The material lists $count items after “${_leadOf(list)}”. Name them'
          : 'List the $count ${subject.$1} ${subject.$3} ${subject.$2}';
      if (examples && subject == null) continue;
      _add(
        ItemType.enumeration,
        list.ordered || classified
            ? QuestionDifficulty.medium
            : QuestionDifficulty.easy,
        list.ordered
            ? '$base in the correct order.'
            : '$base given in the material.',
        list.answer,
        list.source,
        list.heading,
        'list|${_key(list.answer)}',
        options: list.ordered ? const ['ordered'] : const [],
      );
      if (!list.ordered) continue;
      final label = subject == null
          ? 'the sequence under “${list.topic}”'
          : 'the ${subject.$1} ${subject.$3} ${subject.$2}';
      for (var i = 0; i + 1 < count; i++) {
        final ask = 'In $label, what comes immediately after ${list.items[i]}?';
        final next = list.items[i + 1];
        final focus = 'seq|${_key(list.answer)}|$i';
        const medium = QuestionDifficulty.medium;
        _mcq(
          next,
          ask,
          [
            for (var j = 0; j < count; j++)
              if (j != i && j != i + 1) list.items[j],
          ],
          medium,
          list.source,
          list.heading,
          focus,
        );
        _add(
          ItemType.identification,
          medium,
          ask,
          next,
          list.source,
          list.heading,
          focus,
        );
        final truth =
            'In $label, $next comes immediately after ${list.items[i]}';
        _trueFalse(
          medium,
          TruthClaim(
            truth: truth,
            right: count > 2
                ? '$next comes immediately after ${list.items[i]}'
                : null,
            wrong: count > 2
                ? '${list.items[i]} comes immediately after $next'
                : null,
            anchors: [
              [list.items[i], next],
            ],
          ),
          list.source,
          list.heading,
          focus,
        );
      }
    }
  }

  String _leadOf(EnumeratedList list) {
    var lead = list.source.split(':').first.trim();
    final first = lead.indexOf(list.items.first);
    if (first > 0) lead = lead.substring(0, first).trim();
    return first == 0 ? list.topic : lead;
  }

  (String, String, String)? _listSubject(EnumeratedList list) {
    final m = RegExp(
      r'\b(types|kinds|categories|classes|stages|steps|phases|parts|components|functions|characteristics|causes|effects|states|conditions|layers|levels|features|properties|elements|principles|rules|advantages|examples) (of|for) ([^:,.]+?)(?=\s+(?:are|include)\b|[:,.]|$)',
      caseSensitive: false,
    ).firstMatch('${list.source.split(':').first}:');
    if (m == null) return null;
    final object = m
        .group(3)!
        .replaceFirst(RegExp(r'\s+in order\s*$', caseSensitive: false), '')
        .trim();
    return (m.group(1)!.toLowerCase(), object, m.group(2)!);
  }

  void _mcq(
    String answer,
    String prompt,
    List<String> pool,
    QuestionDifficulty difficulty,
    String source,
    String heading,
    String focus, [
    List<String> bridge = const [],
  ]) {
    final options = <String>[answer];
    for (final value in pool) {
      if (options.length == 4) break;
      final candidate = value.trim();
      if (candidate.isEmpty) continue;
      if (_names(candidate).any((name) => _has(prompt, name)) ||
          options.any(
            (o) =>
                _key(o) == _key(candidate) ||
                AnswerMatcher.equivalent(o, candidate) ||
                (_short(o) && _overlaps(o, candidate)),
          )) {
        continue;
      }
      options.add(candidate);
    }
    if (options.length < 4) {
      _reject(ItemType.multipleChoice, 'choices');
      return;
    }
    _add(
      ItemType.multipleChoice,
      difficulty,
      prompt,
      answer,
      source,
      heading,
      focus,
      options: options,
      bridge: bridge,
    );
  }

  static bool _short(String v) => v.split(' ').length <= 4;

  void _trueFalse(
    QuestionDifficulty difficulty,
    TruthClaim claim,
    String source,
    String heading,
    String focus, [
    List<String> bridge = const [],
  ]) {
    String tidy(String v) => '${_cap(v.replaceAll(RegExp(r'[.!\s]+$'), ''))}.';
    var chosen = claim;
    final balance = _balance[difficulty] ?? 0;
    if (claim.wrong != null && balance < 0) {
      chosen = TruthClaim(truth: claim.truth, anchors: claim.anchors);
    }
    if (!QuestionQualityValidator.verifyTruth(chosen, source, _text)) return;
    final lie = chosen.wrong != null;
    final added = _add(
      ItemType.trueFalse,
      difficulty,
      'True or False: ${tidy(chosen.statement)}',
      lie ? 'False' : 'True',
      source,
      heading,
      focus,
      options: const ['True', 'False'],
      correction: lie ? tidy(chosen.truth) : null,
      error: lie
          ? 'Error: “${chosen.wrong}” should be “${chosen.right}”.'
          : null,
      bridge: bridge,
      anchors: chosen.anchors,
    );
    if (added) _balance[difficulty] = balance + (lie ? -1 : 1);
  }

  bool _add(
    ItemType type,
    QuestionDifficulty difficulty,
    String prompt,
    String answer,
    String source,
    String heading,
    String focus, {
    List<String> options = const [],
    String? correction,
    String? error,
    List<String> bridge = const [],
    List<List<String>> anchors = const [],
  }) {
    const normalize = QuestionQualityValidator.normalize;
    final objective = focus.split('|').first;
    final level = QuestionDifficultyService.assess(
      objective: objective,
      passages: source.split('\n').toSet().length,
      infers: bridge.isNotEmpty,
      sequenced:
          type == ItemType.enumeration &&
          difficulty == QuestionDifficulty.medium,
    );
    if (type == ItemType.multipleChoice || type == ItemType.identification) {
      answer = _cap(answer);
      options = [for (final o in options) _cap(o)];
    }
    final answerKey = normalize(answer);
    final signature = '${type.key}|${normalize(prompt)}|$answerKey';
    if (_signatures.contains(signature)) return false;
    final key = '${type.key}|${level.name}|$focus|$answerKey';
    if (_keys.contains(key)) return false;
    if (!_evidence.supports(type, source, answer)) {
      _reject(type, 'evidence');
      return false;
    }
    final proof = anchors.isEmpty
        ? ''
        : '\nProof: ${anchors.map((group) => group.join(' + ')).join(' | ')}';
    final quoted =
        'Why: ${_why(objective, level)}\n'
        'Found in: ${_evidence.citation(source)}.\n'
        'The source says: “${source.replaceAll('\n', '” and “')}”';
    final item = StudyItem(
      factIndex: _factRows[source.split('\n').first],
      type: type,
      prompt: prompt,
      answer: answer,
      options: options,
      explanation: (type != ItemType.trueFalse
              ? quoted
              : correction == null
              ? 'True. $quoted'
              : 'False. $error\nCorrect statement: $correction\n$quoted') +
          proof,
      source: source,
      difficulty: level.name,
      topic: _topicOf(heading),
      bloom: switch (level) {
        QuestionDifficulty.easy => BloomLevel.remember.name,
        QuestionDifficulty.medium => BloomLevel.apply.name,
        _ => BloomLevel.analyze.name,
      },
      focus: focus,
      weight: _importance(focus),
    );
    final refusal = QuestionQualityValidator.rejection(
      item,
      bridge: bridge,
      analysis: analysis,
      corpus: _text,
    );
    if (refusal != null) {
      _reject(type, refusal);
      return false;
    }
    _keys.add(key);
    _signatures.add(signature);
    _out.add(item);
    return true;
  }

  late final List<String> _sentences = [
    for (final line in _text.split('\n')) ' ${_key(line)} ',
  ];
  final Map<String, int> _weights = {};

  int _importance(String focus) {
    final parts = focus.split('|');
    if (parts.length < 2) return 0;
    final concept = parts[1];
    return _weights.putIfAbsent(
      concept,
      () => _sentences.where((s) => s.contains(' $concept')).length.clamp(0, 9),
    );
  }

  static String _why(String objective, QuestionDifficulty level) {
    if (level == QuestionDifficulty.hard) {
      return 'It follows from linking the two source statements below.';
    }
    return switch (objective) {
      'def' => 'This is how the material defines the concept.',
      'cause' => 'The material links this cause or condition to this outcome.',
      'contrast' => 'The material sets these two concepts apart on this point.',
      'compare' => 'The material ranks these two in this order.',
      'example' => 'The material names this as an example of the concept.',
      'seq' || 'list' => 'This follows the list given in the material.',
      _ => 'The material states this directly.',
    };
  }

  static const _antonyms = [
    ['volatile', 'non-volatile'],
    ['connection-oriented', 'connectionless'],
    ['higher', 'lower'],
    ['increases', 'decreases'],
    ['increase', 'decrease'],
    ['identical', 'different'],
    ['enters the', 'leaves the'],
    ['swell', 'shrink'],
    ['does not require', 'requires'],
    ['do not require', 'require'],
  ];

  static RegExp _word(String w) => RegExp('(?<![\\w-])$w(?![\\w-])');

  static List<(String, String)> _flips(String text) {
    final out = <(String, String)>[];
    for (final pair in _antonyms) {
      final hasA = _word(pair[0]).hasMatch(text);
      final hasB = _word(pair[1]).hasMatch(text);
      if (hasA == hasB) continue;
      out.add(hasA ? (pair[0], pair[1]) : (pair[1], pair[0]));
    }
    return out;
  }

  static TruthClaim? _flipClaim(String text) {
    final found = _flips(text).firstOrNull;
    return found == null
        ? null
        : TruthClaim(truth: text, right: found.$1, wrong: found.$2);
  }

  static List<String> _variants(String text) {
    var out = <String>[text];
    for (final (right, wrong) in _flips(text).take(2)) {
      out = [...out, for (final v in out) v.replaceFirst(_word(right), wrong)];
    }
    return out.sublist(1);
  }

  Concept? _concept(String name) => _byName[_stem(name)];

  String _named(String name) => _concept(name)?.term ?? _cap(name);

  List<String> _peers(String name) {
    final c = _concept(name);
    return c == null ? const [] : _siblings(c);
  }

  List<String> _siblings(Concept c) =>
      _siblingCache.putIfAbsent(c, () => _rankSiblings(c));

  Iterable<Concept> _near(List<Concept> list, Concept? c) {
    final at = c == null ? 0 : list.indexOf(c);
    return list.skip(at < 30 ? 0 : at - 30).take(60);
  }

  Set<String> _words(Concept c) =>
      _keywords.putIfAbsent(c, () => analysis.keywords(c.definition));

  List<String> _rankSiblings(Concept c) {
    final scored = <(double, String)>[];
    for (final o in {
      ..._near(_byTopic[c.topic] ?? const [], c),
      ..._near(_concepts, c),
    }) {
      if (identical(o, c) ||
          _verbClass(o.verb) != _verbClass(c.verb) ||
          _isPerson(o) != _isPerson(c) ||
          _overlaps(o.term, c.term) ||
          _has(o.definition, c.term) ||
          _has(c.definition, o.term) ||
          _isBroader(o, c) ||
          _isBroader(c, o)) {
        continue;
      }
      final shared = _words(o).intersection(_words(c)).length;
      final union = _words(o).length + _words(c).length - shared;
      final likeness = union == 0 ? 0.0 : shared / union;
      if (likeness >= 0.8) continue;
      final sameTopic = o.topic == c.topic;
      final kind = _kindOf(o) == _kindOf(c) ? 0.5 : 0;
      scored.add((
        (sameTopic ? 1 : 0) + kind + likeness + (sameTopic ? 0 : 0.05),
        o.term,
      ));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final s in scored) s.$2];
  }

  String? _describe(Concept c) {
    final definition = _lower(c.definition);
    String? phrase;
    if (c.verb == 'has') {
      final words = c.term.split(' ');
      if (words.length > 1) {
        phrase = '${_article(words.last)} ${words.last} that has $definition';
      }
    } else if (RegExp(r'^(a|an|the) ').hasMatch(definition)) {
      phrase = definition;
    }
    return phrase == null || _has(phrase, c.term) ? null : phrase;
  }

  bool _isPlural(Concept c) => c.verb == 'are' || c.verb == 'have';

  static String _key(String v) =>
      _keyCache.putIfAbsent(v, () => QuestionQualityValidator.normalize(v));
  static String _stem(String v) => _key(v).replaceFirst(RegExp(r's$'), '');
  static bool _same(String a, String b) => _stem(a) == _stem(b);

  static bool _has(String text, String phrase) =>
      _key(phrase).isNotEmpty &&
      ' ${_key(text)} '.contains(' ${_key(phrase)} ');

  static bool _overlaps(String a, String b) => _has(a, b) || _has(b, a);

  static String _topicOf(String heading) =>
      heading.trim().isEmpty ? 'General' : heading.trim();

  static bool _sameTopic(String a, String b) => _topicOf(a) == _topicOf(b);

  bool _sameIdea(String a, String b) => analysis.similarity(a, b) >= 0.6;

  String _lower(String v) => _lowered.putIfAbsent(v, () => _lowerUncached(v));

  String _lowerUncached(String v) {
    final t = v.trim().replaceAll(RegExp(r'[.\s]+$'), '');
    if (t.isEmpty) return t;
    final word = t.split(' ').first.toLowerCase();
    final common =
        const {'a', 'an', 'the', 'when', 'water', 'cells'}.contains(word) ||
        RegExp(r'^[a-z]+(tion|sion|ment|ity|ing)$').hasMatch(word) ||
        _commonWords.putIfAbsent(
          word,
          () =>
              RegExp('(?<![.!?]\\s)\\b${RegExp.escape(word)}\\b')
                  .hasMatch(_text),
        );
    return common ? t[0].toLowerCase() + t.substring(1) : t;
  }

  static String _cap(String v) =>
      v.isEmpty ? v : v[0].toUpperCase() + v.substring(1);
  static String _article(String v) =>
      RegExp(r'^[aeiou]', caseSensitive: false).hasMatch(v) ? 'an' : 'a';
}
