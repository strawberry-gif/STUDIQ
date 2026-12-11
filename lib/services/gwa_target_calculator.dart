class GwaTargetCalculator {
  const GwaTargetCalculator._();

  /// Returns the score needed on the next assessment to reach a target
  /// category percentage after combining current and upcoming points.
  /// Returns null when impossible or invalid.
  static double? requiredScore({
    required double currentEarned,
    required double currentPossible,
    required double nextPossible,
    required double targetPercent,
  }) {
    if (currentEarned < 0 ||
        currentPossible < 0 ||
        nextPossible <= 0 ||
        targetPercent < 0 ||
        targetPercent > 100) {
      return null;
    }
    final neededTotal =
        (targetPercent / 100) * (currentPossible + nextPossible);
    final needed = neededTotal - currentEarned;
    if (needed < 0) return 0;
    if (needed > nextPossible) return null;
    return needed;
  }
}
