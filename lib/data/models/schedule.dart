class Schedule {
  const Schedule({
    this.id,
    required this.subjectId,
    required this.dayOfWeek,
    required this.startMinutes,
    required this.endMinutes,
    this.room = '',
    this.notes = '',
    this.reminderMinutes = 15,
    required this.createdAt,
  });

  final int? id;
  final int subjectId;
  final int dayOfWeek;
  final int startMinutes;
  final int endMinutes;
  final String room;
  final String notes;
  final int reminderMinutes;
  final DateTime createdAt;

  factory Schedule.fromMap(Map<String, Object?> map) => Schedule(
    id: map['id'] as int?,
    subjectId: (map['subject_id'] as int?) ?? 0,
    dayOfWeek: (map['day_of_week'] as int?) ?? 1,
    startMinutes: (map['start_minutes'] as int?) ?? 0,
    endMinutes: (map['end_minutes'] as int?) ?? 0,
    room: map['room'] as String? ?? '',
    notes: map['notes'] as String? ?? '',
    reminderMinutes: (map['reminder_minutes'] as int?) ?? 15,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (map['created_at'] as int?) ?? 0,
    ),
  );

  Map<String, Object?> toMap({bool includeId = false}) => {
    if (includeId && id != null) 'id': id,
    'subject_id': subjectId,
    'day_of_week': dayOfWeek,
    'start_minutes': startMinutes,
    'end_minutes': endMinutes,
    'room': room.trim(),
    'notes': notes.trim(),
    'reminder_minutes': reminderMinutes,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  Schedule copyWith({
    int? id,
    int? subjectId,
    int? dayOfWeek,
    int? startMinutes,
    int? endMinutes,
    String? room,
    String? notes,
    int? reminderMinutes,
    DateTime? createdAt,
  }) => Schedule(
    id: id ?? this.id,
    subjectId: subjectId ?? this.subjectId,
    dayOfWeek: dayOfWeek ?? this.dayOfWeek,
    startMinutes: startMinutes ?? this.startMinutes,
    endMinutes: endMinutes ?? this.endMinutes,
    room: room ?? this.room,
    notes: notes ?? this.notes,
    reminderMinutes: reminderMinutes ?? this.reminderMinutes,
    createdAt: createdAt ?? this.createdAt,
  );

  bool conflictsWith(Schedule other) =>
      dayOfWeek == other.dayOfWeek &&
      startMinutes < other.endMinutes &&
      endMinutes > other.startMinutes;

  Duration get duration => Duration(minutes: endMinutes - startMinutes);
}
