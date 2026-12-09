class Note {
  const Note({
    this.id,
    this.subjectId,
    required this.title,
    required this.content,
    this.pinned = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final int? subjectId;
  final String title;
  final String content;
  final bool pinned;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Note.fromMap(Map<String, Object?> map) => Note(
    id: map['id'] as int?,
    subjectId: map['subject_id'] as int?,
    title: map['title'] as String? ?? '',
    content: map['content'] as String? ?? '',
    pinned: ((map['pinned'] as int?) ?? 0) == 1,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (map['created_at'] as int?) ?? 0,
    ),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(
      (map['updated_at'] as int?) ?? 0,
    ),
  );

  Map<String, Object?> toMap({bool includeId = false}) => {
    if (includeId && id != null) 'id': id,
    'subject_id': subjectId,
    'title': title.trim(),
    'content': content,
    'pinned': pinned ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
    'updated_at': updatedAt.millisecondsSinceEpoch,
  };

  Note copyWith({
    int? id,
    int? subjectId,
    bool clearSubject = false,
    String? title,
    String? content,
    bool? pinned,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => Note(
    id: id ?? this.id,
    subjectId: clearSubject ? null : (subjectId ?? this.subjectId),
    title: title ?? this.title,
    content: content ?? this.content,
    pinned: pinned ?? this.pinned,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  String get preview {
    final clean = content
        .replaceAll(RegExp(r'[#*_>`-]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (clean.isEmpty) return 'Empty note';
    return clean.length > 120 ? '${clean.substring(0, 120)}…' : clean;
  }
}
