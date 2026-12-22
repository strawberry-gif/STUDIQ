import 'dart:math' as math;

class ContentAnalysis {
  ContentAnalysis({
    required this.sections,
    required this.concepts,
    required this.qaPairs,
    required this.statements,
    required this.enumerations,
    required this.keywordWeights,
    this.causes = const [],
    this.contrasts = const [],
    this.examples = const [],
    this.facts = const [],
    this.comparisons = const [],
  });

  final List<ComparisonLink> comparisons;

  final List<FactLink> facts;

  final List<CauseLink> causes;
  final List<Contrast> contrasts;
  final List<ExampleLink> examples;

  final List<ContentSection> sections;
  final List<Concept> concepts;
  final List<QaPair> qaPairs;
  final List<Statement> statements;
  final List<EnumeratedList> enumerations;
  final Map<String, double> keywordWeights;

  List<String> get headings => [
    for (final section in sections)
      if (section.heading.trim().isNotEmpty) section.heading.trim(),
  ];

  List<String> get topics {
    final values = <String>[];
    final seen = <String>{};
    for (final concept in concepts) {
      final topic = concept.topic;
      if (topic.isEmpty || !seen.add(topic.toLowerCase())) continue;
      values.add(topic);
    }
    return values;
  }

  Map<String, List<Concept>> get conceptsByTopic {
    final out = <String, List<Concept>>{};
    for (final concept in concepts) {
      out.putIfAbsent(concept.topic, () => []).add(concept);
    }
    return out;
  }

  double similarity(String a, String b) {
    final left = keywords(a);
    final right = keywords(b);
    if (left.isEmpty || right.isEmpty) return 0;
    final shared = left.intersection(right).length;
    final union = left.union(right).length;
    return union == 0 ? 0 : shared / union;
  }

  Set<String> keywords(String text) {
    final terms = text
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9\u00C0-\u024F]+'))
        .where(
          (term) =>
              term.length > 2 && !ContentAnalyzer._stopWords.contains(term),
        );
    return terms.toSet();
  }

  List<String> significantWords(String text, {int limit = 8}) {
    final words = <String>[];
    final seen = <String>{};
    for (final raw in text.split(RegExp(r'[^A-Za-z0-9\u00C0-\u024F-]+'))) {
      final word = raw.trim();
      final key = word.toLowerCase();
      if (word.length < 4 ||
          ContentAnalyzer._stopWords.contains(key) ||
          !seen.add(key)) {
        continue;
      }
      words.add(word);
    }
    words.sort((a, b) {
      final wa = keywordWeights[a.toLowerCase()] ?? 0;
      final wb = keywordWeights[b.toLowerCase()] ?? 0;
      final byWeight = wb.compareTo(wa);
      return byWeight != 0 ? byWeight : b.length.compareTo(a.length);
    });
    return words.take(limit).toList();
  }
}

class ContentSection {
  ContentSection(this.heading);

  final String heading;
  final List<String> lines = [];
}

class Concept {
  const Concept({
    required this.kind,
    required this.term,
    required this.definition,
    required this.source,
    required this.heading,
    this.verb = 'is',
  });

  final String verb;
  final String kind;
  final String term;
  final String definition;
  final String source;
  final String heading;

  String get topic => heading.trim().isEmpty ? 'General' : heading.trim();
}

class FactLink {
  const FactLink({
    required this.kind,
    required this.subject,
    required this.verb,
    required this.object,
    required this.source,
    required this.heading,
    required this.number,
    this.unit = '',
  });

  final String kind;
  final String subject;
  final String verb;
  final String object;
  final String source;
  final String heading;
  final String number;
  final String unit;

  bool get answersObject =>
      kind == 'location' ||
      kind == 'date' ||
      kind == 'quantity' ||
      kind == 'agent';
}

class ComparisonLink {
  const ComparisonLink({
    required this.subject,
    required this.word,
    required this.other,
    required this.subjectPhrase,
    required this.otherPhrase,
    required this.source,
    required this.heading,
  });

  final String subject;
  final String word;
  final String other;
  final String subjectPhrase;
  final String otherPhrase;
  final String source;
  final String heading;

  static const scales = {
    'faster': ('speed', true),
    'slower': ('speed', false),
    'larger': ('size', true),
    'smaller': ('size', false),
    'higher': ('level', true),
    'lower': ('level', false),
    'older': ('age', true),
    'newer': ('age', false),
    'stronger': ('strength', true),
    'weaker': ('strength', false),
    'hotter': ('heat', true),
    'colder': ('heat', false),
    'heavier': ('weight', true),
    'lighter': ('weight', false),
    'longer': ('length', true),
    'harder': ('hardness', true),
    'softer': ('hardness', false),
    'bigger': ('size', true),
    'deeper': ('depth', true),
    'shallower': ('depth', false),
    'thicker': ('thickness', true),
    'thinner': ('thickness', false),
    'wider': ('width', true),
    'narrower': ('width', false),
    'shorter': ('length', false),
  };

  String get scale => scales[word]!.$1;
  String get greater => scales[word]!.$2 ? subject : other;
  String get lesser => scales[word]!.$2 ? other : subject;
}

class CauseLink {
  const CauseLink({
    required this.cause,
    required this.effect,
    required this.conditional,
    required this.source,
    required this.heading,
  });

  final String cause;
  final String effect;

  final bool conditional;
  final String source;
  final String heading;
}

class Contrast {
  const Contrast({
    required this.subject,
    required this.predicate,
    required this.other,
    required this.source,
    required this.heading,
  });

  final String subject;
  final String predicate;
  final String other;
  final String source;
  final String heading;
}

class ExampleLink {
  const ExampleLink({
    required this.example,
    required this.concept,
    required this.source,
    required this.heading,
  });

  final String example;
  final String concept;
  final String source;
  final String heading;
}

class QaPair {
  const QaPair({
    required this.question,
    required this.answer,
    required this.source,
    required this.heading,
  });

  final String question;
  final String answer;
  final String source;
  final String heading;

  String get topic => heading.trim().isEmpty ? 'General' : heading.trim();
}

class Statement {
  const Statement({
    required this.text,
    required this.source,
    required this.heading,
  });

  final String text;
  final String source;
  final String heading;

  String get topic => heading.trim().isEmpty ? 'General' : heading.trim();
}

class EnumeratedList {
  const EnumeratedList({
    required this.prompt,
    required this.items,
    required this.source,
    required this.heading,
    this.ordered = false,
    this.exhaustive = true,
  });

  final bool ordered;

  /// False for illustrative or open-ended lists ("common examples include",
  /// bullet lists with no stated count or classifying noun). Such lists must
  /// never become enumeration questions.
  final bool exhaustive;
  final String prompt;
  final List<String> items;
  final String source;
  final String heading;

  String get topic => heading.trim().isEmpty ? 'General' : heading.trim();
  String get answer => items.join('\n');
}

class ContentAnalyzer {
  const ContentAnalyzer._();

  static const int maxAnalysisChars = 900000;

  static ContentAnalysis analyze(String rawText) {
    final text = rawText.length > maxAnalysisChars
        ? rawText.substring(0, maxAnalysisChars)
        : rawText;
    final sections = _sections(text);
    final concepts = <Concept>[];
    final qaPairs = <QaPair>[];
    final statements = <Statement>[];
    final enumerations = <EnumeratedList>[];

    final causes = <CauseLink>[];
    final contrasts = <Contrast>[];
    final examples = <ExampleLink>[];
    for (final section in sections) {
      _scanSection(section, concepts, qaPairs, statements, enumerations);
    }
    final terms = [for (final c in concepts) c.term]
      ..sort((a, b) => b.length.compareTo(a.length));
    final sentences = [
      for (final section in sections)
        for (final line in section.lines)
          for (final sentence in _sentences(_stripBullet(line)))
            if (RegExp(r'[.!]$').hasMatch(sentence))
              Statement(
                text: sentence,
                source: sentence,
                heading: section.heading,
              ),
    ];
    final links = <FactLink>[];
    for (final statement in statements) {
      _scanRelation(statement, terms, causes, contrasts, examples);
    }
    for (final statement in statements) {
      final group = [
        for (final e in examples)
          if (e.source == statement.source) e,
      ];
      // A list of examples only becomes an enumeration question when the
      // source explicitly states how many examples it is giving.
      if (group.length >= 3 &&
          _statedCount(statement.source) == group.length &&
          !RegExp(r'\b(etc|and so on)\b').hasMatch(statement.source)) {
        enumerations.add(
          EnumeratedList(
            prompt: 'List the examples of ${group.first.concept}',
            items: [for (final e in group) e.example],
            source: statement.source,
            heading: statement.heading,
          ),
        );
      }
    }
    for (final section in sections) {
      for (final line in section.lines) {
        for (final sentence in _sentences(_stripBullet(line))) {
          if (RegExp(r'[.!]$').hasMatch(sentence) && _words(sentence) >= 4) {
            _scanFact(
              Statement(
                text: sentence,
                source: sentence,
                heading: section.heading,
              ),
              links,
            );
          }
        }
      }
    }

    final uniqueConcepts = _dedupeConcepts(concepts);
    final uniqueStatements = _dedupeStatements(statements);
    final weights = _keywordWeights([
      for (final concept in uniqueConcepts)
        '${concept.term} ${concept.definition}',
      for (final pair in qaPairs) '${pair.question} ${pair.answer}',
      for (final statement in uniqueStatements) statement.text,
    ]);
    return ContentAnalysis(
      sections: sections,
      concepts: uniqueConcepts,
      qaPairs: _dedupeQa(qaPairs),
      statements: uniqueStatements,
      enumerations: _dedupeEnumerations(enumerations),
      keywordWeights: weights,
      causes: {
        for (final c in causes)
          '${c.cause.toLowerCase()}|${c.effect.toLowerCase()}': c,
      }.values.toList(),
      contrasts: contrasts,
      examples: examples,
      facts: _consistentFacts(links, sentences),
      comparisons: _comparisons(sentences),
    );
  }

  static List<String> headings(String text) =>
      _sections(text)
          .map((section) => section.heading.trim())
          .where((heading) => heading.isNotEmpty)
          .toList();

  static String maskTerm(String definition, String term) {
    var masked = definition;
    final names = <String>{term};
    final base = term.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();
    if (base.isNotEmpty) names.add(base);
    for (final match in RegExp(r'\(([^)]+)\)').allMatches(term)) {
      names.add(match.group(1)!.trim());
    }
    final sorted = names.where((name) => name.length >= 2).toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final name in sorted) {
      masked = masked.replaceAll(
        RegExp(r'\b' + RegExp.escape(name) + r'\b', caseSensitive: false),
        '_____',
      );
    }
    return masked;
  }

  static bool _looksLikeHeading(String line) {
    if (line.length < 3 || line.length > 90) return false;
    if (RegExp(r'^[\u2022\u25CF\u25AA\-\*]').hasMatch(line)) return false;
    if (line.contains('?')) return false;
    final body = line.endsWith(':') ? line.substring(0, line.length - 1) : line;
    if (body.contains(':') || RegExp(r'[.;,!]$').hasMatch(body)) return false;
    final words = body.split(RegExp(r'\s+'));
    if (words.length > 9) return false;
    if (RegExp(
      r'^(chapter|unit|lesson|module|topic|section|part)\s+[\dIVXivx]+',
      caseSensitive: false,
    ).hasMatch(body)) {
      return true;
    }
    final letters = body.replaceAll(RegExp(r'[^A-Za-z]'), '');
    if (letters.length >= 4 && letters == letters.toUpperCase()) return true;
    if (RegExp(r'^(\d+(\.\d+)*|[IVXLC]+)[.)]\s+\S').hasMatch(body) &&
        words.length <= 8) {
      final rest = body.replaceFirst(RegExp(r'^[\w.]+[.)]\s+'), '');
      return rest.isNotEmpty &&
          RegExp(r'^[A-Z]').hasMatch(rest) &&
          !rest.contains(' is ');
    }
    if (line.endsWith(':') && words.length <= 7) return true;
    if (words.length >= 2 && words.length <= 7) {
      const small = {
        'of',
        'and',
        'the',
        'in',
        'to',
        'for',
        'a',
        'an',
        'on',
        'vs',
        'with',
      };
      final significant = words
          .where((word) => !small.contains(word.toLowerCase()))
          .toList();
      final capitalized = significant.where(
        (word) => RegExp(r'^[A-Z0-9]').hasMatch(word),
      );
      return significant.isNotEmpty &&
          capitalized.length == significant.length &&
          !RegExp(r'\b(is|are|was|were|has|have)\b').hasMatch(body);
    }
    return false;
  }

  static List<ContentSection> _sections(String text) {
    final result = <ContentSection>[];
    var current = ContentSection('');
    var size = 0;
    void flush() {
      if (current.lines.isNotEmpty) result.add(current);
    }

    final all = [
      for (final raw in text.split('\n'))
        if (raw.trim().isNotEmpty) raw.trim(),
    ];
    final numbered = RegExp(r'^\d{1,2}[.)]\s');
    for (var i = 0; i < all.length; i++) {
      final line = all[i];
      final next = i + 1 < all.length ? all[i + 1] : '';
      final listLead = line.endsWith(':') && _startsBullet(next);
      final listItem =
          numbered.hasMatch(line) &&
          (numbered.hasMatch(next) || (i > 0 && numbered.hasMatch(all[i - 1])));
      if (line.startsWith('# ')) {
        flush();
        current = ContentSection(line.substring(2).trim());
        size = 0;
        continue;
      }
      if (!listLead && !listItem && _looksLikeHeading(line)) {
        flush();
        current = ContentSection(line.replaceAll(RegExp(r':$'), '').trim());
        size = 0;
        continue;
      }
      if (size + line.length > 6000 && current.lines.isNotEmpty) {
        flush();
        current = ContentSection(current.heading);
        size = 0;
      }
      current.lines.add(line);
      size += line.length;
    }
    flush();
    return result;
  }

  static void _scanSection(
    ContentSection section,
    List<Concept> concepts,
    List<QaPair> qaPairs,
    List<Statement> statements,
    List<EnumeratedList> enumerations,
  ) {
    final lines = section.lines;
    final heading = section.heading;
    String? pendingQuestion;
    var index = 0;

    while (index < lines.length) {
      var line = lines[index];
      index++;

      final inlineQa = RegExp(
        r'^(.{8,200}\?)\s*(?:answer|ans|a)\s*[:\-]\s*(.{2,300})$',
        caseSensitive: false,
      ).firstMatch(_stripBullet(line));
      if (inlineQa != null) {
        _addQa(qaPairs, inlineQa.group(1)!, inlineQa.group(2)!, heading, line);
        continue;
      }

      final qLabel = RegExp(
        r'^(?:q|question)\s*\d*\s*[:.)\-]\s*(.{6,250})$',
        caseSensitive: false,
      ).firstMatch(line);
      if (qLabel != null) {
        pendingQuestion = qLabel.group(1)!.trim();
        continue;
      }
      final aLabel = RegExp(
        r'^(?:a|ans|answer)\s*\d*\s*[:.)\-]\s*(.{1,300})$',
        caseSensitive: false,
      ).firstMatch(line);
      if (aLabel != null && pendingQuestion != null) {
        _addQa(
          qaPairs,
          pendingQuestion,
          aLabel.group(1)!,
          heading,
          '$pendingQuestion ${aLabel.group(1)}',
        );
        pendingQuestion = null;
        continue;
      }

      final opensList =
          _startsBullet(line) &&
          (index < 2 || !_startsBullet(lines[index - 2]));
      final bulletList = _startsBullet(line)
          ? (opensList
                ? _collectBulletList(lines, index - 1, heading, '')
                : null)
          : _collectBulletList(lines, index, heading, line);
      if (bulletList != null) {
        enumerations.add(bulletList.list);
        index = bulletList.nextIndex;
        continue;
      }

      final inlineList = _parseInlineEnumeration(line, heading);
      if (inlineList != null) {
        enumerations.add(inlineList);
        continue;
      }

      line = _stripBullet(line);
      if (line.isEmpty) continue;

      if (line.endsWith('?') && line.length >= 10 && line.length <= 220) {
        if (index < lines.length) {
          final next = _stripBullet(lines[index]);
          if (!next.endsWith('?') && next.length >= 2 && next.length <= 300) {
            _addQa(qaPairs, line, next, heading, '$line $next');
            index++;
          }
        }
        continue;
      }

      final colon = RegExp(r'^([^:]{2,70}?)\s*:\s+(.{15,})$').firstMatch(line);
      if (colon != null) {
        final term = _cleanTerm(colon.group(1)!);
        final definition = colon.group(2)!.trim();
        if (_validTerm(term) && _validDefinition(definition)) {
          concepts.add(
            Concept(
              kind: 'definition',
              term: term,
              definition: _capitalize(_trimEnd(definition)),
              source: line,
              heading: heading,
            ),
          );
          continue;
        }
      }

      final dash = RegExp(r'^(.{2,70}?)\s+[-\u2013\u2014]\s+(.{15,})$')
          .firstMatch(line);
      if (dash != null) {
        final term = _cleanTerm(dash.group(1)!);
        final definition = dash.group(2)!.trim();
        if (_validTerm(term) && _validDefinition(definition)) {
          concepts.add(
            Concept(
              kind: 'definition',
              term: term,
              definition: _capitalize(_trimEnd(definition)),
              source: line,
              heading: heading,
            ),
          );
          continue;
        }
      }

      for (final sentence in _sentences(line).expand(_splitPair)) {
        if (sentence.length > 400 || sentence.endsWith('?')) continue;
        final relational =
            _relationalPattern.hasMatch(sentence) ||
            _comparisonPattern.hasMatch(sentence);
        final alias = _aliasPattern.firstMatch(sentence);
        final readable = alias == null
            ? sentence
            : '${alias.group(1)} (${alias.group(2)!.replaceFirst(RegExp(r'^the\s+', caseSensitive: false), '')}) ${sentence.substring(alias.end)}';
        final match = relational ? null : _verbPattern.firstMatch(readable);
        if (match != null && match.start > 0) {
          final rawTerm = readable.substring(0, match.start);
          final term = _cleanTerm(rawTerm);
          final verb = match.group(1)!;
          final definition = readable.substring(match.end).trim();
          final article = RegExp(r'^(a|an|the)\s', caseSensitive: false);
          final property = verb == 'has' || verb == 'have';
          final notDefinition = RegExp(
            r'^(located|found|produced|made|stored|composed|responsible|used|founded|written|established|born|signed|built|created|published|introduced|developed|invented|discovered|proposed|led|an example|a type|a kind|a form)\b',
            caseSensitive: false,
          ).hasMatch(definition);
          final nominal = !RegExp(
            r'^(essential|important|necessary|vital|useful|critical|crucial|responsible|able|known|used|found|located|made|based|related|similar|different|equal|present|available|required|likely|possible|very|quite|highly|extremely|more|less|not|so|too|also|only|just)\b',
            caseSensitive: false,
          ).hasMatch(definition);
          final listing = RegExp(
            r'^[^,;.]{1,30}(,\s*[^,;.]{1,30}){2,},?\s*(and|or)\s+[^,;.]{1,30}$',
          ).hasMatch(definition);
          if (!notDefinition &&
              !listing &&
              (nominal || !const {'is', 'are', 'was', 'were'}.contains(verb)) &&
              !_contextless(sentence) &&
              !_hedged(sentence) &&
              !_exception.hasMatch(sentence.toLowerCase()) &&
              !_quantified.hasMatch(sentence.toLowerCase()) &&
              !_negation.hasMatch(rawTerm.toLowerCase()) &&
              _validTerm(term) &&
              _validDefinition(definition) &&
              (!property ||
                  (article.hasMatch(rawTerm) &&
                      article.hasMatch(definition)))) {
            concepts.add(
              Concept(
                kind: 'definition',
                term: term,
                definition: _capitalize(_trimEnd(definition)),
                source: sentence,
                heading: heading,
                verb: verb,
              ),
            );
            continue;
          }
        }
        if (relational || _isStudyWorthyStatement(sentence)) {
          statements.add(
            Statement(
              text: _trimEnd(sentence),
              source: sentence,
              heading: heading,
            ),
          );
        }
      }
    }
  }

  static List<String> _splitPair(String sentence) {
    final m = RegExp(r'^(.+?),?\s+whereas\s+(.+)$').firstMatch(sentence);
    if (m == null) return [sentence];
    final definition = RegExp(r'\s(is|are|refers to|means)\s+(a|an|the)\s');
    final a = m.group(1)!;
    final b = m.group(2)!;
    if (!definition.hasMatch(a) || !definition.hasMatch(b)) return [sentence];
    return [a, b];
  }

  static final RegExp _relationalPattern = RegExp(
    r'^(when|if|unlike|for example|for instance)\b|'
    r'\b(whereas|differs from|is caused by|causes?|leads? to|results? in|'
    r'is an? (?:type|kind|form) of|is an example of|are examples of|examples? of)\b',
    caseSensitive: false,
  );

  /// Comparative sentences ("A cheetah is faster than a horse") are handled by
  /// the comparison scanner. They must not be treated as term/definition
  /// pairs ("A cheetah" = "faster than a horse").
  static final RegExp _comparisonPattern = RegExp(
    '^.{2,60}?\\s+(?:is|are)\\s+(?:${ComparisonLink.scales.keys.join('|')})\\s+than\\s+.+\$',
    caseSensitive: false,
  );

  static const String _predicateVerbs =
      r'(?:does|do|is|are|has|have|can|cannot|requires?|uses?|produces?|'
      r'reduces?|moves?|occurs?|forms?|releases?|absorbs?|involves?|needs?|'
      r'takes?|makes?|keeps?|allows?)';

  static (String, String)? _splitSubject(String clause, List<String> terms) {
    final text = clause.replaceFirst(
      RegExp(r'^(a|an|the)\s+', caseSensitive: false),
      '',
    );
    for (final term in terms) {
      if (text.toLowerCase().startsWith('${term.toLowerCase()} ')) {
        return (term, text.substring(term.length).trim());
      }
    }
    final m = RegExp(
      '^(.{2,60}?)\\s+($_predicateVerbs\\b.*)\$',
      caseSensitive: false,
    ).firstMatch(text);
    if (m == null || !_validTerm(m.group(1)!)) return null;
    return (m.group(1)!, m.group(2)!);
  }

  static const String _actions =
      r'produces?|forms?|creates?|absorbs?|releases?|stores?|controls?|regulates?|carry|carries|transports?|converts?|protects?|filters?|pumps?|secretes?|generates?|breaks? down|provides?|measures?|connects?|supports?|manages?|digests?|interprets?|allocates?|organizes?|forwards?|translates?|assigns?|keeps?|holds?|handles?|schedules?|executes?|maintains?|encrypts?|compiles?|defines?|sends?|receives?|retains?|contains?|consists? of|is composed of|are composed of|is made up of|are made up of|is responsible for|are responsible for|is used to|are used to|is used for|are used for|prevents?|allows?|enables?|removes?|delivers?|coordinates?|monitors?|records?|determines?|governs?|promotes?|reduces?|increases?|decreases?';

  static final _aliasPattern = RegExp(
    r'^([^,]{2,60}),\s+also (?:known as|called)\s+([^,]{2,50}),\s*',
    caseSensitive: false,
  );

  static final _hedge = RegExp(
    r'\b(may|might|can|could|possibly|sometimes|often|usually|generally|typically|rarely|occasionally|probably|perhaps|likely|mostly|mainly|primarily|partly|allegedly|reportedly|believed|thought to|suggests?|myths?|misconceptions?|incorrectly|falsely|it is false|not true)\b',
  );
  static final _negation = RegExp(
    r"\b(not|no|never|cannot|neither|nor|none)\b|n't\b",
  );
  static final _exception = RegExp(
    r'\b(unless|except|only if|only when|only after|although|though)\b',
  );
  static final _quantified = RegExp(
    r'^(some|many|most|several|few|certain|all|every|each|other|various)\b',
  );

  static final _approximate = RegExp(
    r'\b(about|around|approximately|roughly|nearly|almost|over|under|up to|more than|less than|at least|at most)\s+\$?\d',
  );

  static bool _hedged(String sentence) {
    final text = sentence.toLowerCase();
    return _hedge.hasMatch(text) || _approximate.hasMatch(text);
  }

  static bool _uncertain(String sentence) {
    final text = sentence.trim().toLowerCase();
    return _hedged(text) ||
        _negation.hasMatch(text) ||
        _exception.hasMatch(text) ||
        _quantified.hasMatch(text);
  }

  static bool _contextless(String sentence) {
    final text = sentence.trim();
    return RegExp(
          r'^(this|these|that|those|it|its|they|their|such|another|the latter|the former|he|she|his|her|also|however|therefore|thus|then)\b',
          caseSensitive: false,
        ).hasMatch(text) ||
        RegExp(
          r'\b(above|below|aforementioned|the following|as mentioned)\b[.\s:]*$|\b(aforementioned|as mentioned|shown above|shown below)\b',
          caseSensitive: false,
        ).hasMatch(text) ||
        RegExp(
          r'(\b(and|or|the|of|to|a|an)|,)[.\s]*$',
          caseSensitive: false,
        ).hasMatch(text);
  }

  static List<FactLink> _consistentFacts(
    List<FactLink> facts,
    List<Statement> statements,
  ) {
    Set<String> words(String v) => v
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((w) => w.length > 2)
        .map((w) => w.replaceFirst(RegExp(r's$'), ''))
        .toSet();
    final negated = [
      for (final s in statements)
        if (_negation.hasMatch(s.source.toLowerCase())) words(s.source),
    ];
    const opposite = {'increase': 'decrease', 'decrease': 'increase'};
    String stem(String v) => v.toLowerCase().replaceFirst(RegExp(r's$'), '');
    final claimed = {
      for (final f in facts)
        '${stem(f.subject)}|${stem(f.verb)}|${stem(f.object)}',
    };
    return [
      for (final f in facts)
        if (!negated.any(
              (n) => n.containsAll(words('${f.subject} ${f.object}')),
            ) &&
            !claimed.contains(
              '${stem(f.subject)}|${opposite[stem(f.verb)]}|${stem(f.object)}',
            ))
          f,
    ];
  }

  static List<ComparisonLink> _comparisons(List<Statement> statements) {
    final pattern = RegExp(
      '^(.{2,50}?)\\s+(?:is|are)\\s+(${ComparisonLink.scales.keys.join('|')})\\s+than\\s+([^,;]{2,50})\$',
    );
    String bare(String v) => _cleanTerm(
      v.replaceFirst(RegExp(r'^(a|an|the)\s+', caseSensitive: false), ''),
    );
    final found = <ComparisonLink>[];
    for (final statement in statements) {
      final m = pattern.firstMatch(_trimEnd(statement.source));
      if (m == null || _contextless(statement.source)) continue;
      if (_uncertain(statement.source)) continue;
      final subject = bare(m.group(1)!);
      final other = bare(m.group(3)!);
      if (!_validTerm(subject) ||
          !_validTerm(other) ||
          other.split(' ').length > 5) {
        continue;
      }
      found.add(
        ComparisonLink(
          subject: subject,
          word: m.group(2)!,
          other: other,
          subjectPhrase: m.group(1)!,
          otherPhrase: m.group(3)!,
          source: statement.source,
          heading: statement.heading,
        ),
      );
    }
    bool same(String a, String b) => a.toLowerCase() == b.toLowerCase();
    final distinct = {
      for (final c in found.reversed)
        '${c.scale}|${c.greater.toLowerCase()}|${c.lesser.toLowerCase()}': c,
    }.values.toList().reversed;
    return [
      for (final c in distinct)
        if (!found.any(
          (o) =>
              o.scale == c.scale &&
              same(o.greater, c.lesser) &&
              same(o.lesser, c.greater),
        ))
          c,
    ];
  }

  static final _clauseWord = RegExp(
    r'\b(is|are|was|were|that|which|who|can|will|may)\b',
    caseSensitive: false,
  );

  static void _scanFact(Statement statement, List<FactLink> out) {
    final text = _trimEnd(statement.source);
    if (text.length > 220 ||
        text.contains(':') ||
        _contextless(statement.source) ||
        _uncertain(statement.source)) {
      return;
    }
    if (RegExp(
      r'^(this|these|it|they|such|when|if|unlike|for|however|also)\b|\bwhereas\b',
      caseSensitive: false,
    ).hasMatch(text)) {
      return;
    }

    bool add(String kind, RegExpMatch? m, {String unit = ''}) {
      if (m == null) return false;
      var subject = _cleanTerm(m.group(1)!);
      var verb = m.group(2)!;
      final adverb = RegExp(
        r'\s+(greatly|directly|actively|rapidly|slowly|continuously|constantly|naturally|significantly)$',
      ).firstMatch(subject);
      if (adverb != null) {
        subject = subject.substring(0, adverb.start);
        verb = '${adverb.group(1)} $verb';
      }
      if (RegExp(r'\w{3,}ly$').hasMatch(subject) &&
          !RegExp(
            r'(family|assembly|supply|fly|italy)$',
            caseSensitive: false,
          ).hasMatch(subject)) {
        return false;
      }
      final object = m.group(3)!.trim();
      if (RegExp(r'^(is|are|was|were|refers|means)\b').hasMatch(object)) {
        return false;
      }
      if (!_validTerm(subject) ||
          _clauseWord.hasMatch(subject) ||
          subject.split(' ').length > 5 ||
          object.length < 2 ||
          object.length > 120) {
        return false;
      }
      final last = subject.split(' ').last.toLowerCase();
      final plural =
          RegExp(r'^(are|were|have)\b').hasMatch(verb) ||
          (!RegExp(r'^(is|was|has)\b').hasMatch(verb) &&
              (RegExp(r'[^siu]s$').hasMatch(last) ||
                  subject.contains(' and ')) &&
              !RegExp(r'^[a-z]+s\b').hasMatch(verb));
      out.add(
        FactLink(
          kind: kind,
          subject: subject,
          verb: verb,
          object: object,
          source: statement.source,
          heading: statement.heading,
          number: plural ? 'plural' : 'singular',
          unit: unit,
        ),
      );
      return true;
    }

    RegExpMatch? match(String verbs, String object) =>
        RegExp('^(.{2,60}?)\\s+($verbs)\\s+$object\$').firstMatch(text);

    final active = RegExp(
      r'^((?:[A-Z][\w.\x27-]*)(?: (?:[A-Z][\w.\x27-]*|de|van|von|bin))*) (wrote|founded|invented|discovered|proposed|developed|painted|composed|built|led|created|established) (.{3,70}?)(?:\s+in\s+(\d{4}))?$',
    ).firstMatch(text);
    if (active != null) {
      final subject = active.group(3)!.trim();
      if (!_validTerm(_cleanTerm(subject)) || _clauseWord.hasMatch(subject)) {
        return;
      }
      const passive = {
        'wrote': 'was written',
        'led': 'was led',
        'built': 'was built',
      };
      final verb = passive[active.group(2)!] ?? 'was ${active.group(2)!}';
      void record(String kind, String v, String object) => out.add(
        FactLink(
          kind: kind,
          subject: subject,
          verb: v,
          object: object,
          source: statement.source,
          heading: statement.heading,
          number: 'singular',
        ),
      );
      record('agent', '$verb by', active.group(1)!);
      if (active.group(4) != null) record('date', verb, active.group(4)!);
      return;
    }

    final made = RegExp(
      r'^(.{2,60}?)\s+((?:was|were) (?:founded|written|established|invented|discovered|proposed|developed|painted|composed|built|led|created))\s+by\s+([A-Z][^,;]{2,50}?)(?:\s+in\s+(\d{4}))?$',
    ).firstMatch(text);
    if (made != null) {
      final subject = _cleanTerm(made.group(1)!);
      if (!_validTerm(subject) || _clauseWord.hasMatch(subject)) return;
      void record(String kind, String verb, String object) => out.add(
        FactLink(
          kind: kind,
          subject: subject,
          verb: verb,
          object: object,
          source: statement.source,
          heading: statement.heading,
          number: made.group(2)!.startsWith('were') ? 'plural' : 'singular',
        ),
      );
      record('agent', '${made.group(2)} by', made.group(3)!);
      if (made.group(4) != null) record('date', made.group(2)!, made.group(4)!);
      return;
    }

    if (add(
      'date',
      match(
        r'(?:was|were) (?:founded|established|signed|born|invented|discovered|published|introduced|developed|released|opened|completed|declared|built|created|formed|launched|written|adopted|ratified) (?:in|on)',
        r'((?:(?:January|February|March|April|May|June|July|August|September|October|November|December)\s+(?:\d{1,2},\s+)?)?\d{4})',
      ),
    )) {
      return;
    }
    final quantity = match(
      r'has|have',
      r'(\d+|two|three|four|five|six|seven|eight|nine|ten|twelve)\s+([a-z][a-z ]{2,30})',
    );
    if (quantity != null) {
      final subject = _cleanTerm(quantity.group(1)!);
      if (_validTerm(subject)) {
        out.add(
          FactLink(
            kind: 'quantity',
            subject: subject,
            verb: quantity.group(2)!,
            object: quantity.group(3)!,
            unit: quantity.group(4)!.trim(),
            source: statement.source,
            heading: statement.heading,
            number: quantity.group(2) == 'have' ? 'plural' : 'singular',
          ),
        );
      }
      return;
    }
    if (add(
      'location',
      match(
        r'(?:occurs?|takes? place|happens?) (?:in|on|at|inside|within)|(?:is|are) (?:located|found|produced|made|stored) (?:in|on|at|inside|within)',
        r'(.+)',
      ),
    )) {
      return;
    }
    add('action', match(_actions, r'(.+)'));
  }

  static void _scanRelation(
    Statement statement,
    List<String> terms,
    List<CauseLink> causes,
    List<Contrast> contrasts,
    List<ExampleLink> examples,
  ) {
    final text = _trimEnd(statement.source);
    final heading = statement.heading;
    final source = statement.source;
    if (_contextless(source) || _hedged(source)) return;
    final lower = source.toLowerCase();
    if (_exception.hasMatch(lower) || _quantified.hasMatch(lower)) return;
    if (RegExp(
      r'^(this|these|it|they|such)\b',
      caseSensitive: false,
    ).hasMatch(text)) {
      return;
    }
    RegExpMatch? match(String pattern) =>
        RegExp(pattern, caseSensitive: false).firstMatch(text);

    void contrast((String, String)? split, String other) {
      final name = _cleanTerm(other);
      if (split == null || !_validTerm(name)) return;
      contrasts.add(
        Contrast(
          subject: split.$1,
          predicate: split.$2,
          other: name,
          source: source,
          heading: heading,
        ),
      );
    }

    var m = match(r'^unlike\s+([^,]{2,60}),\s*(.+)$');
    if (m != null) {
      contrast(_splitSubject(m.group(2)!, terms), m.group(1)!);
      return;
    }
    m = match(r'^(.+?),?\s+whereas\s+(.+)$');
    if (m != null) {
      final first = _splitSubject(m.group(1)!, terms);
      final second = _splitSubject(m.group(2)!, terms);
      if (first != null && second != null) contrast(second, first.$1);
      return;
    }

    void example(String item, String concept) {
      final name = _cleanTerm(concept);
      final value = item.trim();
      if (RegExp(r'^(etc|and so on|so on|others?|more)\b').hasMatch(value)) {
        return;
      }
      if (!_validTerm(name) || value.length < 3 || value.length > 120) return;
      examples.add(
        ExampleLink(
          example: value,
          concept: name,
          source: source,
          heading: heading,
        ),
      );
    }

    m = match(
      r'^(?:(?:for example|for instance),\s*)?(.+?)\s+is an example of\s+(.+)$',
    );
    if (m != null) {
      example(m.group(1)!, m.group(2)!);
      return;
    }
    m = match(r'^(.+?)\s+are examples of\s+(.+)$');
    if (m != null) {
      final concept = m.group(2)!;
      for (final item
          in m.group(1)!.split(RegExp(r',\s*(?:and\s+)?|\s+and\s+'))) {
        example(item, concept);
      }
      return;
    }
    m = match(r'^(?:some )?examples of\s+(.+?)\s+(?:include|are)\s+(.+)$');
    if (m != null) {
      for (final item
          in m.group(2)!.split(RegExp(r',\s*(?:and\s+)?|\s+and\s+'))) {
        example(item, m.group(1)!);
      }
      return;
    }
    m = match(r'^(.+?)\s+is a (?:type|kind|form) of\s+(.+)$');
    if (m != null) {
      example(
        m
            .group(1)!
            .replaceFirst(RegExp(r'^(a|an|the)\s+', caseSensitive: false), ''),
        m.group(2)!,
      );
      return;
    }
    m = match(r'^(.+?)\s+differs from\s+(.+?)\s+in that (?:it\s+)?(.+)$');
    if (m != null) {
      contrast((_cleanTerm(m.group(1)!), m.group(3)!), m.group(2)!);
      return;
    }
    m = match(r'^an example of\s+(.+?)\s+is\s+(.+)$');
    if (m != null) {
      example(m.group(2)!, m.group(1)!);
      return;
    }

    void cause(String from, String to, {bool conditional = false}) {
      final a = from.trim();
      final b = to.trim();
      if (_negation.hasMatch(b.toLowerCase()) ||
          (!conditional && _negation.hasMatch(a.toLowerCase()))) {
        return;
      }
      if (a.length < 4 || b.length < 4 || a.length > 160 || b.length > 160) {
        return;
      }
      if (RegExp(
        r'^(it|this|they|these|which|that)\b',
        caseSensitive: false,
      ).hasMatch(a)) {
        return;
      }
      causes.add(
        CauseLink(
          cause: a,
          effect: b,
          conditional: conditional,
          source: source,
          heading: heading,
        ),
      );
    }

    m = match(r'^(?:when|if)\s+([^,]+),\s*(.+)$');
    if (m != null) {
      cause(m.group(1)!, m.group(2)!, conditional: true);
      return;
    }
    m = match(r'^(.+?)\s+is caused by\s+(.+)$');
    if (m != null) {
      cause(m.group(2)!, m.group(1)!);
      return;
    }
    m = match(
      r'^(.+?)\s+(?:causes|cause|leads to|lead to|results in|result in)\s+(.+)$',
    );
    if (m != null) {
      cause(
        m.group(1)!,
        m.group(2)!.split(RegExp(r'\s+because\s', caseSensitive: false)).first,
      );
    }
  }

  static _BulletCollection? _collectBulletList(
    List<String> lines,
    int start,
    String heading,
    String lead,
  ) {
    if (start >= lines.length) return null;
    if (!_startsBullet(lines[start])) return null;
    final items = <String>[];
    final numberedList = RegExp(r'^\(?\d{1,2}[.)]\s').hasMatch(lines[start]);
    var index = start;
    while (index < lines.length) {
      final raw = lines[index].trim();
      if (!_startsBullet(raw)) break;
      final item = _stripBullet(raw);
      if (item.isEmpty || item.length > 110) break;
      if (RegExp(r'[.!?]$').hasMatch(item)) break;
      if (item.contains(': ')) return null;
      items.add(_trimEnd(item));
      index++;
    }
    if (index < lines.length && _startsBullet(lines[index].trim())) return null;
    if (items.any((i) => RegExp(r'\b(etc|and so on)\b').hasMatch(i))) {
      return null;
    }
    if (items.length < 3 || items.length > 20) return null;
    final stated = _statedCount(lead);
    if (stated != null && stated != items.length) return null;
    final illustrative = _illustrativeLead.hasMatch(lead);
    final classifying = _classifierLead.hasMatch(lead);
    // Unknown-completeness lists (no stated count and no classifying noun) and
    // illustrative lists without a stated count are recorded as non-exhaustive
    // so their bullets are consumed here but never turned into questions.
    final exhaustive =
        stated != null || (classifying && !illustrative);
    final promptLead = _cleanLead(lead);
    final prompt = promptLead.isEmpty
        ? (heading.trim().isEmpty
              ? 'List the items described in the source.'
              : 'List the items under "${heading.trim()}".')
        : 'List the items described by: $promptLead';
    return _BulletCollection(
      EnumeratedList(
        prompt: prompt,
        items: items,
        source: '$lead ${items.join(', ')}'.trim(),
        heading: heading,
        ordered:
            _sequenceWords.hasMatch(lead) ||
            (numberedList && _sequenceWords.hasMatch(heading)),
        exhaustive: exhaustive,
      ),
      index,
    );
  }

  static final RegExp _illustrativeLead = RegExp(
    r'\b(such as|for example|for instance|including|e\.g\.|examples?\s+(?:of|include|are)|some examples|and so on|etc)\b',
    caseSensitive: false,
  );

  static final RegExp _classifierLead = RegExp(
    r'\b(types|kinds|factors|parts|stages|steps|components|elements|layers|levels|forms|functions|characteristics|properties|principles|rules|branches|categories|classes|states|conditions|causes|effects|features|advantages|disadvantages|processes|phases)\b',
    caseSensitive: false,
  );

  /// A clause that defines a term ("the process by which ...") followed by a
  /// comma list is a definition, not an enumeration.
  static final RegExp _definitionClause = RegExp(
    r'^(?:the|a|an)\s+[^,]{0,60}?\b(?:that|which|who|where|whose|by which|in which|of which)\b',
    caseSensitive: false,
  );

  static EnumeratedList? _parseInlineEnumeration(String line, String heading) {
    final match = RegExp(r'^([^:]{3,110}:)\s*(.{20,320})$').firstMatch(line);
    if (match == null) return _parseStatedList(line, heading);
    final leadRaw = match.group(1)!;
    final right = match.group(2)!.trim();
    if (_illustrativeLead.hasMatch(leadRaw) ||
        _definitionClause.hasMatch(right)) {
      return null;
    }
    if (!right.contains(',') ||
        !RegExp(r',\s*(?:and|or)\s+', caseSensitive: false).hasMatch(right)) {
      return null;
    }
    final pieces = right
        .split(RegExp(r',\s*'))
        .map(
          (item) => _trimEnd(item.trim())
              .replaceFirst(RegExp(r'^(and|or)\s+', caseSensitive: false), ''),
        )
        .where((item) => item.isNotEmpty)
        .toList();
    if (pieces.length < 3 || pieces.length > 16) return null;
    if (pieces.any((item) => item.length > 80 || item.split(' ').length > 5)) {
      return null;
    }
    if (!_countMatches(leadRaw, pieces.length)) return null;
    final lead = _cleanLead(leadRaw);
    return EnumeratedList(
      prompt: lead.isEmpty
          ? 'List the items described in "${heading.isEmpty ? 'the source' : heading}".'
          : 'List: $lead',
      items: pieces,
      source: line,
      heading: heading,
      ordered: _sequenceWords.hasMatch(leadRaw),
    );
  }

  static EnumeratedList? _parseStatedList(String line, String heading) {
    final m = RegExp(
      r'^((?:[^,:;]{0,70}?\b)?(?:types|kinds|factors|parts|stages|steps|components|elements|layers|levels|forms|functions|characteristics|properties|principles|rules|branches|categories|classes|states|conditions|causes|effects|features|advantages|disadvantages|processes|phases)\b[^,:;]{0,50}?)\s+(are|include|consist of|comprise)\s+(.+?)\.?$',
      caseSensitive: false,
    ).firstMatch(line);
    if (m == null || _hedged(line) || _negation.hasMatch(line.toLowerCase())) {
      return null;
    }
    final lead = m.group(1)!;
    if (_illustrativeLead.hasMatch(lead)) return null;
    final right = m.group(3)!;
    if (!RegExp(r',\s*(?:and|or)\s+', caseSensitive: false).hasMatch(right)) {
      return null;
    }
    final pieces = right
        .split(RegExp(r',\s*'))
        .map(
          (item) => _trimEnd(item.trim())
              .replaceFirst(RegExp(r'^(and|or)\s+', caseSensitive: false), ''),
        )
        .where((item) => item.isNotEmpty)
        .toList();
    if (pieces.length < 3 ||
        pieces.length > 12 ||
        pieces.any(
          (i) => i.split(' ').length > 5 || RegExp(r'[.;]').hasMatch(i),
        ) ||
        !_countMatches(lead, pieces.length)) {
      return null;
    }
    return EnumeratedList(
      prompt: 'List: ${lead.trim()}',
      items: pieces,
      source: line,
      heading: heading,
      ordered: _sequenceWords.hasMatch(lead),
    );
  }

  static final RegExp _sequenceWords = RegExp(
    r'\b(steps|stages|phases|sequence|procedure|in order)\b',
    caseSensitive: false,
  );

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

  /// Reads an explicitly stated count ("three types", "six steps", "4 items")
  /// from a lead-in, or returns null when no count is stated.
  static int? _statedCount(String lead) {
    final m = RegExp(
      r'\b(one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|1[0-9]|20|[2-9])\b',
      caseSensitive: false,
    ).firstMatch(lead);
    if (m == null) return null;
    final raw = m.group(1)!.toLowerCase();
    return _countWords[raw] ?? int.tryParse(raw);
  }

  static bool _countMatches(String lead, int count) {
    final stated = _statedCount(lead);
    return stated == null || stated == count;
  }

  static bool _startsBullet(String line) => RegExp(
    r'^(?:[\u2022\u25CF\u25AA\u25E6\-\*\u2013]|\(?\d{1,2}[.)]|[a-zA-Z][.)])\s+',
  ).hasMatch(line.trim());

  static String _stripBullet(String line) => line
      .replaceFirst(
        RegExp(
          r'^(?:[\u2022\u25CF\u25AA\u25E6\-\*\u2013]|\(?\d{1,2}[.)]|[a-zA-Z][.)])\s+',
        ),
        '',
      )
      .trim();

  static String _cleanLead(String raw) {
    var value = raw.trim();
    value = value.replaceAll(RegExp(r':$'), '').trim();
    if (value.length < 4 || value.length > 130) return '';
    if (RegExp(
      r'^(the following|these|below are)\b',
      caseSensitive: false,
    ).hasMatch(value)) {
      return '';
    }
    return value;
  }

  static void _addQa(
    List<QaPair> out,
    String question,
    String answer,
    String heading,
    String source,
  ) {
    final q = question.trim();
    final a = _trimEnd(answer);
    if (q.length < 8 || a.isEmpty) return;
    out.add(QaPair(question: q, answer: a, source: source, heading: heading));
  }

  static bool _validTerm(String term) {
    final value = term.trim();
    if (value.length < 2 || value.length > 70) return false;
    final words = value.split(RegExp(r'\s+'));
    if (words.length > 7) return false;
    if (RegExp(
      r'\b(performs?|includes?|contains?|uses|provides|consists)\b',
      caseSensitive: false,
    ).hasMatch(value)) {
      return false;
    }
    if (_labelTerms.contains(value.toLowerCase())) return false;
    if (RegExp(r'[,;!?]|https?:|www\.|@').hasMatch(value)) return false;
    if (RegExp(r'^\d+([.:]\d+)*$').hasMatch(value)) return false;
    if (!RegExp(r'[A-Za-z]').hasMatch(value)) return false;
    for (final word in words) {
      final key = word.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
      if (_badTermWords.contains(key)) return false;
    }
    return true;
  }

  static bool _validDefinition(String definition) {
    final value = definition.trim();
    if (_words(value) < 4 || value.length < 18 || value.length > 420) {
      return false;
    }
    if (RegExp(r'^(not|also|then)\b', caseSensitive: false).hasMatch(value)) {
      return false;
    }
    return true;
  }

  static bool _isStudyWorthyStatement(String sentence) {
    final text = sentence.trim();
    if (text.length < 38 || text.length > 340) return false;
    if (!RegExp(r'^[A-Z0-9]').hasMatch(text)) return false;
    if (_words(text) < 7) return false;
    final lower = text.toLowerCase();
    const lowValueStarts = [
      'in this chapter',
      'in this lesson',
      'the following',
      'this section',
      'as mentioned above',
      'refer to',
      'for more information',
      'according to the',
    ];
    if (lowValueStarts.any(lower.startsWith)) return false;
    return RegExp(
          r'\b(because|therefore|thus|causes?|caused|leads? to|result(?:s|ed) in|'
          r'consists? of|includes?|such as|for example|compared with|unlike|'
          r'whereas|first|second|third|finally|occurs?|happens?|changes?|'
          r'contains?|produces?|forms?|moves?|absorbs?|releases?|requires?|'
          r'allows?|prevents?|provides?|becomes?|remains?|important|key|main|'
          r'primary|essential|must|always|never|critical|significant|'
          r'\d+(?:\.\d+)?%?)\b',
          caseSensitive: false,
        ).hasMatch(text) ||
        text.contains(' is ') ||
        text.contains(' are ') ||
        text.contains(' was ') ||
        text.contains(' were ');
  }

  static String _cleanTerm(String raw) {
    var value = raw.trim();
    value = value.replaceFirst(
      RegExp(r'^(the|a|an)\s+', caseSensitive: false),
      '',
    );
    value = value
        .replaceAll(RegExp(r'^["\u201C\u2018]|["\u201D\u2019]$'), '')
        .trim();
    return value;
  }

  static String _capitalize(String value) =>
      value.isEmpty ? value : value[0].toUpperCase() + value.substring(1);

  static String _trimEnd(String value) =>
      value.replaceAll(RegExp(r'[\s.;,]+$'), '').trim();

  static int _words(String value) =>
      value.trim().isEmpty ? 0 : value.trim().split(RegExp(r'\s+')).length;

  static List<String> _sentences(String line) {
    final protected = line.replaceAllMapped(
      RegExp(
        r'\b(e\.g|i\.e|etc|vs|Dr|Mr|Mrs|Ms|Prof|Fig|No|approx|Inc|Jr|Sr|St)\.',
      ),
      (match) => '${match[1]}\u0001',
    );
    return protected
        .split(RegExp(r'(?<=[.!?])\s+(?=[A-Z0-9"\u201C(])'))
        .map((part) => part.replaceAll('\u0001', '.').trim())
        .where((part) => part.isNotEmpty)
        .toList();
  }

  static List<Concept> _dedupeConcepts(List<Concept> concepts) {
    final out = <Concept>[];
    final ambiguous = <String>{};
    final terms = <String>{};
    final sources = <String>{};
    final kept = <Set<String>>[];
    Set<String> tokens(String v) =>
        v.split(' ').where((word) => word.length > 2).toSet();
    for (final concept in concepts) {
      final term = _key(concept.term);
      final definition = _key(concept.definition);
      final source = _key(concept.source);
      if (term.isEmpty || definition.isEmpty) continue;
      if (!terms.add(term)) continue;
      if (!sources.add(source)) continue;
      final words = tokens(definition);
      final twin = kept.indexWhere((other) {
        if (words.isEmpty || other.length < words.length * 0.9) return false;
        if (words.length < other.length * 0.9) return false;
        final shared = words.where(other.contains).length;
        return shared / (words.length + other.length - shared) >= 0.9;
      });
      final duplicate = twin >= 0;
      if (duplicate &&
          out[twin].term.toLowerCase() != concept.term.toLowerCase()) {
        ambiguous.add(out[twin].term.toLowerCase());
      }
      if (!duplicate) {
        out.add(concept);
        kept.add(words);
      }
    }
    out.removeWhere((c) => ambiguous.contains(c.term.toLowerCase()));
    return out;
  }

  static List<QaPair> _dedupeQa(List<QaPair> pairs) {
    final out = <QaPair>[];
    final seen = <String>{};
    for (final pair in pairs) {
      final key = '${_key(pair.question)}|${_key(pair.answer)}';
      if (seen.add(key)) out.add(pair);
    }
    return out;
  }

  static List<Statement> _dedupeStatements(List<Statement> statements) {
    final out = <Statement>[];
    final seen = <String>{};
    for (final statement in statements) {
      if (seen.add(_key(statement.text))) out.add(statement);
    }
    return out;
  }

  static List<EnumeratedList> _dedupeEnumerations(
    List<EnumeratedList> enumerations,
  ) {
    final out = <EnumeratedList>[];
    final seen = <String>{};
    for (final list in enumerations) {
      final key = '${_key(list.prompt)}|${_key(list.answer)}';
      if (seen.add(key)) out.add(list);
    }
    return out;
  }

  static Map<String, double> _keywordWeights(List<String> documents) {
    final documentFrequency = <String, int>{};
    final termFrequency = <String, int>{};
    for (final document in documents) {
      final seen = <String>{};
      for (final word in document.toLowerCase().split(
        RegExp(r'[^a-z0-9\u00C0-\u024F]+'),
      )) {
        if (word.length < 3 || _stopWords.contains(word)) continue;
        termFrequency[word] = (termFrequency[word] ?? 0) + 1;
        if (seen.add(word)) {
          documentFrequency[word] = (documentFrequency[word] ?? 0) + 1;
        }
      }
    }
    final total = math.max(documents.length, 1);
    return {
      for (final entry in termFrequency.entries)
        entry.key:
            (1 + math.log(entry.value)) *
            (math.log((total + 1) / ((documentFrequency[entry.key] ?? 0) + 1)) +
                1),
    };
  }

  static String _key(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');

  static const Set<String> _labelTerms = {
    'example',
    'examples',
    'note',
    'notes',
    'remember',
    'tip',
    'answer',
    'question',
    'source',
    'figure',
    'table',
    'hint',
    'reminder',
    'definition',
    'definitions',
    'summary',
    'objective',
    'objectives',
    'reference',
    'references',
    'for example',
    'important',
    'warning',
    'time',
    'date',
    'name',
    'topic',
  };

  static const Set<String> _badTermWords = {
    'has',
    'have',
    'had',
    'can',
    'could',
    'will',
    'would',
    'does',
    'do',
    'did',
    'was',
    'were',
    'been',
    'being',
    'also',
    'not',
    'which',
    'that',
    'who',
    'whom',
    'because',
    'when',
    'where',
    'if',
    'then',
    'there',
    'here',
    'how',
    'why',
    'what',
    'all',
    'some',
    'many',
    'most',
    'such',
    'both',
    'each',
    'every',
    'may',
    'might',
    'should',
    'must',
    'but',
    'and',
    'or',
    'so',
    'however',
    'although',
    'while',
    'this',
    'these',
    'those',
    'it',
    'they',
    'he',
    'she',
    'we',
    'you',
    'i',
    'its',
    'their',
    'his',
    'her',
    'our',
    'your',
    'my',
    'one',
    'another',
    'other',
  };

  static const Set<String> _stopWords = {
    'the',
    'and',
    'for',
    'that',
    'with',
    'this',
    'from',
    'are',
    'was',
    'were',
    'have',
    'has',
    'had',
    'not',
    'but',
    'you',
    'your',
    'its',
    'into',
    'can',
    'will',
    'would',
    'could',
    'should',
    'there',
    'their',
    'they',
    'them',
    'then',
    'than',
    'when',
    'where',
    'which',
    'while',
    'what',
    'how',
    'why',
    'who',
    'all',
    'any',
    'each',
    'more',
    'most',
    'some',
    'such',
    'very',
    'also',
    'about',
    'between',
    'through',
    'using',
    'used',
    'use',
    'one',
    'two',
    'three',
    'first',
    'second',
    'third',
    'these',
    'those',
    'other',
    'only',
    'just',
    'both',
    'does',
    'did',
    'being',
    'been',
    'because',
    'therefore',
    'thus',
  };

  static final RegExp _verbPattern = RegExp(
    r'\s(is defined as|are defined as|is known as|are known as|is called|are called|can be defined as|refers to|is referred to as|are referred to as|states that|state that|means|is|are|was|were|has|have)\s',
  );
}

class _BulletCollection {
  const _BulletCollection(this.list, this.nextIndex);

  final EnumeratedList list;
  final int nextIndex;
}
