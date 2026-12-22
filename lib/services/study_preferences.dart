enum StudyMethod {
  flashcards('Flashcards'),
  multipleChoice('Multiple choice'),
  trueFalse('True or False'),
  identification('Identification'),
  enumeration('Enumeration'),
  matching('Matching'),
  mixed('Mixed questions'),
  review('Review mistakes');

  const StudyMethod(this.label);
  final String label;
}

class StudyPreferences {
  const StudyPreferences(this.enabled, {required this.chosen});

  factory StudyPreferences.parse(String? raw) {
    final names = (raw ?? '').split(',').toSet();
    final saved = StudyMethod.values.where((m) => names.contains(m.name));
    return saved.isEmpty
        ? StudyPreferences(StudyMethod.values.toSet(), chosen: false)
        : StudyPreferences(saved.toSet(), chosen: true);
  }

  static const key = 'study_modes';
  final Set<StudyMethod> enabled;
  final bool chosen;

  bool has(StudyMethod method) => enabled.contains(method);

  static String encode(Set<StudyMethod> methods) =>
      StudyMethod.values.where(methods.contains).map((m) => m.name).join(',');
}
