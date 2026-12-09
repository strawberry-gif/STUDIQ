enum AssessmentCategory { quiz, assignment, exam, project, other }

extension AssessmentCategoryX on AssessmentCategory {
  String get key => switch (this) {
    AssessmentCategory.quiz => 'quiz',
    AssessmentCategory.assignment => 'assignment',
    AssessmentCategory.exam => 'exam',
    AssessmentCategory.project => 'project',
    AssessmentCategory.other => 'other',
  };

  String get label => switch (this) {
    AssessmentCategory.quiz => 'Quiz',
    AssessmentCategory.assignment => 'Assignment',
    AssessmentCategory.exam => 'Exam',
    AssessmentCategory.project => 'Project',
    AssessmentCategory.other => 'Other',
  };

  static AssessmentCategory fromKey(String key) => switch (key) {
    'quiz' => AssessmentCategory.quiz,
    'assignment' => AssessmentCategory.assignment,
    'exam' => AssessmentCategory.exam,
    'project' => AssessmentCategory.project,
    _ => AssessmentCategory.other,
  };
}

class Assessment {
  const Assessment({
    this.id,
    required this.subjectId,
    required this.title,
    required this.category,
    required this.score,
    required this.maxScore,
    required this.date,
    required this.createdAt,
  });

  final int? id;
  final int subjectId;
  final String title;
  final AssessmentCategory category;
  final double score;
  final double maxScore;
  final DateTime date;
  final DateTime createdAt;

  double get percentage => maxScore <= 0 ? 0 : (score / maxScore) * 100;

  factory Assessment.fromMap(Map<String, Object?> map) => Assessment(
    id: map['id'] as int?,
    subjectId: (map['subject_id'] as int?) ?? 0,
    title: map['title'] as String? ?? '',
    category: AssessmentCategoryX.fromKey(
      map['category'] as String? ?? 'other',
    ),
    score: (map['score'] as num?)?.toDouble() ?? 0,
    maxScore: (map['max_score'] as num?)?.toDouble() ?? 100,
    date: DateTime.fromMillisecondsSinceEpoch((map['date'] as int?) ?? 0),
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (map['created_at'] as int?) ?? 0,
    ),
  );

  Map<String, Object?> toMap({bool includeId = false}) => {
    if (includeId && id != null) 'id': id,
    'subject_id': subjectId,
    'title': title.trim(),
    'category': category.key,
    'score': score,
    'max_score': maxScore,
    'date': date.millisecondsSinceEpoch,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  Assessment copyWith({
    int? id,
    int? subjectId,
    String? title,
    AssessmentCategory? category,
    double? score,
    double? maxScore,
    DateTime? date,
    DateTime? createdAt,
  }) => Assessment(
    id: id ?? this.id,
    subjectId: subjectId ?? this.subjectId,
    title: title ?? this.title,
    category: category ?? this.category,
    score: score ?? this.score,
    maxScore: maxScore ?? this.maxScore,
    date: date ?? this.date,
    createdAt: createdAt ?? this.createdAt,
  );
}
