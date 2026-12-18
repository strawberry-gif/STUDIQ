enum MatchResult { correct, close, wrong }

class AnswerMatcher {
  const AnswerMatcher._();

  static const _confusable = [
    ['hyper', 'hypo'],
    ['endo', 'exo'],
    ['inter', 'intra'],
    ['mito', 'meio'],
    ['macro', 'micro'],
    ['ab', 'ad'],
    ['af', 'ef'],
    ['an', 'cat'],
    ['im', 'em'],
    ['in', 'ex'],
    ['pre', 'pro'],
  ];

  static const _lookalikes = [
    ['prostate', 'prostrate'],
    ['latitude', 'altitude'],
    ['causal', 'casual'],
    ['complement', 'compliment'],
    ['principal', 'principle'],
    ['stationary', 'stationery'],
  ];

  static const _irregular = {
    'mitochondria': 'mitochondrion',
    'nuclei': 'nucleus',
    'bacteria': 'bacterium',
    'phenomena': 'phenomenon',
    'criteria': 'criterion',
    'stimuli': 'stimulus',
    'fungi': 'fungus',
    'data': 'datum',
  };

  static const _numbers = [
    'zero',
    'one',
    'two',
    'three',
    'four',
    'five',
    'six',
    'seven',
    'eight',
    'nine',
    'ten',
    'eleven',
    'twelve',
  ];

  static String normalize(String input) {
    var s = input.toLowerCase();
    s = s
        .replaceAll(RegExp(r'[\u2018\u2019]'), "'")
        .replaceAll('&', ' and ')
        .replaceAll(RegExp(r"[^a-z0-9\u00C0-\u024F\s]"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    s = s.replaceFirst(RegExp(r'^(the|a|an)\s+'), '');
    return s;
  }

  static Set<String> acceptable(String answer) {
    final set = <String>{};
    void add(String raw) {
      final value = normalize(raw);
      if (value.isNotEmpty) set.add(value);
    }

    add(answer);
    for (final m in RegExp(r'\(([^)]+)\)').allMatches(answer)) {
      add(m.group(1)!);
    }
    add(answer.replaceAll(RegExp(r'\([^)]*\)'), ' '));
    for (final part in answer.split(RegExp(r'\s*(?:/| or )\s*'))) {
      add(part);
      add(part.replaceAll(RegExp(r'\([^)]*\)'), ' '));
    }
    return set;
  }

  /// True when two answers name the same thing for grading/option purposes:
  /// equal after normalization, same tokens, plural/number canonical forms, or
  /// an initialism paired with its full name ("WHO" and
  /// "World Health Organization").
  static bool equivalent(String a, String b) {
    final left = normalize(a);
    final right = normalize(b);
    if (left.isEmpty || right.isEmpty) return false;
    if (left == right) return true;
    if (_canonical(left) == _canonical(right)) return true;
    if (_sameTokens(left, right)) return true;
    return _initialism(a, b) || _initialism(b, a);
  }

  static bool _initialism(String shortForm, String fullForm) {
    final raw = shortForm.trim();
    if (!RegExp(r'^[A-Za-z]{2,8}$').hasMatch(raw)) return false;
    final words = normalize(fullForm)
        .split(' ')
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.length < 2) return false;
    const joiners = {'and', 'of', 'the', 'for', 'in', 'on', 'to', 'a', 'an'};
    final significant = words.where((word) => !joiners.contains(word)).toList();
    if (significant.length < 2) return false;
    final initials = significant.map((word) => word[0]).join();
    return initials == raw.toLowerCase();
  }

  static MatchResult check(
    String input,
    String answer, {
    Iterable<String> otherTerms = const [],
  }) {
    final given = normalize(input);
    if (given.isEmpty) return MatchResult.wrong;
    final accepted = acceptable(answer);
    final canonical = _canonical(given);
    for (final target in accepted) {
      if (canonical == _canonical(target) || _sameTokens(given, target)) {
        return MatchResult.correct;
      }
      if (_initialism(input, target) || _initialism(target, input)) {
        return MatchResult.correct;
      }
    }
    if (otherTerms.any((t) => _canonical(normalize(t)) == canonical)) {
      return MatchResult.wrong;
    }
    for (final target in accepted) {
      if (_typoOnly(given, target)) return MatchResult.close;
    }
    return MatchResult.wrong;
  }

  static String _canonical(String value) => value
      .split(' ')
      .map((word) {
        final number = _numbers.indexOf(word);
        if (number >= 0) return '$number';
        final irregular = _irregular[word];
        if (irregular != null) return irregular;
        if (word.length > 4 && word.endsWith('ies')) {
          return '${word.substring(0, word.length - 3)}y';
        }
        if (RegExp(r'(ches|shes|sses|xes)$').hasMatch(word)) {
          return word.substring(0, word.length - 2);
        }
        if (word.length > 3 &&
            word.endsWith('s') &&
            !RegExp(r'(ss|is|us)$').hasMatch(word)) {
          return word.substring(0, word.length - 1);
        }
        return word;
      })
      .join(' ');

  static bool _typoOnly(String given, String target) {
    final a = given.split(' ');
    final b = target.split(' ');
    if (a.length != b.length) return false;
    var typos = 0;
    for (var i = 0; i < a.length; i++) {
      final x = _canonical(a[i]);
      final y = _canonical(b[i]);
      if (x == y) continue;
      if (y.length < 5 || RegExp(r'\d').hasMatch('$x$y')) return false;
      if (_lookalikes.any((p) => p.contains(x) && p.contains(y))) return false;
      for (final pair in _confusable) {
        if ((x.startsWith(pair[0]) && y.startsWith(pair[1])) ||
            (x.startsWith(pair[1]) && y.startsWith(pair[0]))) {
          return false;
        }
      }
      final allowed = y.length >= 12 ? 2 : 1;
      if (_distance(x, y) > allowed && _distance(a[i], b[i]) > allowed) {
        return false;
      }
      if (!_slip(x, y) && !_slip(a[i], b[i])) return false;
      typos++;
    }
    return typos == 1;
  }

  static bool _slip(String given, String target) {
    if (given.length != target.length) return true;
    final differ = [
      for (var i = 0; i < given.length; i++)
        if (given[i] != target[i]) i,
    ];
    final swapped =
        differ.length == 2 &&
        differ[1] == differ[0] + 1 &&
        given[differ[0]] == target[differ[1]] &&
        given[differ[1]] == target[differ[0]];
    if (swapped) return true;
    if (target.length < 10) {
      return differ.every(
        (i) => const ['iy', 'yi'].contains('${given[i]}${target[i]}'),
      );
    }
    return differ.every(
      (i) => 'aeiouy'.contains(given[i]) && 'aeiouy'.contains(target[i]),
    );
  }

  static List<String> answerItems(String answer) => answer
      .split(RegExp(r'\r?\n|\s*[;|]\s*'))
      .map(_stripMarker)
      .where((part) => part.isNotEmpty)
      .toList();

  static List<String> givenItems(String input) => input
      .split(RegExp(r'\r?\n|\s*[;,|]\s*'))
      .map(_stripMarker)
      .where((part) => part.isNotEmpty)
      .toList();

  static String _stripMarker(String part) => part
      .trim()
      .replaceFirst(RegExp(r'^(?:[\-\u2022]|\d+[.)])\s*'), '')
      .trim();

  static List<String> _givenFor(String input, List<String> expected) {
    final given = [
      for (final part in givenItems(input))
        part.replaceFirst(RegExp(r'^and\s+', caseSensitive: false), ''),
    ];
    return [for (final part in given) ..._split(part, expected)];
  }

  static List<String> _split(String part, List<String> expected) {
    bool known(String value) =>
        expected.any((e) => check(value, e) != MatchResult.wrong);
    if (known(part)) return [part];
    final joints = RegExp(
      r'\s+and\s+',
      caseSensitive: false,
    ).allMatches(part).toList();
    for (final joint in joints) {
      final left = part.substring(0, joint.start);
      if (!known(left)) continue;
      final rest = _split(part.substring(joint.end), expected);
      if (rest.every(known)) return [left, ...rest];
    }
    return part
        .split(RegExp(r'\s+and\s+', caseSensitive: false))
        .where((p) => p.trim().isNotEmpty)
        .toList();
  }

  static List<String> missingItems(String input, String answer) {
    final expected = answerItems(answer);
    final given = _givenFor(input, expected);
    final used = <int>{};
    final missing = <String>[];
    for (final target in expected) {
      var found = false;
      for (var i = 0; i < given.length && !found; i++) {
        if (used.contains(i)) continue;
        if (check(given[i], target, otherTerms: expected) !=
            MatchResult.wrong) {
          used.add(i);
          found = true;
        }
      }
      if (!found) missing.add(target);
    }
    return missing;
  }

  static MatchResult checkList(
    String input,
    String answer, {
    bool ordered = false,
  }) {
    final expected = answerItems(answer);
    final given = _givenFor(input, expected);
    if (expected.length < 2 || given.isEmpty) return MatchResult.wrong;
    final matched = expected.length - missingItems(input, answer).length;
    if (matched == expected.length && given.length == expected.length) {
      if (!ordered) return MatchResult.correct;
      for (var i = 0; i < expected.length; i++) {
        if (check(given[i], expected[i], otherTerms: expected) ==
            MatchResult.wrong) {
          return MatchResult.close;
        }
      }
      return MatchResult.correct;
    }
    return matched >= (expected.length * 0.7).ceil()
        ? MatchResult.close
        : MatchResult.wrong;
  }

  static bool _sameTokens(String a, String b) {
    final ta = a.split(' ')..sort();
    final tb = b.split(' ')..sort();
    if (ta.length != tb.length || ta.length < 2) return false;
    for (var i = 0; i < ta.length; i++) {
      if (ta[i] != tb[i]) return false;
    }
    return true;
  }

  static int _distance(String a, String b) {
    final rows = List.generate(
      a.length + 1,
      (i) => List<int>.generate(
        b.length + 1,
        (j) => i == 0 ? j : (j == 0 ? i : 0),
      ),
    );
    for (var i = 1; i <= a.length; i++) {
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        var best = rows[i - 1][j] + 1;
        if (rows[i][j - 1] + 1 < best) best = rows[i][j - 1] + 1;
        if (rows[i - 1][j - 1] + cost < best) best = rows[i - 1][j - 1] + cost;
        if (i > 1 &&
            j > 1 &&
            a[i - 1] == b[j - 2] &&
            a[i - 2] == b[j - 1] &&
            rows[i - 2][j - 2] + 1 < best) {
          best = rows[i - 2][j - 2] + 1;
        }
        rows[i][j] = best;
      }
    }
    return rows[a.length][b.length];
  }
}
