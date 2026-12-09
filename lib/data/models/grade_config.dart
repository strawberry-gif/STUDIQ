import 'assessment.dart';

enum GradeMode { weighted, simple }

extension GradeModeX on GradeMode {
  String get key => this == GradeMode.weighted ? 'weighted' : 'simple';
  String get label =>
      this == GradeMode.weighted ? 'Category weighted' : 'Simple average';
}

class GradeConfig {
  const GradeConfig({
    this.mode = GradeMode.weighted,
    this.quizWeight = 20,
    this.assignmentWeight = 30,
    this.examWeight = 40,
    this.projectWeight = 10,
    this.otherWeight = 0,
    this.passingGrade = 75,
  });

  final GradeMode mode;
  final double quizWeight;
  final double assignmentWeight;
  final double examWeight;
  final double projectWeight;
  final double otherWeight;
  final double passingGrade;

  double weightFor(AssessmentCategory category) => switch (category) {
    AssessmentCategory.quiz => quizWeight,
    AssessmentCategory.assignment => assignmentWeight,
    AssessmentCategory.exam => examWeight,
    AssessmentCategory.project => projectWeight,
    AssessmentCategory.other => otherWeight,
  };

  double get totalWeight =>
      quizWeight + assignmentWeight + examWeight + projectWeight + otherWeight;

  GradeConfig copyWith({
    GradeMode? mode,
    double? quizWeight,
    double? assignmentWeight,
    double? examWeight,
    double? projectWeight,
    double? otherWeight,
    double? passingGrade,
  }) => GradeConfig(
    mode: mode ?? this.mode,
    quizWeight: quizWeight ?? this.quizWeight,
    assignmentWeight: assignmentWeight ?? this.assignmentWeight,
    examWeight: examWeight ?? this.examWeight,
    projectWeight: projectWeight ?? this.projectWeight,
    otherWeight: otherWeight ?? this.otherWeight,
    passingGrade: passingGrade ?? this.passingGrade,
  );

  Map<String, String> toSettings() => {
    'grade_mode': mode.key,
    'weight_quiz': quizWeight.toString(),
    'weight_assignment': assignmentWeight.toString(),
    'weight_exam': examWeight.toString(),
    'weight_project': projectWeight.toString(),
    'weight_other': otherWeight.toString(),
    'passing_grade': passingGrade.toString(),
  };

  factory GradeConfig.fromSettings(Map<String, String> settings) {
    double read(String key, double fallback) =>
        double.tryParse(settings[key] ?? '') ?? fallback;
    return GradeConfig(
      mode: settings['grade_mode'] == 'simple'
          ? GradeMode.simple
          : GradeMode.weighted,
      quizWeight: read('weight_quiz', 20),
      assignmentWeight: read('weight_assignment', 30),
      examWeight: read('weight_exam', 40),
      projectWeight: read('weight_project', 10),
      otherWeight: read('weight_other', 0),
      passingGrade: read('passing_grade', 75),
    );
  }
}

class GradeCalculator {
  const GradeCalculator(this.config);

  final GradeConfig config;

  double? subjectAverage(List<Assessment> assessments) {
    if (assessments.isEmpty) return null;
    if (config.mode == GradeMode.simple) {
      final totalScore = assessments.fold<double>(0, (s, a) => s + a.score);
      final totalMax = assessments.fold<double>(0, (s, a) => s + a.maxScore);
      if (totalMax <= 0) return null;
      return (totalScore / totalMax) * 100;
    }

    final byCategory = <AssessmentCategory, List<Assessment>>{};
    for (final assessment in assessments) {
      byCategory.putIfAbsent(assessment.category, () => []).add(assessment);
    }

    var weighted = 0.0;
    var usedWeights = 0.0;
    for (final entry in byCategory.entries) {
      final weight = config.weightFor(entry.key);
      if (weight <= 0) continue;
      final totalScore = entry.value.fold<double>(0, (s, a) => s + a.score);
      final totalMax = entry.value.fold<double>(0, (s, a) => s + a.maxScore);
      if (totalMax <= 0) continue;
      final average = (totalScore / totalMax) * 100;
      weighted += average * weight;
      usedWeights += weight;
    }
    if (usedWeights <= 0) return null;
    return weighted / usedWeights;
  }

  Map<AssessmentCategory, double?> categoryAverages(
    List<Assessment> assessments,
  ) {
    final result = <AssessmentCategory, double?>{};
    for (final category in AssessmentCategory.values) {
      final items = assessments.where((a) => a.category == category).toList();
      if (items.isEmpty) {
        result[category] = null;
        continue;
      }
      final totalScore = items.fold<double>(0, (s, a) => s + a.score);
      final totalMax = items.fold<double>(0, (s, a) => s + a.maxScore);
      result[category] = totalMax <= 0 ? null : (totalScore / totalMax) * 100;
    }
    return result;
  }

  double? overallAverage(Map<int, List<Assessment>> bySubject) {
    final averages = bySubject.values
        .map(subjectAverage)
        .whereType<double>()
        .toList();
    if (averages.isEmpty) return null;
    return averages.reduce((a, b) => a + b) / averages.length;
  }

  String remark(double? average) {
    if (average == null) return 'No grades yet';
    if (average >= 90) return 'Excellent';
    if (average >= 80) return 'Very good';
    if (average >= config.passingGrade) return 'On track';
    if (average >= config.passingGrade - 10) return 'Needs focus';
    return 'At risk';
  }
}
