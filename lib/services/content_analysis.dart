import 'dart:math' as math;

class ContentAnalysis {
  ContentAnalysis({
    required this.sections,
    required this.concepts,
    required this.qaPairs,
    required this.statements,
    required this.enumerations,
    required this.keywordWeights,
  });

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
  });

  final String kind;
  final String term;
  final String definition;
  final String source;
  final String heading;

  String get topic => heading.trim().isEmpty ? 'General' : heading.trim();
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
  });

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

    for (final section in sections) {
      _scanSection(section, concepts, qaPairs, statements, enumerations);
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

    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('# ')) {
        flush();
        current = ContentSection(line.substring(2).trim());
        size = 0;
        continue;
      }
      if (_looksLikeHeading(line)) {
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

      final bulletList = _collectBulletList(lines, index, heading, line);
      if (bulletList != null) {
        enumerations.add(bulletList.list);
        index = bulletList.nextIndex;
        continue;
      }

      final inlineList = _parseInlineEnumeration(line, heading);
      if (inlineList != null) enumerations.add(inlineList);

      line = _stripBullet(line);
      if (line.isEmpty) continue;

      void addRelation(String kind, String term, String definition) {
        final cleanTerm = _cleanTerm(term);
        final cleanDefinition = _capitalize(_trimEnd(definition));
        if (_validTerm(cleanTerm) && _validDefinition(cleanDefinition)) {
          concepts.add(
            Concept(
              kind: kind,
              term: cleanTerm,
              definition: cleanDefinition,
              source: line,
              heading: heading,
            ),
          );
        }
      }

      final process = RegExp(
        r'^(.{2,80}?)\s+(?:involves?|consists of|includes?|requires?|occurs through|proceeds through)\s+(.{10,180})$',
        caseSensitive: false,
      ).firstMatch(line);
      if (process != null) {
        addRelation('process', process.group(1)!, process.group(2)!);
        continue;
      }

      final cause = RegExp(
        r'^(.{2,100}?)\s+(?:causes?|leads to|results in|is caused by)\s+(.{5,180})$',
        caseSensitive: false,
      ).firstMatch(line);
      if (cause != null) {
        addRelation('cause_effect', cause.group(1)!, cause.group(2)!);
        continue;
      }

      final comparison = RegExp(
        r'^(.{2,80}?)\s+(?:differs from|is different from|is compared with|whereas)\s+(.{5,180})$',
        caseSensitive: false,
      ).firstMatch(line);
      if (comparison != null) {
        addRelation('comparison', comparison.group(1)!, comparison.group(2)!);
        continue;
      }

      final example = RegExp(
        r'^(.{2,100}?)\s+(?:for example|such as)\s+(.{5,180})$',
        caseSensitive: false,
      ).firstMatch(line);
      if (example != null) {
        addRelation('example', example.group(1)!, example.group(2)!);
        continue;
      }

      final classification = RegExp(
        r'^(.{3,100}?)\s+(?:is a type of|are types of|is a kind of|are kinds of|includes)\s+(.{3,100})$',
        caseSensitive: false,
      ).firstMatch(line);
      if (classification != null) {
        addRelation(
          'classification',
          classification.group(1)!,
          classification.group(2)!,
        );
        continue;
      }

      if (line.endsWith('?') && line.length >= 10 && line.length <= 220) {
        if (index < lines.length) {
          final next = _stripBullet(lines[index]);
          if (!next.endsWith('?') && next.length >= 2 && next.length <= 300) {
            _addQa(qaPairs, line, next, heading, '$line $next');
            index++;
            continue;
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

      for (final sentence in _sentences(line)) {
        if (sentence.length > 400 || sentence.endsWith('?')) continue;
        final match = _verbPattern.firstMatch(sentence);
        var matched = false;
        if (match != null && match.start > 0) {
          final term = _cleanTerm(sentence.substring(0, match.start));
          final definition = sentence.substring(match.end).trim();
          if (_validTerm(term) && _validDefinition(definition)) {
            concepts.add(
              Concept(
                kind: 'definition',
                term: term,
                definition: _capitalize(_trimEnd(definition)),
                source: sentence,
                heading: heading,
              ),
            );
            matched = true;
          }
        }
        if (!matched && _isStudyWorthyStatement(sentence)) {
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

  static _BulletCollection? _collectBulletList(
    List<String> lines,
    int start,
    String heading,
    String lead,
  ) {
    if (start >= lines.length) return null;
    if (!_startsBullet(lines[start])) return null;
    final items = <String>[];
    var index = start;
    while (index < lines.length) {
      final raw = lines[index].trim();
      if (!_startsBullet(raw)) break;
      final item = _stripBullet(raw);
      if (item.isEmpty || item.length > 110) break;
      if (RegExp(r'[.!?]$').hasMatch(item)) break;
      items.add(_trimEnd(item));
      index++;
    }
    if (items.length < 3 || items.length > 20) return null;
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
      ),
      index,
    );
  }

  static EnumeratedList? _parseInlineEnumeration(String line, String heading) {
    final match = RegExp(r'^([^:]{3,110}:)\s*(.{20,320})$').firstMatch(line);
    if (match == null) return null;
    final right = match.group(2)!.trim();
    if (!right.contains(',') ||
        !RegExp(r',\s*(?:and|or)\s+', caseSensitive: false).hasMatch(right)) {
      return null;
    }
    final pieces = right
        .split(RegExp(r',\s*|\s+and\s+|\s+or\s+', caseSensitive: false))
        .map(_trimEnd)
        .where((item) => item.isNotEmpty)
        .toList();
    if (pieces.length < 3 || pieces.length > 16) return null;
    if (pieces.any((item) => item.length > 80 || item.split(' ').length > 8)) {
      return null;
    }
    final lead = _cleanLead(match.group(1)!);
    return EnumeratedList(
      prompt: lead.isEmpty
          ? 'List the items described in "${heading.isEmpty ? 'the source' : heading}".'
          : 'List: $lead',
      items: pieces,
      source: line,
      heading: heading,
    );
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
    final terms = <String>{};
    final sources = <String>{};
    for (final concept in concepts) {
      final term = _key(concept.term);
      final definition = _key(concept.definition);
      final source = _key(concept.source);
      if (term.isEmpty || definition.isEmpty) continue;
      if (!terms.add(term)) continue;
      if (!sources.add(source)) continue;
      var duplicate = false;
      for (final existing in out) {
        if (_jaccard(definition, _key(existing.definition)) >= 0.9) {
          duplicate = true;
          break;
        }
      }
      if (!duplicate) out.add(concept);
    }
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

  static double _jaccard(String a, String b) {
    final left = a.split(' ').where((word) => word.length > 2).toSet();
    final right = b.split(' ').where((word) => word.length > 2).toSet();
    if (left.isEmpty || right.isEmpty) return 0;
    return left.intersection(right).length / left.union(right).length;
  }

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
    r'\s(is defined as|are defined as|is known as|are known as|is called|are called|can be defined as|refers to|is referred to as|are referred to as|means|is|are)\s',
  );
}

class _BulletCollection {
  const _BulletCollection(this.list, this.nextIndex);

  final EnumeratedList list;
  final int nextIndex;
}
