enum TaskState { upcoming, inProgress, completed, overdue }

class Assignment {
  const Assignment({
    this.id,
    required this.subjectId,
    required this.title,
    this.description = '',
    required this.dueAt,
    this.priority = 1,
    this.status = 'upcoming',
    this.completedAt,
    required this.createdAt,
  });

  final int? id;
  final int subjectId;
  final String title;
  final String description;
  final DateTime dueAt;
  final int priority;
  final String status;
  final DateTime? completedAt;
  final DateTime createdAt;

  bool get isCompleted => status == 'completed';

  TaskState stateAt(DateTime now) {
    if (isCompleted) return TaskState.completed;
    if (dueAt.isBefore(now)) return TaskState.overdue;
    if (status == 'in_progress') return TaskState.inProgress;
    return TaskState.upcoming;
  }

  factory Assignment.fromMap(Map<String, Object?> map) => Assignment(
    id: map['id'] as int?,
    subjectId: (map['subject_id'] as int?) ?? 0,
    title: map['title'] as String? ?? '',
    description: map['description'] as String? ?? '',
    dueAt: DateTime.fromMillisecondsSinceEpoch((map['due_at'] as int?) ?? 0),
    priority: (map['priority'] as int?) ?? 1,
    status: map['status'] as String? ?? 'upcoming',
    completedAt: map['completed_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(map['completed_at'] as int),
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (map['created_at'] as int?) ?? 0,
    ),
  );

  Map<String, Object?> toMap({bool includeId = false}) => {
    if (includeId && id != null) 'id': id,
    'subject_id': subjectId,
    'title': title.trim(),
    'description': description.trim(),
    'due_at': dueAt.millisecondsSinceEpoch,
    'priority': priority,
    'status': status,
    'completed_at': completedAt?.millisecondsSinceEpoch,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  Assignment copyWith({
    int? id,
    int? subjectId,
    String? title,
    String? description,
    DateTime? dueAt,
    int? priority,
    String? status,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    DateTime? createdAt,
  }) => Assignment(
    id: id ?? this.id,
    subjectId: subjectId ?? this.subjectId,
    title: title ?? this.title,
    description: description ?? this.description,
    dueAt: dueAt ?? this.dueAt,
    priority: priority ?? this.priority,
    status: status ?? this.status,
    completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
    createdAt: createdAt ?? this.createdAt,
  );

  static const statusUpcoming = 'upcoming';
  static const statusInProgress = 'in_progress';
  static const statusCompleted = 'completed';
}

String taskStateLabel(TaskState state) => switch (state) {
  TaskState.upcoming => 'Upcoming',
  TaskState.inProgress => 'In progress',
  TaskState.completed => 'Completed',
  TaskState.overdue => 'Overdue',
};
