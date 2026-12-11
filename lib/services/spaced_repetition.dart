enum ReviewRating { again, hard, good, easy }

class ReviewSchedule {
  const ReviewSchedule({
    required this.intervalDays,
    required this.repetitions,
    required this.ease,
    required this.dueAt,
  });

  final int intervalDays;
  final int repetitions;
  final double ease;
  final DateTime dueAt;

  factory ReviewSchedule.first({DateTime? from}) {
    final now = from ?? DateTime.now();
    return ReviewSchedule(
      intervalDays: 0,
      repetitions: 0,
      ease: 2.5,
      dueAt: now,
    );
  }

  ReviewSchedule rate(ReviewRating rating, {DateTime? from}) {
    final now = from ?? DateTime.now();
    var nextEase = ease;
    var nextReps = repetitions;
    int days;
    switch (rating) {
      case ReviewRating.again:
        nextReps = 0;
        days = 1;
        nextEase = (ease - 0.2).clamp(1.3, 3.0).toDouble();
        break;
      case ReviewRating.hard:
        nextReps++;
        days = intervalDays <= 1
            ? 2
            : (intervalDays * 1.2).round().clamp(2, 365).toInt();
        nextEase = (ease - 0.15).clamp(1.3, 3.0).toDouble();
        break;
      case ReviewRating.good:
        nextReps++;
        days = switch (repetitions) {
          0 => 1,
          1 => 3,
          _ => (intervalDays * ease).round().clamp(1, 365).toInt(),
        };
        break;
      case ReviewRating.easy:
        nextReps++;
        days = switch (repetitions) {
          0 => 3,
          1 => 7,
          _ => (intervalDays * (ease + 0.3)).round().clamp(1, 365).toInt(),
        };
        nextEase = (ease + 0.15).clamp(1.3, 3.0).toDouble();
        break;
    }
    final dueAt = rating == ReviewRating.again
        ? now.add(const Duration(minutes: 10))
        : DateTime(now.year, now.month, now.day).add(Duration(days: days));
    return ReviewSchedule(
      intervalDays: days,
      repetitions: nextReps,
      ease: nextEase,
      dueAt: dueAt,
    );
  }
}
