import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const int _timerId = 9000;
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
      final impl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await impl?.createNotificationChannel(
        const AndroidNotificationChannel(
          'studiq_focus',
          'Focus timer',
          description: 'Pomodoro session and break alerts.',
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
          enableLights: true,
        ),
      );
      _initialized = true;
    } catch (error) {
      debugPrint('STUDIQ notifications unavailable: $error');
      _initialized = true;
    }
  }

  Future<bool> requestPermission() async {
    if (!_supported) return false;
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  Future<bool> requestExactAlarmPermission() async {
    if (!_supported) return false;
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestExactAlarmsPermission() ?? false;
  }

  Future<bool> canScheduleExactAlarms() async {
    if (!_supported) return false;
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.canScheduleExactNotifications() ?? false;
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

  NotificationDetails _details(bool sound, bool vibration) {
    final suffix = '${sound ? '' : '_silent'}${vibration ? '' : '_still'}';
    return NotificationDetails(
      android: AndroidNotificationDetails(
        'studiq_focus$suffix',
        suffix.isEmpty
            ? 'Focus timer'
            : 'Focus timer (${[if (!sound) 'no sound', if (!vibration) 'no vibration'].join(', ')})',
        channelDescription: 'Pomodoro session and break alerts.',
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_stat_studiq',
        color: const Color(0xFF17A05F),
        playSound: sound,
        enableVibration: vibration,
        vibrationPattern: vibration
            ? Int64List.fromList(const [0, 250, 100, 250])
            : null,
      ),
    );
  }

  Future<void> scheduleEnd(
    DateTime end, {
    required String title,
    required String body,
    required bool sound,
    required bool vibration,
  }) async {
    if (!_supported) return;
    await initialize();
    try {
      if (!end.isAfter(DateTime.now())) {
        await showNow(
          title: title,
          body: body,
          sound: sound,
          vibration: vibration,
        );
        return;
      }
      await _plugin.cancel(id: _timerId);
      final exactAllowed = await canScheduleExactAlarms();
      await _plugin.zonedSchedule(
        id: _timerId,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(end, tz.local),
        notificationDetails: _details(sound, vibration),
        androidScheduleMode: exactAllowed
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (error) {
      debugPrint('STUDIQ could not schedule the timer alert: $error');
    }
  }

  Future<void> cancelTimer() async {
    if (!_supported) return;
    try {
      await _plugin.cancel(id: _timerId);
    } catch (error) {
      debugPrint('STUDIQ could not cancel the timer alert: $error');
    }
  }

  Future<void> showNow({
    required String title,
    required String body,
    required bool sound,
    required bool vibration,
  }) async {
    if (!_supported) return;
    await initialize();
    try {
      await _plugin.show(
        id: _timerId,
        title: title,
        body: body,
        notificationDetails: _details(sound, vibration),
      );
    } catch (error) {
      debugPrint('STUDIQ could not show the timer alert: $error');
    }
  }
}
