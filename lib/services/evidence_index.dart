import '../data/models.dart';
import 'content_analysis.dart';
import 'question_quality_validator.dart';

class Passage {
  const Passage({required this.section, required this.number});

  final String section;
  final int number;

  String get label => section.isEmpty
      ? 'Passage $number'
      : 'Section “$section”, passage $number';
}

class EvidenceIndex {
  EvidenceIndex(this.analysis) {
    for (final section in analysis.sections) {
      for (var i = 0; i < section.lines.length; i++) {
        _lines.add((
          _key(section.lines[i]),
          Passage(section: section.heading.trim(), number: i + 1),
        ));
      }
    }
    for (final c in analysis.concepts) {
      _roles(c.source, [c.term, c.definition]);
    }
    for (final f in analysis.facts) {
      _roles(f.source, [
        f.subject,
        f.object,
        '${f.verb} ${f.object}',
        f.source,
      ]);
    }
    for (final c in analysis.causes) {
      _roles(c.source, [
        c.cause,
        c.effect,
        for (final concept in analysis.concepts)
          if (_key(c.cause).contains(_key(concept.term))) concept.term,
      ]);
    }
    for (final c in analysis.contrasts) {
      _roles(c.source, [c.subject, c.other, c.source]);
    }
    for (final c in analysis.comparisons) {
      _roles(c.source, [c.subject, c.other, c.source]);
    }
    for (final e in analysis.examples) {
      _roles(e.source, [e.example, e.concept]);
    }
    for (final q in analysis.qaPairs) {
      _roles(q.source, [q.answer]);
    }
    for (final list in analysis.enumerations) {
      _roles(list.source, [...list.items, list.answer]);
    }
  }

  final ContentAnalysis analysis;
  final List<(String, Passage)> _lines = [];
  final Map<String, Set<String>> _slots = {};
  final Map<String, Passage?> _located = {};

  static String _key(String value) => QuestionQualityValidator.normalize(value);

  static String _slot(String value) =>
      _key(value.replaceAll(RegExp(r'\s*\([^)]*\)'), ''))
          .replaceFirst(RegExp(r's$'), '');

  void _roles(String sentence, List<String> values) =>
      _slots.putIfAbsent(sentence, () => {}).addAll(values.map(_slot));

  Passage? locate(String sentence) => _located.putIfAbsent(sentence, () {
    final needles = [
      sentence,
      for (final list in analysis.enumerations)
        if (list.source == sentence) ...[
          if (sentence.contains(':')) sentence.split(':').first,
          list.items.first,
        ],
    ];
    for (final needle in needles.map(_key)) {
      if (needle.isEmpty) continue;
      for (final (text, passage) in _lines) {
        if (text.contains(needle)) return passage;
      }
    }
    return null;
  });

  bool supports(ItemType type, String source, String answer) {
    final sentences = source.split('\n');
    if (sentences.any((s) => !_slots.containsKey(s) || locate(s) == null)) {
      return false;
    }
    if (type == ItemType.trueFalse) return true;
    final wanted = _slot(answer);
    return sentences.any((s) => _slots[s]!.contains(wanted));
  }

  String citation(String source) => {
    for (final sentence in source.split('\n'))
      if (locate(sentence) case final passage?) passage.label,
  }.join(' and ');
}
