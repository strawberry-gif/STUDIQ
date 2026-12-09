class Exam {
  const Exam({
    this.id,
    required this.subjectId,
    required this.title,
    required this.examAt,
    this.durationMinutes = 60,
    this.coverage = '',
    this.notes = '',
    this.prepStatus = 0,
    required this.createdAt,
  });

  final int? id;
  final int subjectId;
  final String title;
  final DateTime examAt;
  final int durationMinutes;
  final String coverage;
  final String notes;
  final int prepStatus;
  final DateTime createdAt;

  factory Exam.fromMap(Map<String, Object?> map) => Exam(
    id: map['id'] as int?,
    subjectId: (map['subject_id'] as int?) ?? 0,
    title: map['title'] as String? ?? '',
    examAt: DateTime.fromMillisecondsSinceEpoch((map['exam_at'] as int?) ?? 0),
    durationMinutes: (map['duration_minutes'] as int?) ?? 60,
    coverage: map['coverage'] as String? ?? '',
    notes: map['notes'] as String? ?? '',
    prepStatus: (map['prep_status'] as int?) ?? 0,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (map['created_at'] as int?) ?? 0,
    ),
  );

  Map<String, Object?> toMap({bool includeId = false}) => {
    if (includeId && id != null) 'id': id,
    'subject_id': subjectId,
    'title': title.trim(),
    'exam_at': examAt.millisecondsSinceEpoch,
    'duration_minutes': durationMinutes,
    'coverage': coverage.trim(),
    'notes': notes.trim(),
    'prep_status': prepStatus,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  Exam copyWith({
    int? id,
    int? subjectId,
    String? title,
    DateTime? examAt,
    int? durationMinutes,
    String? coverage,
    String? notes,
    int? prepStatus,
    DateTime? createdAt,
  }) => Exam(
    id: id ?? this.id,
    subjectId: subjectId ?? this.subjectId,
    title: title ?? this.title,
    examAt: examAt ?? this.examAt,
    durationMinutes: durationMinutes ?? this.durationMinutes,
    coverage: coverage ?? this.coverage,
    notes: notes ?? this.notes,
    prepStatus: prepStatus ?? this.prepStatus,
    createdAt: createdAt ?? this.createdAt,
  );

  DateTime get endsAt => examAt.add(Duration(minutes: durationMinutes));
}

const prepStatusLabels = ['Not started', 'Reviewing', 'Confident', 'Ready'];
