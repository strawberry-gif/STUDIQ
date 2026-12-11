import 'dart:convert';

enum ItemType { flashcard, multipleChoice, trueFalse, identification }

extension ItemTypeX on ItemType {
  String get key => switch (this) {
    ItemType.flashcard => 'flashcard',
    ItemType.multipleChoice => 'mcq',
    ItemType.trueFalse => 'tf',
    ItemType.identification => 'ident',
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
  );

  static List<String> _decodeOptions(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.map((e) => e.toString()).toList();
      }
    } catch (_) {
      // Corrupt or legacy value: fall back to an empty option list.
    }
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
  });

  final int? id;
  final int semesterId;
  final String name;
  final double units;
  final double? grade;
  final bool autoGrade;

  factory GradedSubject.fromMap(Map<String, Object?> m) => GradedSubject(
    id: m['id'] as int?,
    semesterId: m['semester_id'] as int,
    name: m['name'] as String,
    units: (m['units'] as num).toDouble(),
    grade: m['has_grade'] == 0 ? null : (m['grade'] as num).toDouble(),
    autoGrade: m['auto_grade'] == 1,
  );

  Map<String, Object?> toMap() => {
    'semester_id': semesterId,
    'name': name,
    'units': units,
    'grade': grade ?? 0,
    'has_grade': grade == null ? 0 : 1,
    'auto_grade': autoGrade ? 1 : 0,
  };
}

class GradeCategory {
  const GradeCategory({
    this.id,
    required this.subjectId,
    required this.name,
    required this.weight,
    this.sortOrder = 0,
  });
  final int? id;
  final int subjectId;
  final String name;
  final double weight;
  final int sortOrder;
  factory GradeCategory.fromMap(Map<String, Object?> m) => GradeCategory(
    id: m['id'] as int?,
    subjectId: m['subject_id'] as int,
    name: m['name'] as String,
    weight: (m['weight'] as num).toDouble(),
    sortOrder: (m['sort_order'] as int?) ?? 0,
  );
  Map<String, Object?> toMap() => {
    'subject_id': subjectId,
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
  double get percentage => total <= 0 ? 0 : score / total * 100;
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
  double get percentage => possible <= 0 ? 0 : earned / possible * 100;
}

class GradeCalculator {
  const GradeCalculator._();
  static double? weightedPercentage(List<CategoryGrade> categories) {
    if (categories.isEmpty ||
        categories.any(
          (c) =>
              !c.category.weight.isFinite ||
              c.category.weight < 0 ||
              c.assessments.isEmpty ||
              c.assessments.any(
                (a) =>
                    !a.score.isFinite ||
                    !a.total.isFinite ||
                    a.score < 0 ||
                    a.total <= 0 ||
                    a.score > a.total,
              ) ||
              !c.earned.isFinite ||
              !c.possible.isFinite ||
              c.possible <= 0 ||
              c.earned < 0 ||
              c.earned > c.possible,
        )) {
      return null;
    }
    final weight = categories.fold<double>(
      0,
      (sum, c) => sum + c.category.weight,
    );
    if ((weight - 100).abs() > 0.000001) return null;
    return categories.fold<double>(
      0,
      (sum, c) => sum + c.percentage * c.category.weight / 100,
    );
  }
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

  bool get higherIsBetter => best > worst;
  double get min => best < worst ? best : worst;
  double get max => best > worst ? best : worst;

  bool isValid(double grade) => grade >= min && grade <= max;
  bool isPassing(double grade) =>
      higherIsBetter ? grade >= passing : grade <= passing;
  bool isBetter(double a, double b) => higherIsBetter ? a > b : a < b;

  String format(double value) => value.toStringAsFixed(decimals);

  /// Converts a percentage using descending threshold rows.
  /// Rows must be valid, sorted, and cover the percentage range by caller
  /// configuration. Returns null when no row matches.
  static double? convertPercentage(
    double percentage,
    List<GradeTransmutationRow> rows,
  ) {
    if (!percentage.isFinite) return null;
    final valid =
        rows
            .where((r) => r.minimumPercentage.isFinite && r.grade.isFinite)
            .toList()
          ..sort((a, b) => b.minimumPercentage.compareTo(a.minimumPercentage));
    for (final row in valid) {
      if (percentage >= row.minimumPercentage) return row.grade;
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

  static double totalUnits(Iterable<GradedSubject> subjects) => subjects
      .where((s) => s.grade != null)
      .fold(0.0, (sum, s) => sum + s.units);

  static double? gwa(Iterable<GradedSubject> subjects) {
    final units = totalUnits(subjects);
    if (units <= 0) return null;
    final weighted = subjects.fold(
      0.0,
      (sum, s) => sum + (s.grade ?? 0) * s.units,
    );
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
  });

  final int? id;
  final String kind;
  final int minutes;
  final DateTime startedAt;
  final DateTime completedAt;

  factory PomodoroSession.fromMap(Map<String, Object?> m) => PomodoroSession(
    id: m['id'] as int?,
    kind: m['kind'] as String,
    minutes: m['minutes'] as int,
    startedAt: DateTime.fromMillisecondsSinceEpoch(m['started_at'] as int),
    completedAt: DateTime.fromMillisecondsSinceEpoch(m['completed_at'] as int),
  );
}
