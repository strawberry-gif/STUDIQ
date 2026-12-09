import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/utils.dart';
import '../data/models/assignment.dart';
import '../data/models/exam.dart';
import '../data/models/reminder.dart';
import '../data/models/schedule.dart';
import '../data/models/subject.dart';

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _supported = false;

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> initialize() async {
    if (_initialized) return;
    _supported = isSupported;
    if (!_supported) {
      _initialized = true;
      return;
    }
    try {
      tzdata.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
      const android = AndroidInitializationSettings('ic_stat_studiq');
      await _plugin.initialize(
        settings: const InitializationSettings(android: android),
      );
      await _createChannels();
      _initialized = true;
    } catch (error) {
      debugPrint('STUDIQ notifications unavailable: $error');
      _initialized = true;
    }
  }

  Future<void> _createChannels() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return;
    const channels = [
      AndroidNotificationChannel(
        'studiq_classes',
        'Class reminders',
        description: 'Gentle nudges before your classes begin.',
        importance: Importance.high,
      ),
      AndroidNotificationChannel(
        'studiq_tasks',
        'Deadline reminders',
        description: 'Assignments and tasks that need your attention.',
        importance: Importance.high,
      ),
      AndroidNotificationChannel(
        'studiq_exams',
        'Exam reminders',
        description: 'Countdown reminders for upcoming examinations.',
        importance: Importance.high,
      ),
      AndroidNotificationChannel(
        'studiq_focus',
        'Focus sessions',
        description: 'Study timer and daily focus reminders.',
        importance: Importance.defaultImportance,
      ),
      AndroidNotificationChannel(
        'studiq_custom',
        'Custom reminders',
        description: 'Reminders you create yourself.',
        importance: Importance.defaultImportance,
      ),
    ];
    for (final channel in channels) {
      await android.createNotificationChannel(channel);
    }
  }

  Future<bool> requestPermission() async {
    if (!_supported) return false;
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await android?.requestNotificationsPermission();
    return granted ?? false;
  }

  Future<bool> areEnabled() async {
    if (!_supported) return false;
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.areNotificationsEnabled() ?? false;
  }

  NotificationDetails _details(
    String channelId,
    String channelName, {
    String? description,
    Importance importance = Importance.high,
    Priority priority = Priority.high,
  }) => NotificationDetails(
    android: AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: description,
      importance: importance,
      priority: priority,
      icon: 'ic_stat_studiq',
      color: const Color(0xFF6A55D8),
    ),
  );

  Future<bool> syncAll({
    required bool enabled,
    required List<Subject> subjects,
    required List<Schedule> schedules,
    required List<Assignment> assignments,
    required List<Exam> exams,
    required List<Reminder> reminders,
    required Map<String, String> settings,
  }) async {
    if (!_supported) return false;
    await initialize();
    try {
      await _plugin.cancelAll();
    } catch (error) {
      debugPrint('STUDIQ could not clear notifications: $error');
    }
    if (!enabled) return false;

    final subjectById = {for (final subject in subjects) subject.id: subject};
    final now = DateTime.now();

    if (settings['notif_classes'] == '1') {
      for (final schedule in schedules) {
        final subject = subjectById[schedule.subjectId];
        if (subject == null) continue;
        if (schedule.reminderMinutes <= 0) continue;
        final remindAt = _nextClassReminder(
          schedule,
          now,
          schedule.reminderMinutes,
        );
        if (remindAt == null) continue;
        await _safeSchedule(
          id: 1000 + schedule.id!,
          title: '${subject.name} starts soon',
          body:
              '${Dates.timeFromMinutes(schedule.startMinutes)} · ${schedule.room.isNotEmpty ? schedule.room : subject.room}',
          when: remindAt,
          details: _details(
            'studiq_classes',
            'Class reminders',
            description: 'Gentle nudges before your classes begin.',
          ),
          repeat: DateTimeComponents.dayOfWeekAndTime,
        );
      }
    }

    if (settings['notif_tasks'] == '1') {
      for (final assignment in assignments.where((a) => !a.isCompleted)) {
        final subject = subjectById[assignment.subjectId];
        final remindAt = _deadlineReminder(assignment.dueAt, now);
        if (remindAt == null) continue;
        final whenLabel = Dates.isSameDay(assignment.dueAt, remindAt)
            ? 'today at ${Dates.time(assignment.dueAt)}'
            : 'tomorrow at ${Dates.time(assignment.dueAt)}';
        await _safeSchedule(
          id: 2000 + assignment.id!,
          title: 'Assignment due $whenLabel',
          body:
              '${assignment.title}${subject != null ? ' · ${subject.name}' : ''}',
          when: remindAt,
          details: _details(
            'studiq_tasks',
            'Deadline reminders',
            description: 'Assignments and tasks that need your attention.',
          ),
        );
      }
    }

    if (settings['notif_exams'] == '1') {
      for (final exam in exams.where((exam) => exam.examAt.isAfter(now))) {
        final subject = subjectById[exam.subjectId];
        final dayBefore = DateTime(
          exam.examAt.year,
          exam.examAt.month,
          exam.examAt.day,
          9,
        ).subtract(const Duration(days: 1));
        if (dayBefore.isAfter(now)) {
          await _safeSchedule(
            id: 3000 + exam.id! * 2,
            title: 'Exam tomorrow · ${exam.title}',
            body:
                '${subject?.name ?? 'Exam'} at ${Dates.time(exam.examAt)}. ${exam.coverage.isNotEmpty ? exam.coverage : 'Open STUDIQ to review your plan.'}',
            when: dayBefore,
            details: _details(
              'studiq_exams',
              'Exam reminders',
              description: 'Countdown reminders for upcoming examinations.',
            ),
          );
        }
        final twoHoursBefore = exam.examAt.subtract(const Duration(hours: 2));
        if (twoHoursBefore.isAfter(now)) {
          await _safeSchedule(
            id: 3000 + exam.id! * 2 + 1,
            title: '${exam.title} in 2 hours',
            body: subject != null
                ? '${subject.name} · ${Dates.time(exam.examAt)}'
                : 'Starts at ${Dates.time(exam.examAt)}.',
            when: twoHoursBefore,
            details: _details(
              'studiq_exams',
              'Exam reminders',
              description: 'Countdown reminders for upcoming examinations.',
            ),
          );
        }
      }
    }

    for (final reminder in reminders.where((r) => r.enabled)) {
      final when = _nextReminder(reminder, now);
      if (when == null) continue;
      await _safeSchedule(
        id: 4000 + reminder.id!,
        title: reminder.title,
        body: reminder.body.isNotEmpty
            ? reminder.body
            : 'A reminder from STUDIQ.',
        when: when,
        details: _details(
          'studiq_custom',
          'Custom reminders',
          description: 'Reminders you create yourself.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        repeat: switch (reminder.repeat) {
          'daily' => DateTimeComponents.time,
          'weekly' => DateTimeComponents.dayOfWeekAndTime,
          _ => null,
        },
      );
    }

    if (settings['notif_daily_study'] == '1') {
      final time = settings['daily_study_time'] ?? '19:00';
      final parts = time.split(':');
      final hour = int.tryParse(parts.first) ?? 19;
      final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
      var when = DateTime(now.year, now.month, now.day, hour, minute);
      if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
      await _safeSchedule(
        id: 9100,
        title: 'A little focus goes a long way',
        body: 'Open STUDIQ for a study session. Future you says thanks.',
        when: when,
        details: _details(
          'studiq_focus',
          'Focus sessions',
          description: 'Study timer and daily focus reminders.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        repeat: DateTimeComponents.time,
      );
    }
    return true;
  }

  DateTime? _nextClassReminder(
    Schedule schedule,
    DateTime now,
    int leadMinutes,
  ) {
    var delta = (schedule.dayOfWeek - now.weekday) % 7;
    if (delta < 0) delta += 7;
    final day = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(Duration(days: delta));
    var start = day.add(Duration(minutes: schedule.startMinutes));
    var remind = start.subtract(Duration(minutes: leadMinutes));
    if (!remind.isAfter(now)) {
      remind = remind.add(const Duration(days: 7));
    }
    return remind.isAfter(now) ? remind : null;
  }

  DateTime? _deadlineReminder(DateTime due, DateTime now) {
    final dayBefore = DateTime(
      due.year,
      due.month,
      due.day,
      9,
    ).subtract(const Duration(days: 1));
    if (dayBefore.isAfter(now)) return dayBefore;
    final twoHours = due.subtract(const Duration(hours: 2));
    if (twoHours.isAfter(now)) return twoHours;
    return null;
  }

  DateTime? _nextReminder(Reminder reminder, DateTime now) {
    var when = reminder.scheduledAt;
    if (when.isAfter(now)) return when;
    if (reminder.repeat == 'daily') {
      var candidate = DateTime(
        now.year,
        now.month,
        now.day,
        when.hour,
        when.minute,
      );
      if (!candidate.isAfter(now)) {
        candidate = candidate.add(const Duration(days: 1));
      }
      return candidate;
    }
    if (reminder.repeat == 'weekly') {
      var candidate = DateTime(
        now.year,
        now.month,
        now.day,
        when.hour,
        when.minute,
      ).add(Duration(days: (when.weekday - now.weekday) % 7));
      if (!candidate.isAfter(now)) {
        candidate = candidate.add(const Duration(days: 7));
      }
      return candidate;
    }
    return null;
  }

  Future<void> _safeSchedule({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    required NotificationDetails details,
    DateTimeComponents? repeat,
  }) async {
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(when, tz.local),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: repeat,
      );
    } catch (error) {
      debugPrint('STUDIQ could not schedule notification $id: $error');
    }
  }

  Future<void> scheduleFocusEnd(DateTime end) async {
    if (!_supported) return;
    await initialize();
    await _safeSchedule(
      id: 9000,
      title: 'Focus session complete',
      body: 'Nice work. Take a breath and log your progress in STUDIQ.',
      when: end,
      details: _details(
        'studiq_focus',
        'Focus sessions',
        description: 'Study timer and daily focus reminders.',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
  }

  Future<void> cancelFocusEnd() async {
    if (!_supported) return;
    try {
      await _plugin.cancel(id: 9000);
    } catch (error) {
      debugPrint('STUDIQ could not cancel focus notification: $error');
    }
  }

  Future<void> showNow({required String title, required String body}) async {
    if (!_supported) return;
    await initialize();
    try {
      await _plugin.show(
        id: 9500,
        title: title,
        body: body,
        notificationDetails: _details(
          'studiq_custom',
          'Custom reminders',
          description: 'Reminders you create yourself.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      );
    } catch (error) {
      debugPrint('STUDIQ could not show notification: $error');
    }
  }
}
