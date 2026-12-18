import 'study_preferences.dart';

class StudyAdvice {
  const StudyAdvice(this.message, [this.method]);
  final String message;
  final StudyMethod? method;

  static StudyAdvice from({
    required int answered,
    required double accuracy,
    required int mistakes,
    required StudyPreferences preferences,
  }) {
    if (mistakes > 0 && preferences.has(StudyMethod.review)) {
      return StudyAdvice(
        'You have $mistakes missed item(s). Review them first.',
        StudyMethod.review,
      );
    }
    if (answered < 10) {
      return const StudyAdvice(
        'Answer at least 10 questions to get a level suggestion.',
      );
    }
    final percent = (accuracy * 100).round();
    final next = accuracy >= 0.85
        ? 'Try a harder level.'
        : accuracy < 0.6
        ? 'Try an easier level.'
        : 'Stay at your current level.';
    return StudyAdvice('Your accuracy is $percent%. $next');
  }
}
