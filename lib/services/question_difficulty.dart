import '../data/models.dart';

enum BloomLevel { remember, understand, apply, analyze, evaluate, create }

extension BloomLevelX on BloomLevel {
  String get label => switch (this) {
    BloomLevel.remember => 'Remember',
    BloomLevel.understand => 'Understand',
    BloomLevel.apply => 'Apply',
    BloomLevel.analyze => 'Analyze',
    BloomLevel.evaluate => 'Evaluate',
    BloomLevel.create => 'Create',
  };
}

enum QuestionDifficulty { easy, medium, hard, all }

extension QuestionDifficultyLabel on QuestionDifficulty {
  String get label => switch (this) {
    QuestionDifficulty.easy => 'Foundation',
    QuestionDifficulty.medium => 'Application',
    QuestionDifficulty.hard => 'Challenge',
    QuestionDifficulty.all => 'Adaptive',
  };

  String get shortLabel => switch (this) {
    QuestionDifficulty.easy => 'Easy',
    QuestionDifficulty.medium => 'Medium',
    QuestionDifficulty.hard => 'Hard',
    QuestionDifficulty.all => 'Mixed',
  };

  String get description => switch (this) {
    QuestionDifficulty.easy => 'Recall terms, definitions and facts',
    QuestionDifficulty.medium => 'Use relationships, examples and sequences',
    QuestionDifficulty.hard => 'Combine two or more ideas from the source',
    QuestionDifficulty.all => 'A mix of all three levels',
  };

  List<BloomLevel> get bloomLevels => switch (this) {
    QuestionDifficulty.easy => const [
      BloomLevel.remember,
      BloomLevel.understand,
    ],
    QuestionDifficulty.medium => const [
      BloomLevel.apply,
      BloomLevel.analyze,
      BloomLevel.understand,
    ],
    QuestionDifficulty.hard => const [
      BloomLevel.analyze,
      BloomLevel.evaluate,
      BloomLevel.create,
    ],
    QuestionDifficulty.all => BloomLevel.values,
  };
}

extension QuestionDifficultyParse on QuestionDifficulty {
  static QuestionDifficulty? parse(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final key = value.trim().toLowerCase();
    for (final value in QuestionDifficulty.values) {
      if (value.name == key) return value;
    }
    return null;
  }
}

class QuestionDifficultyService {
  const QuestionDifficultyService._();

  static QuestionDifficulty assess({
    required String objective,
    required int passages,
    required bool infers,
    bool sequenced = false,
  }) {
    if (infers && passages >= 2) return QuestionDifficulty.hard;
    const relational = {
      'contrast',
      'example',
      'cause',
      'seq',
      'compare',
      'chain',
    };
    return passages >= 2 || relational.contains(objective) || sequenced
        ? QuestionDifficulty.medium
        : QuestionDifficulty.easy;
  }

  static QuestionDifficulty classify(StudyItem item) {
    final stored = QuestionDifficultyParse.parse(item.difficulty);
    if (stored != null && stored != QuestionDifficulty.all) return stored;

    final bloom = item.bloom.trim().toLowerCase();
    if (bloom.isNotEmpty) {
      if (const {'analyze', 'evaluate', 'create'}.contains(bloom)) {
        return QuestionDifficulty.hard;
      }
      if (const {'apply', 'understand'}.contains(bloom)) {
        return QuestionDifficulty.medium;
      }
      if (bloom == 'remember') return QuestionDifficulty.easy;
    }

    return QuestionDifficulty.easy;
  }

  static List<StudyItem> select({
    required List<StudyItem> items,
    required QuestionDifficulty difficulty,
    required int limit,
    String? topic,
  }) {
    final cleanTopic = topic?.trim().toLowerCase() ?? '';
    final filtered = items.where((item) {
      if (cleanTopic.isNotEmpty &&
          item.topic.trim().toLowerCase() != cleanTopic) {
        return false;
      }
      return difficulty == QuestionDifficulty.all ||
          classify(item) == difficulty;
    }).toList();

    if (limit <= 0) return filtered;
    final target = limit.clamp(0, 500).toInt();
    if (target == 0) return const [];

    final groups = <String, List<StudyItem>>{};
    for (final item in filtered) {
      final topicKey = item.topic.trim().isEmpty
          ? '<general>'
          : item.topic.trim().toLowerCase();
      final sourceKey = item.source.trim().isEmpty
          ? '<no-source>'
          : item.source.trim().toLowerCase();
      groups.putIfAbsent('$topicKey\u0000$sourceKey', () => []).add(item);
    }

    final ordered = groups.entries.toList()
      ..sort((a, b) {
        final topicCompare = a.key
            .split('\u0000')
            .first
            .compareTo(b.key.split('\u0000').first);
        return topicCompare;
      });
    final selected = <StudyItem>[];
    var progressed = true;
    while (selected.length < target && progressed) {
      progressed = false;
      for (final entry in ordered) {
        if (selected.length >= target) break;
        final group = entry.value;
        if (group.isEmpty) continue;
        selected.add(group.removeAt(0));
        progressed = true;
      }
    }
    return selected;
  }
}
