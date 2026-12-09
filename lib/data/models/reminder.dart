class Reminder {
  const Reminder({
    this.id,
    required this.title,
    this.body = '',
    required this.scheduledAt,
    this.repeat = 'none',
    this.enabled = true,
    required this.createdAt,
  });

  final int? id;
  final String title;
  final String body;
  final DateTime scheduledAt;
  final String repeat;
  final bool enabled;
  final DateTime createdAt;

  factory Reminder.fromMap(Map<String, Object?> map) => Reminder(
    id: map['id'] as int?,
    title: map['title'] as String? ?? '',
    body: map['body'] as String? ?? '',
    scheduledAt: DateTime.fromMillisecondsSinceEpoch(
      (map['scheduled_at'] as int?) ?? 0,
    ),
    repeat: map['repeat_rule'] as String? ?? 'none',
    enabled: ((map['enabled'] as int?) ?? 1) == 1,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (map['created_at'] as int?) ?? 0,
    ),
  );

  Map<String, Object?> toMap({bool includeId = false}) => {
    if (includeId && id != null) 'id': id,
    'title': title.trim(),
    'body': body.trim(),
    'scheduled_at': scheduledAt.millisecondsSinceEpoch,
    'repeat_rule': repeat,
    'enabled': enabled ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  Reminder copyWith({
    int? id,
    String? title,
    String? body,
    DateTime? scheduledAt,
    String? repeat,
    bool? enabled,
    DateTime? createdAt,
  }) => Reminder(
    id: id ?? this.id,
    title: title ?? this.title,
    body: body ?? this.body,
    scheduledAt: scheduledAt ?? this.scheduledAt,
    repeat: repeat ?? this.repeat,
    enabled: enabled ?? this.enabled,
    createdAt: createdAt ?? this.createdAt,
  );
}

String repeatLabel(String repeat) => switch (repeat) {
  'daily' => 'Every day',
  'weekly' => 'Every week',
  _ => 'Once',
};
