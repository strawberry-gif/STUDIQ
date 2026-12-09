import 'dart:convert';

enum QuestionType { multipleChoice, trueFalse, flashcard }

extension QuestionTypeX on QuestionType {
  String get key => switch (this) {
    QuestionType.multipleChoice => 'mcq',
    QuestionType.trueFalse => 'true_false',
    QuestionType.flashcard => 'flashcard',
  };

  String get label => switch (this) {
    QuestionType.multipleChoice => 'Multiple choice',
    QuestionType.trueFalse => 'True or false',
    QuestionType.flashcard => 'Flashcard',
  };

  String get shortLabel => switch (this) {
    QuestionType.multipleChoice => 'MCQ',
    QuestionType.trueFalse => 'T/F',
    QuestionType.flashcard => 'Card',
  };

  static QuestionType fromKey(String key) => switch (key) {
    'true_false' => QuestionType.trueFalse,
    'flashcard' => QuestionType.flashcard,
    _ => QuestionType.multipleChoice,
  };
}

class Reviewer {
  const Reviewer({
    this.id,
    this.subjectId,
    required this.title,
    this.description = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final int? subjectId;
  final String title;
  final String description;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Reviewer.fromMap(Map<String, Object?> map) => Reviewer(
    id: map['id'] as int?,
    subjectId: map['subject_id'] as int?,
    title: map['title'] as String? ?? '',
    description: map['description'] as String? ?? '',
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
    'description': description.trim(),
    'created_at': createdAt.millisecondsSinceEpoch,
    'updated_at': updatedAt.millisecondsSinceEpoch,
  };

  Reviewer copyWith({
    int? id,
    int? subjectId,
    bool clearSubject = false,
    String? title,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => Reviewer(
    id: id ?? this.id,
    subjectId: clearSubject ? null : (subjectId ?? this.subjectId),
    title: title ?? this.title,
    description: description ?? this.description,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

class QuizQuestion {
  const QuizQuestion({
    this.id,
    required this.reviewerId,
    required this.type,
    required this.prompt,
    this.options = const [],
    required this.answer,
    this.explanation = '',
    this.position = 0,
  });

  final int? id;
  final int reviewerId;
  final QuestionType type;
  final String prompt;
  final List<String> options;
  final String answer;
  final String explanation;
  final int position;

  factory QuizQuestion.fromMap(Map<String, Object?> map) {
    List<String> options = const [];
    final raw = map['options'] as String?;
    if (raw != null && raw.isNotEmpty) {
      try {
        options = (jsonDecode(raw) as List).map((e) => e.toString()).toList();
      } catch (_) {
        options = const [];
      }
    }
    return QuizQuestion(
      id: map['id'] as int?,
      reviewerId: (map['reviewer_id'] as int?) ?? 0,
      type: QuestionTypeX.fromKey(map['type'] as String? ?? 'mcq'),
      prompt: map['prompt'] as String? ?? '',
      options: options,
      answer: map['answer'] as String? ?? '',
      explanation: map['explanation'] as String? ?? '',
      position: (map['position'] as int?) ?? 0,
    );
  }

  Map<String, Object?> toMap({bool includeId = false}) => {
    if (includeId && id != null) 'id': id,
    'reviewer_id': reviewerId,
    'type': type.key,
    'prompt': prompt.trim(),
    'options': jsonEncode(options),
    'answer': answer,
    'explanation': explanation.trim(),
    'position': position,
  };

  QuizQuestion copyWith({
    int? id,
    int? reviewerId,
    QuestionType? type,
    String? prompt,
    List<String>? options,
    String? answer,
    String? explanation,
    int? position,
  }) => QuizQuestion(
    id: id ?? this.id,
    reviewerId: reviewerId ?? this.reviewerId,
    type: type ?? this.type,
    prompt: prompt ?? this.prompt,
    options: options ?? this.options,
    answer: answer ?? this.answer,
    explanation: explanation ?? this.explanation,
    position: position ?? this.position,
  );

  bool isCorrect(String response) {
    if (type == QuestionType.trueFalse) {
      return response.toLowerCase() == answer.toLowerCase();
    }
    if (type == QuestionType.multipleChoice) {
      final index = int.tryParse(answer);
      final responseIndex = int.tryParse(response);
      return index != null && index == responseIndex;
    }
    return response.trim().toLowerCase() == answer.trim().toLowerCase();
  }

  String get correctLabel {
    switch (type) {
      case QuestionType.multipleChoice:
        final index = int.tryParse(answer);
        if (index != null && index >= 0 && index < options.length) {
          return options[index];
        }
        return answer;
      case QuestionType.trueFalse:
        return answer.toLowerCase() == 'true' ? 'True' : 'False';
      case QuestionType.flashcard:
        return answer;
    }
  }
}

class QuizResult {
  const QuizResult({
    this.id,
    required this.reviewerId,
    required this.correct,
    required this.total,
    required this.takenAt,
    this.details = const [],
  });

  final int? id;
  final int reviewerId;
  final int correct;
  final int total;
  final DateTime takenAt;
  final List<QuizAnswer> details;

  double get percentage => total == 0 ? 0 : (correct / total) * 100;

  factory QuizResult.fromMap(Map<String, Object?> map) {
    List<QuizAnswer> details = const [];
    final raw = map['details'] as String?;
    if (raw != null && raw.isNotEmpty) {
      try {
        details = (jsonDecode(raw) as List)
            .map((e) => QuizAnswer.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        details = const [];
      }
    }
    return QuizResult(
      id: map['id'] as int?,
      reviewerId: (map['reviewer_id'] as int?) ?? 0,
      correct: (map['correct'] as int?) ?? 0,
      total: (map['total'] as int?) ?? 0,
      takenAt: DateTime.fromMillisecondsSinceEpoch(
        (map['taken_at'] as int?) ?? 0,
      ),
      details: details,
    );
  }

  Map<String, Object?> toMap({bool includeId = false}) => {
    if (includeId && id != null) 'id': id,
    'reviewer_id': reviewerId,
    'correct': correct,
    'total': total,
    'taken_at': takenAt.millisecondsSinceEpoch,
    'details': jsonEncode(details.map((e) => e.toJson()).toList()),
  };
}

class QuizAnswer {
  const QuizAnswer({
    required this.question,
    required this.response,
    required this.isCorrect,
  });

  final String question;
  final String response;
  final bool isCorrect;

  Map<String, dynamic> toJson() => {
    'question': question,
    'response': response,
    'correct': isCorrect,
  };

  factory QuizAnswer.fromJson(Map<String, dynamic> json) => QuizAnswer(
    question: json['question'] as String? ?? '',
    response: json['response'] as String? ?? '',
    isCorrect: json['correct'] as bool? ?? false,
  );
}
