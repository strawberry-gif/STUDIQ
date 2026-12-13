enum MatchResult { correct, close, wrong }

class AnswerMatcher {
  const AnswerMatcher._();

  static String normalize(String input) {
    var s = input.toLowerCase();
    s = s
        .replaceAll(RegExp(r'[\u2018\u2019]'), "'")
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

  static MatchResult check(String input, String answer) {
    final given = normalize(input);
    if (given.isEmpty) return MatchResult.wrong;
    final accepted = acceptable(answer);
    for (final target in accepted) {
      if (given == target || _singular(given) == _singular(target)) {
        return MatchResult.correct;
      }
      if (_sameTokens(given, target)) return MatchResult.correct;
    }
    for (final target in accepted) {
      final allowed = target.length <= 4
          ? 0
          : target.length <= 8
          ? 1
          : 2;
      if (allowed > 0 && _distance(given, target) <= allowed) {
        return MatchResult.close;
      }
    }
    return MatchResult.wrong;
  }

  static List<String> answerItems(String answer) => answer
      .split(RegExp(r'\r?\n|\s*[;|]\s*'))
      .map(
        (part) => part.replaceFirst(RegExp(r'^[\-\u2022\d.)]+\s*'), '').trim(),
      )
      .where((part) => part.isNotEmpty)
      .toList();

  static List<String> givenItems(String input) => input
      .split(RegExp(r'\r?\n|\s*[;,|]\s*'))
      .map(
        (part) => part.replaceFirst(RegExp(r'^[\-\u2022\d.)]+\s*'), '').trim(),
      )
      .where((part) => part.isNotEmpty)
      .toList();

  static MatchResult checkList(String input, String answer) {
    final expected = answerItems(answer);
    final given = givenItems(input);
    if (expected.length < 2 || given.isEmpty) return MatchResult.wrong;

    var matched = 0;
    final used = <int>{};
    for (final target in expected) {
      for (var i = 0; i < given.length; i++) {
        if (used.contains(i)) continue;
        final result = check(given[i], target);
        if (result != MatchResult.wrong) {
          used.add(i);
          matched++;
          break;
        }
      }
    }
    if (matched == expected.length) return MatchResult.correct;
    final needed = (expected.length * 0.7).ceil();
    if (matched >= needed) return MatchResult.close;
    return MatchResult.wrong;
  }

  static String _singular(String s) =>
      s.length > 3 && s.endsWith('s') ? s.substring(0, s.length - 1) : s;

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
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final curr = List<int>.filled(b.length + 1, 0);
      curr[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        final best = [
          prev[j] + 1,
          curr[j - 1] + 1,
          prev[j - 1] + cost,
        ].reduce((x, y) => x < y ? x : y);
        curr[j] = best;
      }
      prev = curr;
    }
    return prev[b.length];
  }
}
