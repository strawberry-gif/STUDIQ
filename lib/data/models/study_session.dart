class StudySession {
  const StudySession({
    this.id,
    this.subjectId,
    required this.label,
    required this.mode,
    required this.minutes,
    required this.startedAt,
    required this.completedAt,
  });

  final int? id;
  final int? subjectId;
  final String label;
  final String mode;
  final int minutes;
  final DateTime startedAt;
  final DateTime completedAt;

  factory StudySession.fromMap(Map<String, Object?> map) => StudySession(
    id: map['id'] as int?,
    subjectId: map['subject_id'] as int?,
    label: map['label'] as String? ?? 'Focus session',
    mode: map['mode'] as String? ?? 'focus',
    minutes: (map['minutes'] as int?) ?? 0,
    startedAt: DateTime.fromMillisecondsSinceEpoch(
      (map['started_at'] as int?) ?? 0,
    ),
    completedAt: DateTime.fromMillisecondsSinceEpoch(
      (map['completed_at'] as int?) ?? 0,
    ),
  );

  Map<String, Object?> toMap({bool includeId = false}) => {
    if (includeId && id != null) 'id': id,
    'subject_id': subjectId,
    'label': label.trim(),
    'mode': mode,
    'minutes': minutes,
    'started_at': startedAt.millisecondsSinceEpoch,
    'completed_at': completedAt.millisecondsSinceEpoch,
  };
}
