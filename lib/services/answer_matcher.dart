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
    final set = <String>{normalize(answer)};
    final paren = RegExp(r'\(([^)]+)\)').allMatches(answer);
    for (final m in paren) {
      set.add(normalize(m.group(1)!));
    }
    final stripped = answer.replaceAll(RegExp(r'\([^)]*\)'), ' ');
    set.add(normalize(stripped));
    for (final part in answer.split(RegExp(r'\s*(?:/| or )\s*'))) {
      if (part.trim().isNotEmpty) set.add(normalize(part));
    }
    set.removeWhere((e) => e.isEmpty);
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
