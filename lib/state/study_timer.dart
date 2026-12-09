import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum StudyTimerMode { focus, shortBreak, longBreak, custom }

extension StudyTimerModeX on StudyTimerMode {
  String get label => switch (this) {
    StudyTimerMode.focus => 'Focus',
    StudyTimerMode.shortBreak => 'Short break',
    StudyTimerMode.longBreak => 'Long break',
    StudyTimerMode.custom => 'Custom',
  };

  String get shortLabel => switch (this) {
    StudyTimerMode.focus => 'Focus',
    StudyTimerMode.shortBreak => 'Short',
    StudyTimerMode.longBreak => 'Long',
    StudyTimerMode.custom => 'Custom',
  };

  String get dbKey => switch (this) {
    StudyTimerMode.focus => 'focus',
    StudyTimerMode.shortBreak => 'short_break',
    StudyTimerMode.longBreak => 'long_break',
    StudyTimerMode.custom => 'custom',
  };

  int get presetMinutes => switch (this) {
    StudyTimerMode.focus => 25,
    StudyTimerMode.shortBreak => 5,
    StudyTimerMode.longBreak => 15,
    StudyTimerMode.custom => 45,
  };
}

class TimerCompletion {
  const TimerCompletion({
    required this.mode,
    required this.minutes,
    required this.startedAt,
    required this.completedAt,
    this.subjectId,
  });

  final StudyTimerMode mode;
  final int minutes;
  final DateTime startedAt;
  final DateTime completedAt;
  final int? subjectId;
}

class StudyTimerController extends ChangeNotifier {
  StudyTimerController({
    required this.onComplete,
    this.onEndScheduled,
    this.onEndCancelled,
  }) {
    _configure(StudyTimerMode.focus, notify: false);
  }

  final void Function(TimerCompletion completion) onComplete;
  final void Function(DateTime end)? onEndScheduled;
  final VoidCallback? onEndCancelled;

  StudyTimerMode _mode = StudyTimerMode.focus;
  int _customMinutes = 45;
  int _totalSeconds = 25 * 60;
  int _remainingSeconds = 25 * 60;
  bool _running = false;
  DateTime? _startedAt;
  int? _subjectId;
  Timer? _ticker;
  bool _completing = false;

  StudyTimerMode get mode => _mode;
  int get customMinutes => _customMinutes;
  int get totalSeconds => _totalSeconds;
  int get remainingSeconds => _remainingSeconds;
  bool get running => _running;
  DateTime? get startedAt => _startedAt;
  int? get subjectId => _subjectId;
  bool get isBreak =>
      _mode == StudyTimerMode.shortBreak || _mode == StudyTimerMode.longBreak;
  double get progress =>
      _totalSeconds == 0 ? 0 : 1 - (_remainingSeconds / _totalSeconds);
  bool get hasStarted =>
      _running || _remainingSeconds < _totalSeconds || _startedAt != null;

  void setSubject(int? id) {
    _subjectId = id;
    notifyListeners();
  }

  void setMode(StudyTimerMode mode, {int? minutes}) {
    if (_running) return;
    if (minutes != null && mode == StudyTimerMode.custom) {
      _customMinutes = minutes.clamp(1, 180);
    }
    _configure(mode, notify: true);
  }

  void setCustomMinutes(int minutes) {
    if (_running) return;
    _customMinutes = minutes.clamp(1, 180);
    if (_mode == StudyTimerMode.custom) {
      _configure(StudyTimerMode.custom, notify: true);
    }
  }

  void _configure(StudyTimerMode mode, {required bool notify}) {
    _mode = mode;
    final minutes = mode == StudyTimerMode.custom
        ? _customMinutes
        : mode.presetMinutes;
    _totalSeconds = math.max(1, minutes) * 60;
    _remainingSeconds = _totalSeconds;
    _running = false;
    _startedAt = null;
    _ticker?.cancel();
    _ticker = null;
    _completing = false;
    if (notify) notifyListeners();
  }

  void start() {
    if (_running) return;
    if (_remainingSeconds <= 0) {
      _remainingSeconds = _totalSeconds;
    }
    _startedAt ??= DateTime.now();
    _running = true;
    _completing = false;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), _tick);
    if (!isBreak) {
      onEndScheduled?.call(
        DateTime.now().add(Duration(seconds: _remainingSeconds)),
      );
    }
    notifyListeners();
  }

  void pause() {
    if (!_running) return;
    _running = false;
    _ticker?.cancel();
    _ticker = null;
    onEndCancelled?.call();
    notifyListeners();
  }

  void toggle() => _running ? pause() : start();

  void reset() {
    _ticker?.cancel();
    _ticker = null;
    _running = false;
    _remainingSeconds = _totalSeconds;
    _startedAt = null;
    _completing = false;
    onEndCancelled?.call();
    notifyListeners();
  }

  void _tick(Timer timer) {
    if (!_running) return;
    if (_remainingSeconds > 0) {
      _remainingSeconds--;
      if (_remainingSeconds == 0) {
        _finish();
        return;
      }
      notifyListeners();
    }
  }

  void _finish() {
    if (_completing) return;
    _completing = true;
    _running = false;
    _ticker?.cancel();
    _ticker = null;
    final started = _startedAt ?? DateTime.now();
    final completedAt = DateTime.now();
    final completion = TimerCompletion(
      mode: _mode,
      minutes: math.max(1, (_totalSeconds / 60).round()),
      startedAt: started,
      completedAt: completedAt,
      subjectId: _subjectId,
    );
    _startedAt = null;
    notifyListeners();
    if (!isBreak) onComplete(completion);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
