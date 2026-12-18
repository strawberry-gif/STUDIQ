import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../services/notification_service.dart';

enum PomodoroPhase { focus, shortBreak, longBreak }

extension PomodoroPhaseX on PomodoroPhase {
  String get label => switch (this) {
    PomodoroPhase.focus => 'Focus',
    PomodoroPhase.shortBreak => 'Short break',
    PomodoroPhase.longBreak => 'Long break',
  };
}

class PomodoroConfig {
  const PomodoroConfig({
    this.focus = 25,
    this.shortBreak = 5,
    this.longBreak = 15,
    this.cycle = 4,
    this.dailyGoal = 4,
    this.sound = true,
    this.notificationsEnabled = true,
    this.vibration = true,
    this.autoStart = false,
  });

  final int focus;
  final int shortBreak;
  final int longBreak;
  final int cycle;
  final int dailyGoal;
  final bool sound;
  final bool notificationsEnabled;
  final bool vibration;
  final bool autoStart;

  int minutesFor(PomodoroPhase phase) => switch (phase) {
    PomodoroPhase.focus => focus,
    PomodoroPhase.shortBreak => shortBreak,
    PomodoroPhase.longBreak => longBreak,
  };

  PomodoroConfig copyWith({
    int? focus,
    int? shortBreak,
    int? longBreak,
    int? cycle,
    int? dailyGoal,
    bool? sound,
    bool? notificationsEnabled,
    bool? vibration,
    bool? autoStart,
  }) => PomodoroConfig(
    focus: focus ?? this.focus,
    shortBreak: shortBreak ?? this.shortBreak,
    longBreak: longBreak ?? this.longBreak,
    cycle: cycle ?? this.cycle,
    dailyGoal: dailyGoal ?? this.dailyGoal,
    sound: sound ?? this.sound,
    notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    vibration: vibration ?? this.vibration,
    autoStart: autoStart ?? this.autoStart,
  );

  factory PomodoroConfig.fromSettings(Map<String, String> s) {
    int read(String key, int fallback, int min, int max) {
      final v = int.tryParse(s[key] ?? '');
      if (v == null) return fallback;
      return v.clamp(min, max);
    }

    return PomodoroConfig(
      focus: read('pomo_focus', 25, 1, 180),
      shortBreak: read('pomo_short', 5, 1, 60),
      longBreak: read('pomo_long', 15, 1, 120),
      cycle: read('pomo_cycle', 4, 2, 10),
      dailyGoal: read('pomo_goal', 4, 1, 20),
      sound: s['pomo_sound'] != '0',
      notificationsEnabled: s['pomo_notifications'] != '0',
      vibration: s['pomo_vibration'] != '0',
      autoStart: s['pomo_auto_start'] == '1',
    );
  }
}

class PomodoroController extends ChangeNotifier with WidgetsBindingObserver {
  PomodoroController({
    required this.repository,
    required this.notifications,
    required this.onSessionSaved,
    required PomodoroConfig config,
  }) : _config = config {
    _remaining = config.focus * 60;
    WidgetsBinding.instance.addObserver(this);
  }

  final Repository repository;
  final NotificationService notifications;
  final VoidCallback onSessionSaved;

  PomodoroConfig _config;
  PomodoroPhase _phase = PomodoroPhase.focus;
  bool _running = false;
  DateTime? _endAt;
  DateTime? _startedAt;
  int _remaining = 25 * 60;
  int? _subjectId;
  String _subjectName = '';
  int _cycleCount = 0;
  Timer? _ticker;
  bool _completing = false;
  int completionSignal = 0;
  PomodoroPhase? lastCompleted;

  PomodoroConfig get config => _config;
  PomodoroPhase get phase => _phase;
  bool get running => _running;
  bool get isBreak => _phase != PomodoroPhase.focus;
  int get totalSeconds => _config.minutesFor(_phase) * 60;
  int get cycleCount => _cycleCount;
  int? get subjectId => _subjectId;
  String get subjectName => _subjectName;
  bool get hasStarted => _running || _remaining < totalSeconds;

  void setSubject(int? id, String name) {
    if (_subjectId == id && _subjectName == name) return;
    _subjectId = id;
    _subjectName = id == null ? '' : name;
    _persist();
    notifyListeners();
  }

  int get remainingSeconds {
    final end = _endAt;
    if (_running && end != null) {
      final ms = end.difference(DateTime.now()).inMilliseconds;
      return math.max(0, (ms / 1000).ceil());
    }
    return _remaining;
  }

  double get progress =>
      totalSeconds == 0 ? 0 : 1 - (remainingSeconds / totalSeconds);

  Future<void> restore() async {
    final settings = await repository.loadSettings();
    final raw = settings['pomo_state'];
    if (raw == null) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final phaseIndex = (data['phase'] as int?) ?? 0;
      _phase = PomodoroPhase.values[phaseIndex.clamp(0, 2)];
      _cycleCount = (data['cycle'] as int?) ?? 0;
      _subjectId = data['subjectId'] as int?;
      _subjectName = (data['subjectName'] as String?) ?? '';
      _remaining = ((data['remaining'] as int?) ?? totalSeconds).clamp(
        0,
        totalSeconds,
      );
      final started = data['startedAt'] as int?;
      _startedAt = started == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(started);
      final end = data['endAt'] as int?;
      if ((data['running'] as bool?) == true && end != null) {
        _endAt = DateTime.fromMillisecondsSinceEpoch(end);
        _running = true;
        if (!_endAt!.isAfter(DateTime.now())) {
          await _complete(silent: true);
        } else {
          _startTicker();
        }
      }
    } catch (_) {
      _resetState();
    }
    notifyListeners();
  }

  Future<void> updateConfig(PomodoroConfig config) async {
    _config = config;
    if (!_running && _startedAt == null) {
      _remaining = totalSeconds;
    } else {
      _remaining = _remaining.clamp(0, totalSeconds);
    }
    if (_running && _endAt != null) {
      if (!config.notificationsEnabled) {
        await notifications.cancelTimer();
      } else {
        await notifications.scheduleEnd(
          _endAt!,
          title: switch (_phase) {
            PomodoroPhase.focus => 'Focus session completed',
            PomodoroPhase.shortBreak => 'Short break completed',
            PomodoroPhase.longBreak => 'Long break completed',
          },
          body: switch (_phase) {
            PomodoroPhase.focus => 'Focus session completed! Time for a break.',
            PomodoroPhase.shortBreak =>
              'Break completed! Ready to focus again?',
            PomodoroPhase.longBreak =>
              'Long break completed! Let’s get back to studying.',
          },
          sound: _config.sound,
          vibration: _config.vibration,
        );
      }
    }
    notifyListeners();
  }

  void setPhase(PomodoroPhase phase) {
    if (_running) return;
    _phase = phase;
    _remaining = totalSeconds;
    _startedAt = null;
    _persist();
    notifyListeners();
  }

  void start() {
    if (_running) return;
    if (_remaining <= 0) _remaining = totalSeconds;
    _startedAt ??= DateTime.now();
    _endAt = DateTime.now().add(Duration(seconds: _remaining));
    _running = true;
    _completing = false;
    _startTicker();
    if (_config.notificationsEnabled) {
      unawaited(notifications.requestPermission());
      unawaited(
        notifications.scheduleEnd(
          _endAt!,
          title: switch (_phase) {
            PomodoroPhase.focus => 'Focus session completed',
            PomodoroPhase.shortBreak => 'Short break completed',
            PomodoroPhase.longBreak => 'Long break completed',
          },
          body: switch (_phase) {
            PomodoroPhase.focus => 'Focus session completed! Time for a break.',
            PomodoroPhase.shortBreak =>
              'Break completed! Ready to focus again?',
            PomodoroPhase.longBreak =>
              'Long break completed! Let’s get back to studying.',
          },
          sound: _config.sound,
          vibration: _config.vibration,
        ),
      );
    }
    _persist();
    notifyListeners();
  }

  void pause() {
    if (!_running) return;
    _remaining = remainingSeconds;
    _running = false;
    _endAt = null;
    _ticker?.cancel();
    _ticker = null;
    unawaited(notifications.cancelTimer());
    _persist();
    notifyListeners();
  }

  void toggle() => _running ? pause() : start();

  void reset() {
    _ticker?.cancel();
    _ticker = null;
    _running = false;
    _endAt = null;
    _startedAt = null;
    _remaining = totalSeconds;
    _completing = false;
    unawaited(notifications.cancelTimer());
    _persist();
    notifyListeners();
  }

  void resetAll() {
    _ticker?.cancel();
    _ticker = null;
    _running = false;
    _endAt = null;
    _startedAt = null;
    _phase = PomodoroPhase.focus;
    _cycleCount = 0;
    _subjectId = null;
    _subjectName = '';
    _remaining = totalSeconds;
    _completing = false;
    lastCompleted = null;
    unawaited(notifications.cancelTimer());
    _persist();
    notifyListeners();
  }

  void skipPhase() {
    _ticker?.cancel();
    _ticker = null;
    _running = false;
    _endAt = null;
    _startedAt = null;
    unawaited(notifications.cancelTimer());
    _phase = isBreak ? PomodoroPhase.focus : _nextBreak();
    _remaining = totalSeconds;
    _persist();
    notifyListeners();
  }

  PomodoroPhase _nextBreak() =>
      _cycleCount > 0 && _cycleCount % _config.cycle == 0
      ? PomodoroPhase.longBreak
      : PomodoroPhase.shortBreak;

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!_running) return;
      if (remainingSeconds <= 0) {
        unawaited(_complete());
      } else {
        notifyListeners();
      }
    });
  }

  Future<void> _complete({bool silent = false}) async {
    if (_completing) return;
    _completing = true;
    _ticker?.cancel();
    _ticker = null;

    await notifications.cancelTimer();
    final finished = _phase;
    final endedAt = _endAt ?? DateTime.now();
    final started =
        _startedAt ?? endedAt.subtract(Duration(seconds: totalSeconds));
    _running = false;
    _endAt = null;
    _startedAt = null;

    if (finished == PomodoroPhase.focus) {
      _cycleCount++;
      try {
        await repository.insertPomodoro(
          PomodoroSession(
            kind: 'focus',
            minutes: _config.focus,
            startedAt: started,
            completedAt: endedAt.isAfter(DateTime.now())
                ? DateTime.now()
                : endedAt,
            subjectId: _subjectId,
            subjectName: _subjectName,
          ),
        );
        onSessionSaved();
      } catch (_) {}
      _phase = _nextBreak();
    } else {
      _phase = PomodoroPhase.focus;
    }
    _remaining = totalSeconds;
    lastCompleted = finished;
    completionSignal++;
    _persist();
    if (!silent && _config.sound) {
      try {
        await SystemSound.play(SystemSoundType.alert);
      } catch (_) {}
    }
    if (!silent && _config.vibration) {
      try {
        await HapticFeedback.vibrate();
      } catch (_) {}
    }
    if (!silent && _config.notificationsEnabled) {
      await notifications.showNow(
        title: switch (finished) {
          PomodoroPhase.focus => 'Focus session completed',
          PomodoroPhase.shortBreak => 'Short break completed',
          PomodoroPhase.longBreak => 'Long break completed',
        },
        body: switch (finished) {
          PomodoroPhase.focus => 'Focus session completed! Time for a break.',
          PomodoroPhase.shortBreak => 'Break completed! Ready to focus again?',
          PomodoroPhase.longBreak =>
            'Long break completed! Let’s get back to studying.',
        },
        sound: _config.sound,
        vibration: _config.vibration,
      );
    }
    _completing = false;
    notifyListeners();
    if (_config.autoStart && !silent) {
      start();
    }
  }

  void _resetState() {
    _phase = PomodoroPhase.focus;
    _running = false;
    _endAt = null;
    _startedAt = null;
    _remaining = totalSeconds;
  }

  void _persist() {
    final data = jsonEncode({
      'phase': _phase.index,
      'running': _running,
      'endAt': _endAt?.millisecondsSinceEpoch,
      'startedAt': _startedAt?.millisecondsSinceEpoch,
      'remaining': _remaining,
      'cycle': _cycleCount,
      'subjectId': _subjectId,
      'subjectName': _subjectName,
    });
    unawaited(repository.saveSetting('pomo_state', data));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _running) {
      if (remainingSeconds <= 0) {
        unawaited(_complete(silent: true));
      } else {
        _startTicker();
        notifyListeners();
      }
    } else if (state != AppLifecycleState.resumed) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }
}
