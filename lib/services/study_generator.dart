import 'dart:math';

import '../data/models.dart';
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

  int get definitionCount => facts.where((f) => f.kind != 'statement').length;
  bool get isEmpty => items.isEmpty;
}

class TextSection {
  TextSection(this.heading);

  final String heading;
  final List<String> lines = [];
}

class TextChunker {
  const TextChunker._();

  static const int maxChunkChars = 6000;

  static List<TextSection> sections(String text) {
    final result = <TextSection>[];
    var current = TextSection('');
    var size = 0;

    void flush() {
      if (current.lines.isNotEmpty) result.add(current);
    }

    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('# ')) {
        flush();
        current = TextSection(line.substring(2).trim());
        size = 0;
        continue;
      }
      if (_looksLikeHeading(line)) {
        flush();
        current = TextSection(_cleanHeading(line));
        size = 0;
        continue;
      }
      if (size + line.length > maxChunkChars && current.lines.isNotEmpty) {
        flush();
        current = TextSection(current.heading);
        size = 0;
      }
      current.lines.add(line);
      size += line.length;
    }
    flush();
    return result;
  }

  static List<String> headings(String text) {
    final out = <String>[];
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.startsWith('# ')) {
        out.add(line.substring(2).trim());
      } else if (_looksLikeHeading(line)) {
        out.add(_cleanHeading(line));
      }
    }
    return out;
  }

  static String _cleanHeading(String line) =>
      line.replaceAll(RegExp(r':$'), '').trim();

  static final _headingKeyword = RegExp(
    r'^(chapter|unit|lesson|module|topic|section|part)\s+[\dIVXivx]+',
    caseSensitive: false,
  );
  static final _numbered = RegExp(r'^(\d+(\.\d+)*|[IVXLC]+)[.)]\s+\S');

  static bool _looksLikeHeading(String line) {
    if (line.length < 3 || line.length > 80) return false;
    if (RegExp(r'^[\u2022\u25CF\u25AA\-\*]').hasMatch(line)) return false;
    if (line.contains('?')) return false;
    final body = line.endsWith(':') ? line.substring(0, line.length - 1) : line;
    if (body.contains(':') || RegExp(r'[.;,!]$').hasMatch(body)) return false;
    final words = body.split(RegExp(r'\s+'));
    if (words.length > 9) return false;
    if (_headingKeyword.hasMatch(body)) return true;
    final letters = body.replaceAll(RegExp(r'[^A-Za-z]'), '');
    if (letters.length >= 4 && letters == letters.toUpperCase()) return true;
    if (_numbered.hasMatch(body) && words.length <= 8) {
      final rest = body.replaceFirst(RegExp(r'^[\w.]+[.)]\s+'), '');
      return rest.isNotEmpty &&
          RegExp(r'^[A-Z]').hasMatch(rest) &&
          !rest.contains(' is ');
    }
    if (line.endsWith(':') && words.length <= 6) return true;
    if (words.length >= 2 && words.length <= 7) {
      final small = {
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
          .where((w) => !small.contains(w.toLowerCase()))
          .toList();
      final capitalized = significant.where(
        (w) => RegExp(r'^[A-Z0-9]').hasMatch(w),
      );
      return significant.isNotEmpty &&
          capitalized.length == significant.length &&
          words.first.isNotEmpty &&
          !RegExp(r'\b(is|are|was|were|has|have)\b').hasMatch(body);
    }
    return false;
  }
}

class _Candidate {
  _Candidate(this.kind, this.term, this.definition, this.source, this.heading);

  final String kind;
  final String term;
  final String definition;
  final String source;
  final String heading;
}

class StudyGenerator {
  const StudyGenerator._();

  static const _labelTerms = {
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
  static const _badTermWords = {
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
  static final _verbPattern = RegExp(
    r'\s(is defined as|are defined as|is known as|are known as|is called|are called|can be defined as|refers to|is referred to as|are referred to as|means|is|are)\s',
  );
  static final _cue = RegExp(
    r'\b(important|key|main|primary|essential|must|always|never|critical|significant|consists of|includes|types of|purpose of|function of|results in|is used to|are used to|is responsible for|are responsible for)\b',
    caseSensitive: false,
  );
  static final _abbrevProtect = RegExp(
    r'\b(e\.g|i\.e|etc|vs|Dr|Mr|Mrs|Ms|Prof|Fig|No|approx|Inc|Jr|Sr|St)\.',
  );
  static final _bulletPrefix = RegExp(
    r'^(?:[\u2022\u25CF\u25AA\u25E6\-\*\u2013]|\(?\d{1,2}[.)]|[a-zA-Z][.)])\s+',
  );

  static List<String> outline(String text) => TextChunker.headings(text);

  static GenerationResult generate(
    String text, {
    int seed = 7,
    int maxFacts = 400,
  }) {
    final sections = TextChunker.sections(text);
    final candidates = <_Candidate>[];
    final statementPool = <_Candidate>[];

    for (final section in sections) {
      _scanSection(section, candidates, statementPool);
      if (candidates.length >= maxFacts * 2) break;
    }

    final facts = <Fact>[];
    final seenTerms = <String>{};
    final seenDefinitions = <String>[];
    for (final c in candidates) {
      final key = _normKey(c.term);
      if (key.isEmpty || !seenTerms.add(key)) continue;
      final definitionKey = _normKey(c.definition);
      if (definitionKey.isEmpty) continue;
      if (seenDefinitions.any((d) => _jaccard(d, definitionKey) >= 0.82)) {
        continue;
      }
      seenDefinitions.add(definitionKey);
      facts.add(
        Fact(
          kind: c.kind,
          term: c.term,
          definition: c.definition,
          source: c.source,
          heading: c.heading,
        ),
      );
      if (facts.length >= maxFacts) break;
    }

    final usedSources = facts.map((f) => f.source).toSet();
    final knownTerms = facts
        .where((f) => f.kind == 'definition')
        .map((f) => f.term)
        .toList();
    var statementCount = 0;
    final statementSeen = <String>{};
    for (final s in statementPool) {
      if (statementCount >= 240) break;
      if (usedSources.contains(s.source) || !statementSeen.add(s.source)) {
        continue;
      }
      facts.add(
        Fact(
          kind: 'statement',
          term: s.heading.isEmpty ? 'Key point' : s.heading,
          definition: s.definition,
          source: s.source,
          heading: s.heading,
        ),
      );
      statementCount++;
    }

    final items = QuestionQualityValidator.validateItems(
      _buildItems(facts, knownTerms, Random(seed)),
    );
    return GenerationResult(
      facts: facts,
      items: items,
      headings: TextChunker.headings(text),
    );
  }

  static String _normKey(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  static String _stripBullet(String line) =>
      line.replaceFirst(_bulletPrefix, '').trim();

  static List<String> _sentences(String line) {
    final protected = line.replaceAllMapped(
      _abbrevProtect,
      (m) => '${m[1]}\u0001',
    );
    final parts = protected.split(RegExp(r'(?<=[.!?])\s+(?=[A-Z0-9"\u201C(])'));
    return parts
        .map((p) => p.replaceAll('\u0001', '.').trim())
        .where((p) => p.isNotEmpty)
        .toList();
  }

  static int _words(String s) =>
      s.trim().isEmpty ? 0 : s.trim().split(RegExp(r'\s+')).length;

  static String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  static String _trimEnd(String s) =>
      s.replaceAll(RegExp(r'[\s.;,]+$'), '').trim();

  static bool _validTerm(String term) {
    final t = term.trim();
    if (t.length < 2 || t.length > 70) return false;
    final words = t.split(RegExp(r'\s+'));
    if (words.length > 7) return false;
    if (_labelTerms.contains(t.toLowerCase())) return false;
    if (RegExp(r'[,;!?]|https?:|www\.|@').hasMatch(t)) return false;
    if (RegExp(r'^\d+([.:]\d+)*$').hasMatch(t)) return false;
    if (!RegExp(r'[A-Za-z]').hasMatch(t)) return false;
    for (final w in words) {
      if (_badTermWords.contains(
        w.toLowerCase().replaceAll(RegExp(r'[^a-z]'), ''),
      )) {
        return false;
      }
    }
    return true;
  }

  static bool _validDefinition(String def) {
    final d = def.trim();
    if (_words(d) < 4 || d.length < 18 || d.length > 400) return false;
    if (RegExp(r'^(not|also|then)\b', caseSensitive: false).hasMatch(d)) {
      return false;
    }
    return true;
  }

  static void _scanSection(
    TextSection section,
    List<_Candidate> out,
    List<_Candidate> statements,
  ) {
    final lines = section.lines;
    final heading = section.heading;
    String? pendingQuestion;
    var i = 0;
    while (i < lines.length) {
      var line = lines[i];
      i++;

      final inlineQa = RegExp(
        r'^(.{8,200}\?)\s*(?:answer|ans|a)\s*[:\-]\s*(.{2,300})$',
        caseSensitive: false,
      ).firstMatch(_stripBullet(line));
      if (inlineQa != null) {
        _addQa(out, inlineQa.group(1)!, inlineQa.group(2)!, heading);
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
        _addQa(out, pendingQuestion, aLabel.group(1)!, heading);
        pendingQuestion = null;
        continue;
      }

      line = _stripBullet(line);
      if (line.isEmpty) continue;

      void addRelation(String kind, String term, String definition) {
        final cleanTerm = _cleanTerm(term);
        final cleanDefinition = _capitalize(_trimEnd(definition));
        if (_validTerm(cleanTerm) && _validDefinition(cleanDefinition)) {
          out.add(_Candidate(kind, cleanTerm, cleanDefinition, line, heading));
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
        if (i < lines.length) {
          final next = _stripBullet(lines[i]);
          if (!next.endsWith('?') && next.length >= 2 && next.length <= 300) {
            _addQa(out, line, next, heading);
            i++;
            continue;
          }
        }
        continue;
      }

      final colon = RegExp(r'^([^:]{2,70}?)\s*:\s+(.{15,})$').firstMatch(line);
      if (colon != null) {
        final term = _cleanTerm(colon.group(1)!);
        final def = colon.group(2)!.trim();
        if (_validTerm(term) && _validDefinition(def)) {
          out.add(
            _Candidate(
              'definition',
              term,
              _capitalize(_trimEnd(def)),
              line,
              heading,
            ),
          );
          continue;
        }
      }

      final dash = RegExp(r'^(.{2,70}?)\s+[-\u2013\u2014]\s+(.{15,})$')
          .firstMatch(line);
      if (dash != null) {
        final term = _cleanTerm(dash.group(1)!);
        final def = dash.group(2)!.trim();
        if (_validTerm(term) && _validDefinition(def)) {
          out.add(
            _Candidate(
              'definition',
              term,
              _capitalize(_trimEnd(def)),
              line,
              heading,
            ),
          );
          continue;
        }
      }

      for (final sentence in _sentences(line)) {
        if (sentence.length > 400 || sentence.endsWith('?')) continue;
        final m = _verbPattern.firstMatch(sentence);
        var matched = false;
        if (m != null && m.start > 0) {
          final term = _cleanTerm(sentence.substring(0, m.start));
          final def = sentence.substring(m.end).trim();
          if (_validTerm(term) && _validDefinition(def)) {
            out.add(
              _Candidate(
                'definition',
                term,
                _capitalize(_trimEnd(def)),
                sentence,
                heading,
              ),
            );
            matched = true;
          }
        }
        // Keep useful explanatory sentences even when they do not contain one
        // of the old cue words. This is the main fallback for ordinary
        // paragraph-style reviewers, which are common in PDFs and DOCX files.
        if (!matched && _isStudyWorthyStatement(sentence)) {
          statements.add(
            _Candidate(
              'statement',
              heading,
              _trimEnd(sentence),
              sentence,
              heading,
            ),
          );
        }
      }
    }
  }

  static bool _isStudyWorthyStatement(String sentence) {
    final text = sentence.trim();
    if (text.length < 38 || text.length > 320) return false;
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
    // Prefer sentences that communicate a fact, relationship, process,
    // example, cause, comparison, or measurable detail.
    return _cue.hasMatch(text) ||
        RegExp(
          r'\b(because|therefore|thus|causes?|caused|leads? to|result(?:s|ed) in|'
          r'consists? of|includes?|such as|for example|compared with|'
          r'unlike|whereas|first|second|third|finally|occurs?|happens?|changes?|'
          r'contains?|produces?|forms?|moves?|absorbs?|releases?|requires?|'
          r'allows?|prevents?|provides?|becomes?|remains?|\d+(?:\.\d+)?%?)\b',
          caseSensitive: false,
        ).hasMatch(text) ||
        (text.contains(' is ') ||
            text.contains(' are ') ||
            text.contains(' was ') ||
            text.contains(' were '));
  }

  static String _cleanTerm(String raw) {
    var t = raw.trim();
    t = t.replaceFirst(RegExp(r'^(the|a|an)\s+', caseSensitive: false), '');
    t = t.replaceAll(RegExp(r'^[\"\u201C\u2018]|[\"\u201D\u2019]$'), '').trim();
    return t;
  }

  static void _addQa(List<_Candidate> out, String q, String a, String heading) {
    final question = q.trim();
    final answer = _trimEnd(a);
    if (question.length < 8 || answer.isEmpty) return;
    out.add(_Candidate('qa', question, answer, '$question $answer', heading));
  }

  static String _mask(String def, String term) {
    var masked = def;
    final names = <String>{term};
    final base = term.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();
    if (base.isNotEmpty) names.add(base);
    for (final m in RegExp(r'\(([^)]+)\)').allMatches(term)) {
      names.add(m.group(1)!.trim());
    }
    final sorted = names.where((n) => n.length >= 2).toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final n in sorted) {
      masked = masked.replaceAll(
        RegExp(r'\b' + RegExp.escape(n) + r'\b', caseSensitive: false),
        '_____',
      );
    }
    return masked;
  }

  static Set<String> _wordSet(String s) => s
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9]+'))
      .where((w) => w.length > 2)
      .toSet();

  static double _jaccard(String a, String b) {
    final sa = _wordSet(a);
    final sb = _wordSet(b);
    if (sa.isEmpty || sb.isEmpty) return 0;
    return sa.intersection(sb).length / sa.union(sb).length;
  }

  static List<String>? _pickDistractors(
    int index,
    List<Fact> facts,
    String Function(Fact) pick,
    bool Function(Fact, Fact) allowed,
    Random rng,
  ) {
    final correct = facts[index];
    final correctText = pick(correct);
    final pool = <int>[];
    for (var j = 0; j < facts.length; j++) {
      if (j == index || facts[j].kind != correct.kind) continue;
      if (!allowed(correct, facts[j])) continue;
      pool.add(j);
    }
    pool.shuffle(rng);
    pool.sort((a, b) {
      final sa = facts[a].heading == correct.heading ? 0 : 1;
      final sb = facts[b].heading == correct.heading ? 0 : 1;
      return sa.compareTo(sb);
    });
    final chosen = <String>[];
    final seen = <String>{_normKey(correctText)};
    for (final j in pool) {
      final text = pick(facts[j]);
      final key = _normKey(text);
      if (key.isEmpty || seen.contains(key)) continue;
      if (key.contains(_normKey(correctText)) ||
          _normKey(correctText).contains(key)) {
        continue;
      }
      seen.add(key);
      chosen.add(text);
      if (chosen.length == 3) return chosen;
    }
    return null;
  }

  static List<String> _shuffleOptions(List<String> options, Random rng) {
    final out = Set<String>.from(options)
        .where((o) => o.trim().isNotEmpty)
        .toList();
    out.shuffle(rng);
    return out;
  }

  static List<StudyItem> _buildItems(
    List<Fact> facts,
    List<String> knownTerms,
    Random rng,
  ) {
    final items = <StudyItem>[];
    for (var i = 0; i < facts.length; i++) {
      final fact = facts[i];
      if (fact.kind == 'statement') {
        items.add(
          StudyItem(
            factIndex: i,
            type: ItemType.trueFalse,
            prompt: fact.definition,
            answer: 'True',
            options: const ['True', 'False'],
            explanation: 'This statement appears in your document.',
            source: fact.source,
          ),
        );
        final cloze = _cloze(fact.definition, knownTerms);
        if (cloze != null) {
          items.add(
            StudyItem(
              factIndex: i,
              type: ItemType.identification,
              prompt: 'Fill in the blank:\n${cloze.$1}',
              answer: cloze.$2,
              explanation: 'From your document.',
              source: fact.source,
            ),
          );
        }
        continue;
      }

      final isQa = fact.kind == 'qa';
      items.add(
        StudyItem(
          factIndex: i,
          type: ItemType.flashcard,
          prompt: fact.term,
          answer: fact.definition,
          explanation: 'From your document.',
          source: fact.source,
        ),
      );

      if (isQa) {
        if (_words(fact.definition) <= 8 && fact.definition.length <= 80) {
          items.add(
            StudyItem(
              factIndex: i,
              type: ItemType.identification,
              prompt: fact.term,
              answer: fact.definition,
              explanation: 'From your document.',
              source: fact.source,
            ),
          );
        }
        if (fact.definition.length <= 100) {
          final d = _pickDistractors(
            i,
            facts,
            (f) => f.definition,
            (a, b) => b.definition.length <= 100,
            rng,
          );
          if (d != null) {
            items.add(
              StudyItem(
                factIndex: i,
                type: ItemType.multipleChoice,
                prompt: fact.term,
                answer: fact.definition,
                options: _shuffleOptions([fact.definition, ...d], rng),
                explanation: 'From your document.',
                source: fact.source,
              ),
            );
          }
        }
        continue;
      }

      final masked = _mask(fact.definition, fact.term);
      final maskedWords = _words(masked);
      if (maskedWords >= 5 && _words(fact.term) <= 6) {
        items.add(
          StudyItem(
            factIndex: i,
            type: ItemType.identification,
            prompt: masked,
            answer: fact.term,
            explanation: 'From your document.',
            source: fact.source,
          ),
        );
      }

      var madeMcq = false;
      if (fact.definition.length <= 180) {
        final d = _pickDistractors(
          i,
          facts,
          (f) => f.definition,
          (a, b) =>
              b.definition.length <= 180 &&
              _jaccard(a.definition, b.definition) < 0.45,
          rng,
        );
        if (d != null) {
          items.add(
            StudyItem(
              factIndex: i,
              type: ItemType.multipleChoice,
              prompt: 'Which statement best describes "${fact.term}"?',
              answer: fact.definition,
              options: _shuffleOptions([fact.definition, ...d], rng),
              explanation: 'From your document.',
              source: fact.source,
            ),
          );
          madeMcq = true;
        }
      }
      if (!madeMcq && maskedWords >= 4) {
        final d = _pickDistractors(
          i,
          facts,
          (f) => f.term,
          (a, b) => true,
          rng,
        );
        if (d != null) {
          items.add(
            StudyItem(
              factIndex: i,
              type: ItemType.multipleChoice,
              prompt: 'Which term best matches this description?\n\n$masked',
              answer: fact.term,
              options: _shuffleOptions([fact.term, ...d], rng),
              explanation: 'From your document.',
              source: fact.source,
            ),
          );
        }
      }

      if (fact.definition.length <= 280) {
        String? otherDef;
        final sameSection = <int>[];
        final otherSection = <int>[];
        for (var j = 0; j < facts.length; j++) {
          if (j == i || facts[j].kind != 'definition') continue;
          if (facts[j].definition.length > 280) continue;
          if (_jaccard(fact.definition, facts[j].definition) >= 0.4) continue;
          if (facts[j].heading.isNotEmpty &&
              fact.heading.isNotEmpty &&
              facts[j].heading == fact.heading) {
            sameSection.add(j);
          } else {
            otherSection.add(j);
          }
        }
        final candidates = sameSection.isNotEmpty ? sameSection : otherSection;
        if (candidates.isNotEmpty) {
          candidates.shuffle(rng);
          otherDef = facts[candidates.first].definition;
        }
        final makeFalse = otherDef != null && rng.nextDouble() < 0.5;
        items.add(
          StudyItem(
            factIndex: i,
            type: ItemType.trueFalse,
            prompt: '${fact.term}: ${makeFalse ? otherDef : fact.definition}',
            answer: makeFalse ? 'False' : 'True',
            options: const ['True', 'False'],
            explanation: makeFalse
                ? 'False. Your document says "${fact.term}": ${fact.definition}'
                : 'True. This matches your document.',
            source: fact.source,
          ),
        );
      }
    }
    return items;
  }

  static (String, String)? _cloze(String sentence, List<String> knownTerms) {
    String? best;
    for (final term in knownTerms) {
      if (term.length < 3) continue;
      final re = RegExp(
        r'\b' + RegExp.escape(term) + r'\b',
        caseSensitive: false,
      );
      if (re.hasMatch(sentence) &&
          (best == null || term.length > best.length)) {
        best = term;
      }
    }
    if (best != null) {
      final re = RegExp(
        r'\b' + RegExp.escape(best) + r'\b',
        caseSensitive: false,
      );
      final match = re.firstMatch(sentence)!;
      final blanked = sentence.replaceAll(re, '_____');
      if (_words(blanked.replaceAll('_____', '')) >= 5) {
        return (blanked, sentence.substring(match.start, match.end));
      }
    }
    final numbers = RegExp(r'\b\d{2,4}(?:\.\d+)?%?')
        .allMatches(sentence)
        .toList();
    if (numbers.length == 1) {
      final n = numbers.first;
      final blanked = sentence.replaceRange(n.start, n.end, '_____');
      return (blanked, n.group(0)!);
    }
    return null;
  }
}
