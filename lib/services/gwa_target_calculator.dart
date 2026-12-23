import '../data/models.dart';

enum TargetFeasibility {
  achieved,
  achievable,
  difficult,
  impossible,
  incomplete,
}

class SubjectTargetResult {
  const SubjectTargetResult({
    required this.target,
    required this.currentPercentage,
    required this.remainingWeight,
    required this.maximumPercentage,
    required this.requiredAverage,
    required this.feasibility,
    required this.message,
  });

  final double target;
  final double currentPercentage;
  final double remainingWeight;
  final double maximumPercentage;
  final double? requiredAverage;
  final TargetFeasibility feasibility;
  final String message;

  bool get isFeasible =>
      feasibility == TargetFeasibility.achieved ||
      feasibility == TargetFeasibility.achievable ||
      feasibility == TargetFeasibility.difficult;
}

class GwaTargetCalculator {
  const GwaTargetCalculator._();

  static double? requiredScore({
    required double currentEarned,
    required double currentPossible,
    required double nextPossible,
    required double targetPercent,
  }) {
    if (!currentEarned.isFinite ||
        !currentPossible.isFinite ||
        !nextPossible.isFinite ||
        !targetPercent.isFinite ||
        currentEarned < 0 ||
        currentPossible < 0 ||
        currentEarned > currentPossible ||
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

  static SubjectTargetResult subjectTarget({
    required double target,
    required GradeSnapshot snapshot,
  }) {
    if (!target.isFinite || target < 0 || target > 100) {
      return SubjectTargetResult(
        target: target,
        currentPercentage: snapshot.knownContribution,
        remainingWeight: snapshot.remainingWeight,
        maximumPercentage: snapshot.maximumPercentage,
        requiredAverage: null,
        feasibility: TargetFeasibility.incomplete,
        message: 'Enter a target between 0% and 100%.',
      );
    }
    if (snapshot.state == GradeState.empty) {
      return SubjectTargetResult(
        target: target,
        currentPercentage: 0,
        remainingWeight: 0,
        maximumPercentage: 0,
        requiredAverage: null,
        feasibility: TargetFeasibility.incomplete,
        message: 'Add grading criteria first.',
      );
    }
    if (snapshot.hasInvalidScores || snapshot.state == GradeState.invalidScores) {
      return SubjectTargetResult(
        target: target,
        currentPercentage: snapshot.knownContribution,
        remainingWeight: snapshot.remainingWeight,
        maximumPercentage: snapshot.maximumPercentage,
        requiredAverage: null,
        feasibility: TargetFeasibility.incomplete,
        message: 'Fix invalid scores before planning a target.',
      );
    }
    if (snapshot.hasBlankCriterionNames) {
      return SubjectTargetResult(
        target: target,
        currentPercentage: snapshot.knownContribution,
        remainingWeight: snapshot.remainingWeight,
        maximumPercentage: snapshot.maximumPercentage,
        requiredAverage: null,
        feasibility: TargetFeasibility.incomplete,
        message: 'Name every criterion before planning a target.',
      );
    }
    if (snapshot.hasDuplicateCriterionNames) {
      return SubjectTargetResult(
        target: target,
        currentPercentage: snapshot.knownContribution,
        remainingWeight: snapshot.remainingWeight,
        maximumPercentage: snapshot.maximumPercentage,
        requiredAverage: null,
        feasibility: TargetFeasibility.incomplete,
        message: 'Criterion names must be unique before planning a target.',
      );
    }
    if (snapshot.hasInvalidWeights ||
        snapshot.state == GradeState.invalidWeights) {
      return SubjectTargetResult(
        target: target,
        currentPercentage: snapshot.knownContribution,
        remainingWeight: snapshot.remainingWeight,
        maximumPercentage: snapshot.maximumPercentage,
        requiredAverage: null,
        feasibility: TargetFeasibility.incomplete,
        message:
            'Weights total ${_fmt(snapshot.weightTotal)}%. '
            'Keep each weight from 0 to 100% and the total at most 100%.',
      );
    }
    if (!snapshot.weightsComplete) {
      return SubjectTargetResult(
        target: target,
        currentPercentage: snapshot.knownContribution,
        remainingWeight: snapshot.remainingWeight,
        maximumPercentage: snapshot.maximumPercentage,
        requiredAverage: null,
        feasibility: TargetFeasibility.incomplete,
        message:
            'Weights total ${_fmt(snapshot.weightTotal)}%. '
            'Make them total exactly 100% before planning a target.',
      );
    }

    final current = snapshot.knownContribution;
    final remaining = snapshot.remainingWeight;
    final maximum = snapshot.maximumPercentage;

    if (target <= current + 0.000001) {
      return SubjectTargetResult(
        target: target,
        currentPercentage: current,
        remainingWeight: remaining,
        maximumPercentage: maximum,
        requiredAverage: 0,
        feasibility: TargetFeasibility.achieved,
        message:
            'Target already reached. Your recorded criteria contribute '
            '${_fmt(current)}%.',
      );
    }
    if (remaining <= 0.000001) {
      return SubjectTargetResult(
        target: target,
        currentPercentage: current,
        remainingWeight: 0,
        maximumPercentage: current,
        requiredAverage: null,
        feasibility: TargetFeasibility.impossible,
        message:
            'Every criterion already has a score. The current weighted result '
            'is ${_fmt(current)}%, below the ${_fmt(target)}% target.',
      );
    }

    final needed = ((target - current) / (remaining / 100));
    if (needed > 100 + 0.000001) {
      return SubjectTargetResult(
        target: target,
        currentPercentage: current,
        remainingWeight: remaining,
        maximumPercentage: maximum,
        requiredAverage: needed,
        feasibility: TargetFeasibility.impossible,
        message:
            'Impossible: even perfect scores on the remaining '
            '${_fmt(remaining)}% weight can reach only ${_fmt(maximum)}%.',
      );
    }
    if (needed >= 90) {
      return SubjectTargetResult(
        target: target,
        currentPercentage: current,
        remainingWeight: remaining,
        maximumPercentage: maximum,
        requiredAverage: needed,
        feasibility: TargetFeasibility.difficult,
        message:
            'Difficult but possible: you need an average of ${_fmt(needed)}% '
            'across the remaining ${_fmt(remaining)}% weight.',
      );
    }
    return SubjectTargetResult(
      target: target,
      currentPercentage: current,
      remainingWeight: remaining,
      maximumPercentage: maximum,
      requiredAverage: needed,
      feasibility: TargetFeasibility.achievable,
      message:
          'Achievable: you need an average of ${_fmt(needed)}% across the '
          'remaining ${_fmt(remaining)}% weight.',
    );
  }

  static String _fmt(double value) =>
      value.toStringAsFixed(value == value.roundToDouble() ? 0 : 2);
}
