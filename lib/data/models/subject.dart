class Subject {
  const Subject({
    this.id,
    required this.name,
    this.code = '',
    this.description = '',
    this.instructor = '',
    this.room = '',
    this.color = 0,
    required this.createdAt,
  });

  final int? id;
  final String name;
  final String code;
  final String description;
  final String instructor;
  final String room;
  final int color;
  final DateTime createdAt;

  factory Subject.fromMap(Map<String, Object?> map) => Subject(
    id: map['id'] as int?,
    name: map['name'] as String? ?? '',
    code: map['code'] as String? ?? '',
    description: map['description'] as String? ?? '',
    instructor: map['instructor'] as String? ?? '',
    room: map['room'] as String? ?? '',
    color: (map['color'] as int?) ?? 0,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (map['created_at'] as int?) ?? 0,
    ),
  );

  Map<String, Object?> toMap({bool includeId = false}) => {
    if (includeId && id != null) 'id': id,
    'name': name.trim(),
    'code': code.trim(),
    'description': description.trim(),
    'instructor': instructor.trim(),
    'room': room.trim(),
    'color': color,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  Subject copyWith({
    int? id,
    String? name,
    String? code,
    String? description,
    String? instructor,
    String? room,
    int? color,
    DateTime? createdAt,
  }) => Subject(
    id: id ?? this.id,
    name: name ?? this.name,
    code: code ?? this.code,
    description: description ?? this.description,
    instructor: instructor ?? this.instructor,
    room: room ?? this.room,
    color: color ?? this.color,
    createdAt: createdAt ?? this.createdAt,
  );

  String get subtitle {
    final parts = [code, instructor].where((e) => e.trim().isNotEmpty);
    return parts.join(' · ');
  }
}
