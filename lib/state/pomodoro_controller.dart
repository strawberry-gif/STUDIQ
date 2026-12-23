import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../services/notification_service.dart';

enum PomodoroPhase { focus, shortBreak, longBreak }

enum PomodoroStatus { idle, running, paused, completed }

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

  PomodoroConfig normalized() => PomodoroConfig(
    focus: focus.clamp(1, 180),
    shortBreak: shortBreak.clamp(1, 60),
    longBreak: longBreak.clamp(1, 120),
    cycle: cycle.clamp(2, 10),
    dailyGoal: dailyGoal.clamp(1, 20),
    sound: sound,
    notificationsEnabled: notificationsEnabled,
    vibration: vibration,
    autoStart: autoStart,
  );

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
    DateTime Function()? clock,
  }) : _config = config.normalized(),
       _clock = clock ?? DateTime.now {
    _remaining = _config.focus * 60;
    WidgetsBinding.instance.addObserver(this);
  }

  final Repository repository;
  final NotificationService notifications;
  final VoidCallback onSessionSaved;
  final DateTime Function() _clock;

  PomodoroConfig _config;
  PomodoroPhase _phase = PomodoroPhase.focus;
  PomodoroStatus _status = PomodoroStatus.idle;
  DateTime? _endAt;
  DateTime? _startedAt;
  late int _remaining;
  int? _subjectId;
  String _subjectName = '';
  int _cycleCount = 0;
  Timer? _ticker;
  bool _completing = false;
  bool _disposed = false;
  int _notificationToken = 0;
  Future<void> _writeQueue = Future<void>.value();
  int completionSignal = 0;
  PomodoroPhase? lastCompleted;

  PomodoroConfig get config => _config;
  PomodoroPhase get phase => _phase;
  PomodoroStatus get status => _status;
  bool get running => _status == PomodoroStatus.running;
  bool get paused => _status == PomodoroStatus.paused;
  bool get completed => _status == PomodoroStatus.completed;
  bool get isBreak => _phase != PomodoroPhase.focus;
  int get totalSeconds => _config.minutesFor(_phase) * 60;
  int get cycleCount => _cycleCount;
  int? get subjectId => _subjectId;
  String get subjectName => _subjectName;
  bool get hasStarted =>
      _status == PomodoroStatus.running ||
      _status == PomodoroStatus.paused ||
      _remaining < totalSeconds;

  void setSubject(int? id, String name) {
    final nextName = id == null ? '' : name;
    if (_subjectId == id && _subjectName == nextName) return;
    _subjectId = id;
    _subjectName = nextName;
    unawaited(_persist());
    _notify();
  }

  int get remainingSeconds {
    final total = totalSeconds;
    final end = _endAt;
    if (_status == PomodoroStatus.running && end != null) {
      final ms = end.difference(_clock()).inMilliseconds;
      final seconds = ms <= 0 ? 0 : (ms / 1000).ceil();
      return seconds > total ? total : seconds;
    }
    return _remaining.clamp(0, total);
  }

  double get progress =>
      totalSeconds == 0 ? 0 : 1 - (remainingSeconds / totalSeconds);

  Future<void> restore() async {
    _ticker?.cancel();
    _ticker = null;
    _completing = false;
    final settings = await repository.loadSettings();
    final raw = settings['pomo_state'];
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid pomodoro state');
      }
      final data = decoded;
      int readInt(String key, {int? fallback}) {
        final value = data[key];
        if (value == null) {
          if (fallback != null) return fallback;
          throw const FormatException('Missing pomodoro state value');
        }
        if (value is int) return value;
        if (value is num && value.isFinite && value == value.roundToDouble()) {
          return value.toInt();
        }
        throw const FormatException('Invalid pomodoro state value');
      }

      DateTime? readDate(String key) {
        final value = data[key];
        if (value == null) return null;
        if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
        if (value is num && value.isFinite) {
          return DateTime.fromMillisecondsSinceEpoch(value.toInt());
        }
        throw const FormatException('Invalid pomodoro state date');
      }

      final phaseIndex = readInt('phase', fallback: 0).clamp(0, 2);
      _phase = PomodoroPhase.values[phaseIndex];
      final total = totalSeconds;
      final cycleRaw = readInt('cycle', fallback: 0);
      _cycleCount = cycleRaw < 0 ? 0 : cycleRaw;
      final rawSubjectId = data['subjectId'];
      _subjectId = rawSubjectId is int ? rawSubjectId : null;
      final rawSubjectName = data['subjectName'];
      _subjectName = _subjectId == null
          ? ''
          : rawSubjectName is String
          ? rawSubjectName
          : '';
      final savedRemaining = readInt('remaining', fallback: total);
      final rawLastCompleted = data['lastCompleted'];
      PomodoroPhase? restoredLast;
      if (rawLastCompleted is String) {
        for (final candidate in PomodoroPhase.values) {
          if (candidate.name == rawLastCompleted) restoredLast = candidate;
        }
      } else if (rawLastCompleted is int &&
          rawLastCompleted >= 0 &&
          rawLastCompleted < PomodoroPhase.values.length) {
        restoredLast = PomodoroPhase.values[rawLastCompleted];
      }
      lastCompleted = restoredLast;

      final rawStatus = data['status'];
      PomodoroStatus status;
      if (rawStatus == null) {
        final legacyRunning = data['running'] == true;
        _startedAt = readDate('startedAt');
        _endAt = readDate('endAt');
        if (legacyRunning) {
          if (_endAt == null) {
            throw const FormatException('Missing legacy running deadline');
          }
          status = PomodoroStatus.running;
        } else if (_startedAt != null) {
          status = PomodoroStatus.paused;
          _endAt = null;
        } else {
          status = PomodoroStatus.idle;
          _endAt = null;
        }
      } else {
        if (rawStatus is String) {
          status = PomodoroStatus.values.firstWhere(
            (value) => value.name == rawStatus,
            orElse: () => throw const FormatException(
              'Invalid pomodoro status',
            ),
          );
        } else if (rawStatus is int &&
            rawStatus >= 0 &&
            rawStatus < PomodoroStatus.values.length) {
          status = PomodoroStatus.values[rawStatus];
        } else {
          throw const FormatException('Invalid pomodoro status');
        }
        _startedAt = readDate('startedAt');
        _endAt = readDate('endAt');
      }

      switch (status) {
        case PomodoroStatus.running:
          final end = _endAt;
          if (end == null) {
            throw const FormatException('Missing running deadline');
          }
          final now = _clock();
          final ms = end.difference(now).inMilliseconds;
          if (ms <= 0) {
            _status = PomodoroStatus.running;
            _remaining = 0;
            await _complete(silent: true);
            return;
          }
          final seconds = (ms / 1000).ceil();
          _remaining = seconds > total ? total : seconds;
          _endAt = now.add(Duration(seconds: _remaining));
          _status = PomodoroStatus.running;
          final token = ++_notificationToken;
          _startTicker();
          if (_config.notificationsEnabled) {
            unawaited(_scheduleEndNotification(token, _endAt!));
          }
        case PomodoroStatus.paused:
          _endAt = null;
          final remaining = savedRemaining.clamp(0, total);
          if (remaining <= 0) {
            _status = PomodoroStatus.idle;
            _startedAt = null;
            _remaining = total;
          } else {
            _status = PomodoroStatus.paused;
            _remaining = remaining;
          }
        case PomodoroStatus.idle:
          _status = PomodoroStatus.idle;
          _endAt = null;
          _startedAt = null;
          _remaining = total;
        case PomodoroStatus.completed:
          _status = PomodoroStatus.completed;
          _endAt = null;
          _startedAt = null;
          _remaining = total;
      }
      await _persist();
      _notify();
    } catch (_) {
      _ticker?.cancel();
      _ticker = null;
      _resetState();
      _notificationToken++;
      unawaited(_cancelTimerNotification());
      await _persist();
      _notify();
    }
  }

  Future<void> updateConfig(PomodoroConfig config) async {
    _config = config.normalized();
    final total = totalSeconds;
    if (_status == PomodoroStatus.running && _endAt != null) {
      final now = _clock();
      final left = remainingSeconds.clamp(0, total);
      if (left <= 0) {
        await _complete();
        return;
      }
      _remaining = left;
      _endAt = now.add(Duration(seconds: left));
      final token = ++_notificationToken;
      if (!_config.notificationsEnabled) {
        unawaited(_cancelTimerNotification());
      } else {
        unawaited(_scheduleEndNotification(token, _endAt!));
      }
      _startTicker();
    } else if (_status == PomodoroStatus.paused) {
      _remaining = _remaining.clamp(0, total);
    } else {
      _remaining = total;
    }
    await _persist();
    _notify();
  }

  void setPhase(PomodoroPhase phase) {
    if (running || _completing) return;
    _ticker?.cancel();
    _ticker = null;
    _notificationToken++;
    unawaited(_cancelTimerNotification());
    _phase = phase;
    _status = PomodoroStatus.idle;
    _remaining = totalSeconds;
    _startedAt = null;
    _endAt = null;
    unawaited(_persist());
    _notify();
  }

  void start() {
    if (running || _completing) return;
    final now = _clock();
    final total = totalSeconds;
    if (_remaining <= 0 || _remaining > total) _remaining = total;
    _startedAt ??= now;
    _endAt = now.add(Duration(seconds: _remaining));
    _status = PomodoroStatus.running;
    _completing = false;
    final token = ++_notificationToken;
    _startTicker();
    if (_config.notificationsEnabled) {
      unawaited(_scheduleEndNotification(token, _endAt!));
    }
    unawaited(_persist());
    _notify();
  }

  void pause() {
    if (!running) return;
    _remaining = remainingSeconds;
    _status = PomodoroStatus.paused;
    _endAt = null;
    _ticker?.cancel();
    _ticker = null;
    _notificationToken++;
    unawaited(_cancelTimerNotification());
    unawaited(_persist());
    _notify();
  }

  void toggle() => running ? pause() : start();

  void reset() {
    _ticker?.cancel();
    _ticker = null;
    _status = PomodoroStatus.idle;
    _endAt = null;
    _startedAt = null;
    _remaining = totalSeconds;
    _completing = false;
    _notificationToken++;
    unawaited(_cancelTimerNotification());
    unawaited(_persist());
    _notify();
  }

  void resetAll() {
    _ticker?.cancel();
    _ticker = null;
    _status = PomodoroStatus.idle;
    _endAt = null;
    _startedAt = null;
    _phase = PomodoroPhase.focus;
    _cycleCount = 0;
    _subjectId = null;
    _subjectName = '';
    _remaining = totalSeconds;
    _completing = false;
    lastCompleted = null;
    _notificationToken++;
    unawaited(_cancelTimerNotification());
    unawaited(_persist());
    _notify();
  }

  void skipPhase() {
    if (_completing) return;
    _ticker?.cancel();
    _ticker = null;
    _status = PomodoroStatus.idle;
    _endAt = null;
    _startedAt = null;
    _completing = false;
    _notificationToken++;
    unawaited(_cancelTimerNotification());
    _phase = isBreak ? PomodoroPhase.focus : _nextBreak();
    _remaining = totalSeconds;
    unawaited(_persist());
    _notify();
  }

  PomodoroPhase _nextBreak() =>
      _config.cycle > 0 && _cycleCount > 0 && _cycleCount % _config.cycle == 0
      ? PomodoroPhase.longBreak
      : PomodoroPhase.shortBreak;

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (_disposed || !running) return;
      if (remainingSeconds <= 0) {
        unawaited(_complete());
      } else {
        _notify();
      }
    });
  }

  Future<void> _complete({bool silent = false}) async {
    if (_status != PomodoroStatus.running || _completing) return;
    _completing = true;
    _ticker?.cancel();
    _ticker = null;
    final token = ++_notificationToken;
    await _cancelTimerNotification();
    final now = _clock();
    final finished = _phase;
    final endedAt = _endAt ?? now;
    final effectiveEnd = endedAt.isAfter(now) ? now : endedAt;
    final started =
        _startedAt ??
        effectiveEnd.subtract(
          Duration(seconds: _config.minutesFor(finished) * 60),
        );
    _endAt = null;
    _startedAt = null;
    _status = PomodoroStatus.completed;

    if (finished == PomodoroPhase.focus) {
      _cycleCount++;
      try {
        await repository.insertPomodoro(
          PomodoroSession(
            kind: 'focus',
            minutes: _config.focus,
            startedAt: started,
            completedAt: effectiveEnd,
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
    await _persist();
    if (!silent) {
      if (_config.sound) {
        try {
          await SystemSound.play(SystemSoundType.alert);
        } catch (_) {}
      }
      if (_config.vibration) {
        try {
          await HapticFeedback.vibrate();
        } catch (_) {}
      }
      if (_config.notificationsEnabled) {
        await _showCompletionNotification(token, finished);
      }
    }
    _completing = false;
    _notify();
    if (_config.autoStart &&
        !silent &&
        !_disposed &&
        token == _notificationToken &&
        _status == PomodoroStatus.completed) {
      start();
    }
  }

  Future<void> _showCompletionNotification(
    int token,
    PomodoroPhase finished,
  ) async {
    if (!_config.notificationsEnabled || _disposed) return;
    final sound = _config.sound;
    final vibration = _config.vibration;
    final granted = await _requestNotificationPermission();
    if (!granted || token != _notificationToken || _disposed) return;
    try {
      await notifications.showNow(
        title: _completionTitle(finished),
        body: _completionBody(finished),
        sound: sound,
        vibration: vibration,
      );
    } catch (_) {}
  }

  Future<void> _scheduleEndNotification(int token, DateTime end) async {
    if (!_config.notificationsEnabled || !running || _disposed) return;
    final granted = await _requestNotificationPermission();
    if (!granted ||
        token != _notificationToken ||
        !running ||
        _endAt != end ||
        _disposed) {
      return;
    }
    try {
      await notifications.scheduleEnd(
        end,
        title: _completionTitle(_phase),
        body: _completionBody(_phase),
        sound: _config.sound,
        vibration: _config.vibration,
      );
    } catch (_) {}
  }

  Future<bool> _requestNotificationPermission() async {
    try {
      final granted = await notifications.requestPermission();
      if (!granted) return false;
      try {
        await notifications.requestExactAlarmPermission();
      } catch (_) {}
      return true;
    } catch (_) {
      return false;
    }
  }

  String _completionTitle(PomodoroPhase phase) => switch (phase) {
    PomodoroPhase.focus => 'Focus session completed',
    PomodoroPhase.shortBreak => 'Short break completed',
    PomodoroPhase.longBreak => 'Long break completed',
  };

  String _completionBody(PomodoroPhase phase) => switch (phase) {
    PomodoroPhase.focus => 'Focus session completed! Time for a break.',
    PomodoroPhase.shortBreak => 'Break completed! Ready to focus again?',
    PomodoroPhase.longBreak =>
      'Long break completed! Let’s get back to studying.',
  };

  Future<void> _cancelTimerNotification() async {
    try {
      await notifications.cancelTimer();
    } catch (_) {}
  }

  void _resetState() {
    _phase = PomodoroPhase.focus;
    _status = PomodoroStatus.idle;
    _endAt = null;
    _startedAt = null;
    _cycleCount = 0;
    _subjectId = null;
    _subjectName = '';
    lastCompleted = null;
    _completing = false;
    _remaining = totalSeconds;
  }

  Future<void> _persist() {
    final remaining = _status == PomodoroStatus.running
        ? remainingSeconds
        : _remaining;
    final data = jsonEncode({
      'phase': _phase.index,
      'status': _status.name,
      'running': _status == PomodoroStatus.running,
      'endAt': _endAt?.millisecondsSinceEpoch,
      'startedAt': _startedAt?.millisecondsSinceEpoch,
      'remaining': remaining,
      'cycle': _cycleCount,
      'subjectId': _subjectId,
      'subjectName': _subjectName,
      'lastCompleted': lastCompleted?.name,
    });
    final next = _writeQueue.then((_) async {
      try {
        await repository.saveSetting('pomo_state', data);
      } catch (_) {}
    });
    _writeQueue = next;
    return next;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_disposed) return;
    if (state == AppLifecycleState.resumed) {
      if (running) {
        if (remainingSeconds <= 0) {
          unawaited(_complete(silent: true));
        } else {
          _startTicker();
          _notify();
        }
      }
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _notificationToken++;
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _ticker = null;
    super.dispose();
  }
}
