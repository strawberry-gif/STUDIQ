import 'dart:convert';

enum ItemType {
  flashcard,
  multipleChoice,
  trueFalse,
  identification,
  enumeration,
}

extension ItemTypeX on ItemType {
  String get key => switch (this) {
    ItemType.flashcard => 'flashcard',
    ItemType.multipleChoice => 'mcq',
    ItemType.trueFalse => 'tf',
    ItemType.identification => 'ident',
    ItemType.enumeration => 'enum',
  };

  String get label => switch (this) {
    ItemType.flashcard => 'Flashcards',
    ItemType.multipleChoice => 'Multiple choice',
    ItemType.trueFalse => 'True or False',
    ItemType.identification => 'Identification',
    ItemType.enumeration => 'Enumeration',
  };

  static ItemType parse(String value) => ItemType.values.firstWhere(
    (t) => t.key == value,
    orElse: () => ItemType.flashcard,
  );
}

class Fact {
  const Fact({
    this.id,
    required this.kind,
    required this.term,
    required this.definition,
    required this.source,
    this.heading = '',
  });

  final int? id;
  final String kind;
  final String term;
  final String definition;
  final String source;
  final String heading;

  factory Fact.fromMap(Map<String, Object?> m) => Fact(
    id: m['id'] as int?,
    kind: m['kind'] as String,
    term: m['term'] as String,
    definition: m['definition'] as String,
    source: m['source'] as String,
    heading: (m['heading'] as String?) ?? '',
  );

  Map<String, Object?> toMap(int materialId) => {
    'material_id': materialId,
    'kind': kind,
    'term': term,
    'definition': definition,
    'source': source,
    'heading': heading,
  };
}

class StudyItem {
  const StudyItem({
    this.id,
    this.materialId,
    this.factId,
    this.factIndex,
    required this.type,
    required this.prompt,
    required this.answer,
    this.options = const [],
    this.explanation = '',
    this.source = '',
    this.flashStatus = 0,
    this.correctCount = 0,
    this.wrongCount = 0,
    this.mistake = false,
    this.difficulty = '',
    this.topic = '',
    this.bloom = '',
    this.bookmarked = false,
    this.focus = '',
    this.weight = 0,
  });

  final int? id;
  final int? materialId;
  final int? factId;
  final int? factIndex;
  final ItemType type;
  final String prompt;
  final String answer;
  final List<String> options;
  final String explanation;
  final String source;
  final int flashStatus;
  final int correctCount;
  final int wrongCount;
  final bool mistake;

  final String difficulty;

  final String topic;

  final String bloom;

  final bool bookmarked;

  final String focus;

  final int weight;

  String get signature =>
      '${type.key}|${_normalizedSignature(prompt)}|${_normalizedSignature(answer)}';

  static String _normalizedSignature(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');

  factory StudyItem.fromMap(Map<String, Object?> m) => StudyItem(
    id: m['id'] as int?,
    materialId: m['material_id'] as int?,
    factId: m['fact_id'] as int?,
    type: ItemTypeX.parse(m['type'] as String),
    prompt: m['prompt'] as String,
    answer: m['answer'] as String,
    options: _decodeOptions(m['options'] as String?),
    explanation: (m['explanation'] as String?) ?? '',
    source: (m['source'] as String?) ?? '',
    flashStatus: (m['flash_status'] as int?) ?? 0,
    correctCount: (m['correct_count'] as int?) ?? 0,
    wrongCount: (m['wrong_count'] as int?) ?? 0,
    mistake: ((m['mistake'] as int?) ?? 0) == 1,
    difficulty: (m['difficulty'] as String?) ?? '',
    topic: (m['topic'] as String?) ?? '',
    bloom: (m['bloom'] as String?) ?? '',
    bookmarked: ((m['bookmarked'] as int?) ?? 0) == 1,
    focus: (m['focus'] as String?) ?? '',
    weight: (m['weight'] as int?) ?? 0,
  );

  StudyItem copyWith({
    String? prompt,
    String? answer,
    String? explanation,
    String? source,
    int? flashStatus,
    bool? bookmarked,
    String? focus,
    int? weight,
  }) => StudyItem(
    id: id,
    materialId: materialId,
    factId: factId,
    factIndex: factIndex,
    type: type,
    prompt: prompt ?? this.prompt,
    answer: answer ?? this.answer,
    options: options,
    explanation: explanation ?? this.explanation,
    source: source ?? this.source,
    flashStatus: flashStatus ?? this.flashStatus,
    correctCount: correctCount,
    wrongCount: wrongCount,
    mistake: mistake,
    difficulty: difficulty,
    topic: topic,
    bloom: bloom,
    bookmarked: bookmarked ?? this.bookmarked,
    focus: focus ?? this.focus,
    weight: weight ?? this.weight,
  );

  static List<String> _decodeOptions(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.map((e) => e.toString()).toList();
      }
    } catch (_) {}
    return const [];
  }

  Map<String, Object?> toMap(int materialId, int? factId) => {
    'material_id': materialId,
    'fact_id': factId,
    'type': type.key,
    'prompt': prompt,
    'answer': answer,
    'options': jsonEncode(options),
    'explanation': explanation,
    'source': source,
    'difficulty': difficulty,
    'topic': topic,
    'bloom': bloom,
    'bookmarked': bookmarked ? 1 : 0,
    'focus': focus,
    'weight': weight,
  };
}

class StudyMaterial {
  const StudyMaterial({
    this.id,
    required this.title,
    required this.fileName,
    required this.fileType,
    this.filePath = '',
    required this.text,
    this.pageCount = 0,
    required this.createdAt,
    this.lastStudiedAt,
  });

  final int? id;
  final String title;
  final String fileName;
  final String fileType;
  final String filePath;
  final String text;
  final int pageCount;
  final DateTime createdAt;
  final DateTime? lastStudiedAt;

  factory StudyMaterial.fromMap(Map<String, Object?> m) => StudyMaterial(
    id: m['id'] as int?,
    title: m['title'] as String,
    fileName: m['file_name'] as String,
    fileType: m['file_type'] as String,
    filePath: (m['file_path'] as String?) ?? '',
    text: (m['text'] as String?) ?? '',
    pageCount: (m['page_count'] as int?) ?? 0,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
    lastStudiedAt: m['last_studied_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(m['last_studied_at'] as int),
  );

  Map<String, Object?> toMap() => {
    'title': title,
    'file_name': fileName,
    'file_type': fileType,
    'file_path': filePath,
    'text': text,
    'char_count': text.length,
    'page_count': pageCount,
    'created_at': createdAt.millisecondsSinceEpoch,
    'last_studied_at': lastStudiedAt?.millisecondsSinceEpoch,
  };
}

class MaterialSummary {
  const MaterialSummary({
    required this.id,
    required this.title,
    required this.fileType,
    required this.createdAt,
    this.lastStudiedAt,
    required this.charCount,
    required this.factCount,
    required this.itemCount,
    required this.cardCount,
    required this.knownCount,
    required this.mistakeCount,
    required this.answered,
    required this.correct,
  });

  final int id;
  final String title;
  final String fileType;
  final DateTime createdAt;
  final DateTime? lastStudiedAt;
  final int charCount;
  final int factCount;
  final int itemCount;
  final int cardCount;
  final int knownCount;
  final int mistakeCount;
  final int answered;
  final int correct;

  double get mastery => cardCount == 0 ? 0 : knownCount / cardCount;
  double get accuracy => answered == 0 ? 0 : correct / answered;

  factory MaterialSummary.fromMap(Map<String, Object?> m) => MaterialSummary(
    id: m['id'] as int,
    title: m['title'] as String,
    fileType: m['file_type'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
    lastStudiedAt: m['last_studied_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(m['last_studied_at'] as int),
    charCount: (m['char_count'] as int?) ?? 0,
    factCount: (m['fact_count'] as int?) ?? 0,
    itemCount: (m['item_count'] as int?) ?? 0,
    cardCount: (m['card_count'] as int?) ?? 0,
    knownCount: (m['known_count'] as int?) ?? 0,
    mistakeCount: (m['mistake_count'] as int?) ?? 0,
    answered: (m['answered'] as int?) ?? 0,
    correct: (m['correct'] as int?) ?? 0,
  );
}

class Attempt {
  const Attempt({
    required this.mode,
    required this.total,
    required this.correct,
    required this.durationSec,
    required this.createdAt,
  });

  final String mode;
  final int total;
  final int correct;
  final int durationSec;
  final DateTime createdAt;

  double get accuracy => total == 0 ? 0 : correct / total;

  factory Attempt.fromMap(Map<String, Object?> m) => Attempt(
    mode: m['mode'] as String,
    total: m['total'] as int,
    correct: m['correct'] as int,
    durationSec: m['duration_sec'] as int,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
  );
}

class Semester {
  const Semester({this.id, required this.name, this.isCurrent = false});

  final int? id;
  final String name;
  final bool isCurrent;

  factory Semester.fromMap(Map<String, Object?> m) => Semester(
    id: m['id'] as int?,
    name: m['name'] as String,
    isCurrent: ((m['is_current'] as int?) ?? 0) == 1,
  );
}

class GradedSubject {
  const GradedSubject({
    this.id,
    required this.semesterId,
    required this.name,
    required this.units,
    this.grade,
    this.autoGrade = false,
    this.targetPercentage,
  });

  final int? id;
  final int semesterId;
  final String name;
  final double units;
  final double? grade;
  final bool autoGrade;

  final double? targetPercentage;

  factory GradedSubject.fromMap(Map<String, Object?> m) => GradedSubject(
    id: m['id'] as int?,
    semesterId: m['semester_id'] as int,
    name: m['name'] as String,
    units: (m['units'] as num).toDouble(),
    grade: m['has_grade'] == 0 ? null : (m['grade'] as num).toDouble(),
    autoGrade: m['auto_grade'] == 1,
    targetPercentage: (m['target_percentage'] as num?)?.toDouble(),
  );

  Map<String, Object?> toMap() => {
    'semester_id': semesterId,
    'name': name,
    'units': units,
    'grade': grade ?? 0,
    'has_grade': grade == null ? 0 : 1,
    'auto_grade': autoGrade ? 1 : 0,
    'target_percentage': targetPercentage,
  };

  GradedSubject copyWith({
    int? id,
    int? semesterId,
    String? name,
    double? units,
    double? grade,
    bool clearGrade = false,
    bool? autoGrade,
    double? targetPercentage,
    bool clearTarget = false,
  }) => GradedSubject(
    id: id ?? this.id,
    semesterId: semesterId ?? this.semesterId,
    name: name ?? this.name,
    units: units ?? this.units,
    grade: clearGrade ? null : (grade ?? this.grade),
    autoGrade: autoGrade ?? this.autoGrade,
    targetPercentage: clearTarget
        ? null
        : (targetPercentage ?? this.targetPercentage),
  );
}

class GradingPeriod {
  const GradingPeriod({
    this.id,
    required this.subjectId,
    required this.name,
    this.sortOrder = 0,
    this.isCurrent = false,
    required this.createdAt,
  });

  final int? id;
  final int subjectId;
  final String name;
  final int sortOrder;
  final bool isCurrent;
  final DateTime createdAt;

  factory GradingPeriod.fromMap(Map<String, Object?> m) => GradingPeriod(
    id: m['id'] as int?,
    subjectId: m['subject_id'] as int,
    name: m['name'] as String,
    sortOrder: (m['sort_order'] as int?) ?? 0,
    isCurrent: ((m['is_current'] as int?) ?? 0) == 1,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (m['created_at'] as int?) ?? 0,
    ),
  );

  Map<String, Object?> toMap() => {
    'subject_id': subjectId,
    'name': name,
    'sort_order': sortOrder,
    'is_current': isCurrent ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
  };
}

class GradeCategory {
  const GradeCategory({
    this.id,
    required this.subjectId,
    this.periodId,
    required this.name,
    required this.weight,
    this.sortOrder = 0,
  });
  final int? id;
  final int subjectId;
  final int? periodId;
  final String name;
  final double weight;
  final int sortOrder;
  factory GradeCategory.fromMap(Map<String, Object?> m) => GradeCategory(
    id: m['id'] as int?,
    subjectId: m['subject_id'] as int,
    periodId: m['period_id'] as int?,
    name: m['name'] as String,
    weight: (m['weight'] as num).toDouble(),
    sortOrder: (m['sort_order'] as int?) ?? 0,
  );
  Map<String, Object?> toMap() => {
    'subject_id': subjectId,
    'period_id': periodId,
    'name': name,
    'weight': weight,
    'sort_order': sortOrder,
  };
}

class GradeAssessment {
  const GradeAssessment({
    this.id,
    required this.categoryId,
    required this.title,
    required this.score,
    required this.total,
    this.notes = '',
    required this.recordedAt,
  });
  final int? id;
  final int categoryId;
  final String title;
  final double score;
  final double total;
  final String notes;
  final DateTime recordedAt;
  bool get hasValidScore =>
      score.isFinite &&
      total.isFinite &&
      total > 0 &&
      score >= 0 &&
      score <= total;
  double get percentage => hasValidScore ? score / total * 100 : 0;
  factory GradeAssessment.fromMap(Map<String, Object?> m) => GradeAssessment(
    id: m['id'] as int?,
    categoryId: m['category_id'] as int,
    title: m['title'] as String,
    score: (m['score'] as num).toDouble(),
    total: (m['total'] as num).toDouble(),
    notes: (m['notes'] as String?) ?? '',
    recordedAt: DateTime.fromMillisecondsSinceEpoch(m['recorded_at'] as int),
  );
  Map<String, Object?> toMap() => {
    'category_id': categoryId,
    'title': title,
    'score': score,
    'total': total,
    'notes': notes,
    'recorded_at': recordedAt.millisecondsSinceEpoch,
  };
}

class CategoryGrade {
  const CategoryGrade({required this.category, required this.assessments});
  final GradeCategory category;
  final List<GradeAssessment> assessments;
  double get earned => assessments.fold(0, (v, a) => v + a.score);
  double get possible => assessments.fold(0, (v, a) => v + a.total);
  double get percentage => hasValidScores ? earned / possible * 100 : 0;
  bool get isGraded => assessments.isNotEmpty;
  bool get hasValidScores =>
      assessments.every((a) => a.hasValidScore) &&
      earned.isFinite &&
      possible.isFinite &&
      possible > 0 &&
      earned >= 0 &&
      earned <= possible;
}

enum GradeState {
  empty,
  noScores,
  inProgress,
  complete,
  invalidWeights,
  invalidScores,
}

class GradeSnapshot {
  const GradeSnapshot({
    required this.categories,
    required this.weightTotal,
    required this.completedWeight,
    required this.remainingWeight,
    required this.scoredCount,
    required this.state,
    required this.knownContribution,
    required this.finalPercentage,
    this.projectedPercentage,
  });

  final List<CategoryGrade> categories;
  final double weightTotal;
  final double completedWeight;
  final double remainingWeight;
  final int scoredCount;
  final GradeState state;
  final double knownContribution;
  final double? finalPercentage;
  final double? projectedPercentage;

  static const double _epsilon = 0.000001;

  bool get weightsComplete => (weightTotal - 100).abs() <= _epsilon;
  bool get allCriteriaScored =>
      categories.isNotEmpty && scoredCount == categories.length;
  bool get isComplete => state == GradeState.complete;
  double get unallocatedWeight => 100 - weightTotal;
  double get knownPercentage => knownContribution;

  double get maximumPercentage =>
      (knownContribution + remainingWeight).clamp(0, 100).toDouble();

  List<CategoryGrade> get ungraded =>
      categories.where((c) => !c.isGraded).toList();

  static String _nameKey(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  bool get hasBlankCriterionNames =>
      categories.any((grade) => grade.category.name.trim().isEmpty);

  bool get hasDuplicateCriterionNames {
    final seen = <String>{};
    for (final grade in categories) {
      final key = _nameKey(grade.category.name);
      if (key.isEmpty) continue;
      if (!seen.add(key)) return true;
    }
    return false;
  }

  bool get hasInvalidWeights {
    if (!weightTotal.isFinite || weightTotal > 100 + _epsilon) return true;
    for (final grade in categories) {
      final weight = grade.category.weight;
      if (!weight.isFinite || weight < 0 || weight > 100) return true;
    }
    return false;
  }

  bool get hasInvalidConfiguration =>
      hasInvalidWeights ||
      hasBlankCriterionNames ||
      hasDuplicateCriterionNames;

  bool get hasInvalidScores =>
      categories.any((grade) => grade.isGraded && !grade.hasValidScores);

  factory GradeSnapshot.from(List<CategoryGrade> categories) {
    var weightTotal = 0.0;
    var completedWeight = 0.0;
    var remainingWeight = 0.0;
    var knownContribution = 0.0;
    var scoredCount = 0;
    var invalidWeights = false;
    var invalidScores = false;
    final names = <String>{};

    for (final grade in categories) {
      final rawWeight = grade.category.weight;
      final weight = rawWeight.isFinite
          ? rawWeight.clamp(0, 100).toDouble()
          : 0.0;
      if (!rawWeight.isFinite || rawWeight < 0 || rawWeight > 100) {
        invalidWeights = true;
      }
      final nameKey = _nameKey(grade.category.name);
      if (nameKey.isEmpty) {
        invalidWeights = true;
      } else if (!names.add(nameKey)) {
        invalidWeights = true;
      }
      weightTotal += weight;
      if (grade.isGraded) {
        scoredCount++;
        completedWeight += weight;
        if (!grade.hasValidScores) {
          invalidScores = true;
        } else {
          knownContribution += grade.percentage * weight / 100;
        }
      } else {
        remainingWeight += weight;
      }
    }

    if (weightTotal > 100 + _epsilon) invalidWeights = true;
    final weightsComplete = (weightTotal - 100).abs() <= _epsilon;
    final complete =
        weightsComplete &&
        categories.isNotEmpty &&
        scoredCount == categories.length &&
        !invalidWeights &&
        !invalidScores;
    final projected =
        !invalidWeights &&
            weightsComplete &&
            !invalidScores &&
            scoredCount > 0 &&
            completedWeight > _epsilon
        ? (knownContribution / completedWeight * 100).clamp(0, 100).toDouble()
        : null;

    final state = categories.isEmpty
        ? GradeState.empty
        : invalidScores
        ? GradeState.invalidScores
        : invalidWeights
        ? GradeState.invalidWeights
        : scoredCount == 0
        ? GradeState.noScores
        : complete
        ? GradeState.complete
        : GradeState.inProgress;

    return GradeSnapshot(
      categories: categories,
      weightTotal: weightTotal,
      completedWeight: completedWeight,
      remainingWeight: remainingWeight,
      scoredCount: scoredCount,
      state: state,
      knownContribution: knownContribution,
      finalPercentage: complete ? knownContribution : null,
      projectedPercentage: projected,
    );
  }
}

class GradeCalculator {
  const GradeCalculator._();

  static GradeSnapshot snapshot(List<CategoryGrade> categories) =>
      GradeSnapshot.from(categories);

  static double? weightedPercentage(List<CategoryGrade> categories) =>
      GradeSnapshot.from(categories).finalPercentage;

  static double? projectedPercentage(List<CategoryGrade> categories) =>
      GradeSnapshot.from(categories).projectedPercentage;

  static bool isValidConfiguration(List<CategoryGrade> categories) =>
      !GradeSnapshot.from(categories).hasInvalidConfiguration;
}

class GradeTransmutationRow {
  const GradeTransmutationRow({
    required this.minimumPercentage,
    required this.grade,
  });

  final double minimumPercentage;
  final double grade;

  Map<String, Object?> toMap() => {
    'minimumPercentage': minimumPercentage,
    'grade': grade,
  };

  factory GradeTransmutationRow.fromMap(Map<String, Object?> m) =>
      GradeTransmutationRow(
        minimumPercentage: (m['minimumPercentage'] as num).toDouble(),
        grade: (m['grade'] as num).toDouble(),
      );
}

class GradeScale {
  const GradeScale({
    required this.name,
    required this.best,
    required this.worst,
    required this.passing,
    this.decimals = 2,
  });

  final String name;
  final double best;
  final double worst;
  final double passing;
  final int decimals;

  static const philippine = GradeScale(
    name: 'Philippine 1.00 - 5.00',
    best: 1.0,
    worst: 5.0,
    passing: 3.0,
  );
  static const percentage = GradeScale(
    name: 'Percentage 0 - 100',
    best: 100,
    worst: 0,
    passing: 75,
  );
  static const gpa4 = GradeScale(
    name: 'GPA 0.00 - 4.00',
    best: 4.0,
    worst: 0.0,
    passing: 1.0,
  );
  static const presets = [philippine, percentage, gpa4];

  static const double _epsilon = 0.000000001;

  bool get higherIsBetter => best > worst;
  double get min => best < worst ? best : worst;
  double get max => best > worst ? best : worst;

  bool get isValidScale =>
      name.trim().isNotEmpty &&
      best.isFinite &&
      worst.isFinite &&
      passing.isFinite &&
      best != worst &&
      passing >= min - _epsilon &&
      passing <= max + _epsilon;

  double get defaultTarget {
    if (!isValidScale) return 1.5;
    final raw = higherIsBetter
        ? passing + (best - passing) * 0.5
        : best + (passing - best) * 0.25;
    final rounded =
        double.tryParse(raw.toStringAsFixed(decimals.clamp(0, 10))) ?? raw;
    return rounded.clamp(min, max).toDouble();
  }

  bool isValid(double grade) =>
      grade.isFinite && grade >= min && grade <= max;
  bool isPassing(double grade) =>
      isValid(grade) && (higherIsBetter ? grade >= passing : grade <= passing);
  bool isBetter(double a, double b) => higherIsBetter ? a > b : a < b;

  String format(double value) =>
      value.isFinite ? value.toStringAsFixed(decimals.clamp(0, 20)) : '--';

  String? transmutationProblem(List<GradeTransmutationRow> rows) {
    if (!isValidScale) {
      return 'Save a valid grading system before adding a transmutation table.';
    }
    if (rows.isEmpty) return 'Add at least one transmutation row.';
    for (final row in rows) {
      if (!row.minimumPercentage.isFinite ||
          !row.grade.isFinite ||
          row.minimumPercentage < 0 ||
          row.minimumPercentage > 100) {
        return 'Use valid percentage,grade lines between 0 and 100.';
      }
      if (!isValid(row.grade)) {
        return 'Grades must stay between ${format(min)} and ${format(max)}.';
      }
    }
    for (var i = 0; i < rows.length; i++) {
      for (var j = i + 1; j < rows.length; j++) {
        if ((rows[i].minimumPercentage - rows[j].minimumPercentage).abs() <=
            _epsilon) {
          return 'Each minimum percentage can appear only once.';
        }
      }
    }
    return null;
  }

  List<GradeTransmutationRow> sanitizeTransmutation(
    List<GradeTransmutationRow> rows,
  ) {
    final valid = <GradeTransmutationRow>[];
    for (final row in rows) {
      if (!row.minimumPercentage.isFinite ||
          !row.grade.isFinite ||
          row.minimumPercentage < 0 ||
          row.minimumPercentage > 100) {
        continue;
      }
      if (isValidScale && !isValid(row.grade)) continue;
      valid.add(row);
    }
    valid.sort(
      (a, b) => b.minimumPercentage.compareTo(a.minimumPercentage),
    );
    final result = <GradeTransmutationRow>[];
    var i = 0;
    while (i < valid.length) {
      final threshold = valid[i].minimumPercentage;
      var grade = valid[i].grade;
      var conflict = false;
      var j = i + 1;
      while (j < valid.length &&
          (valid[j].minimumPercentage - threshold).abs() <= _epsilon) {
        if ((valid[j].grade - grade).abs() > _epsilon) conflict = true;
        grade = valid[j].grade;
        j++;
      }
      if (!conflict) result.add(valid[i]);
      i = j;
    }
    return result;
  }

  static double? convertPercentage(
    double percentage,
    List<GradeTransmutationRow> rows,
  ) {
    if (!percentage.isFinite || percentage < 0 || percentage > 100) {
      return null;
    }
    final valid = <GradeTransmutationRow>[];
    for (final row in rows) {
      if (!row.minimumPercentage.isFinite ||
          !row.grade.isFinite ||
          row.minimumPercentage < 0 ||
          row.minimumPercentage > 100) {
        continue;
      }
      valid.add(row);
    }
    valid.sort(
      (a, b) => b.minimumPercentage.compareTo(a.minimumPercentage),
    );
    final unique = <GradeTransmutationRow>[];
    for (final row in valid) {
      if (unique.isNotEmpty &&
          (unique.last.minimumPercentage - row.minimumPercentage).abs() <=
              _epsilon) {
        if ((unique.last.grade - row.grade).abs() > _epsilon) return null;
        continue;
      }
      unique.add(row);
    }
    for (final row in unique) {
      if (percentage >= row.minimumPercentage - _epsilon) return row.grade;
    }
    return null;
  }

  GradeScale copyWith({
    String? name,
    double? best,
    double? worst,
    double? passing,
  }) => GradeScale(
    name: name ?? this.name,
    best: best ?? this.best,
    worst: worst ?? this.worst,
    passing: passing ?? this.passing,
    decimals: decimals,
  );
}

class GwaCalculator {
  const GwaCalculator._();

  static List<GradedSubject> eligible(Iterable<GradedSubject> subjects) {
    final seen = <int>{};
    final result = <GradedSubject>[];
    for (final subject in subjects) {
      final grade = subject.grade;
      if (grade == null || !grade.isFinite) continue;
      if (!subject.units.isFinite || subject.units <= 0) continue;
      final id = subject.id;
      if (id != null && !seen.add(id)) continue;
      result.add(subject);
    }
    return result;
  }

  static double totalUnits(Iterable<GradedSubject> subjects) =>
      eligible(subjects).fold(0.0, (sum, s) => sum + s.units);

  static double? gwa(Iterable<GradedSubject> subjects) {
    final rows = eligible(subjects);
    final units = rows.fold(0.0, (sum, s) => sum + s.units);
    if (!units.isFinite || units <= 0) return null;
    final weighted = rows.fold(
      0.0,
      (sum, s) => sum + s.grade! * s.units,
    );
    if (!weighted.isFinite) return null;
    return weighted / units;
  }
}

class PomodoroSession {
  const PomodoroSession({
    this.id,
    required this.kind,
    required this.minutes,
    required this.startedAt,
    required this.completedAt,
    this.subjectId,
    this.subjectName = '',
  });

  final int? id;
  final String kind;
  final int minutes;
  final DateTime startedAt;
  final DateTime completedAt;
  final int? subjectId;

  final String subjectName;

  factory PomodoroSession.fromMap(Map<String, Object?> m) => PomodoroSession(
    id: m['id'] as int?,
    kind: m['kind'] as String,
    minutes: m['minutes'] as int,
    startedAt: DateTime.fromMillisecondsSinceEpoch(m['started_at'] as int),
    completedAt: DateTime.fromMillisecondsSinceEpoch(m['completed_at'] as int),
    subjectId: m['subject_id'] as int?,
    subjectName: (m['subject_name'] as String?) ?? '',
  );
}

class StudyAttemptStats {
  const StudyAttemptStats({
    required this.attempts,
    required this.questions,
    required this.correct,
    this.lastAt,
  });

  final int attempts;
  final int questions;
  final int correct;
  final DateTime? lastAt;

  int get incorrect => questions - correct;
  double get accuracy => questions == 0 ? 0 : correct / questions;
}

class TopicPerformance {
  const TopicPerformance({
    required this.topic,
    required this.correct,
    required this.wrong,
  });

  final String topic;
  final int correct;
  final int wrong;

  int get attempts => correct + wrong;
  double get accuracy => attempts == 0 ? 0 : correct / attempts;
}
