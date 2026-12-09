import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'design.dart';

abstract final class Dates {
  static DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime endOfDay(DateTime d) =>
      DateTime(d.year, d.month, d.day, 23, 59, 59, 999);

  static DateTime startOfWeek(DateTime d) {
    final s = startOfDay(d);
    return s.subtract(Duration(days: s.weekday - DateTime.monday));
  }

  static DateTime startOfMonth(DateTime d) => DateTime(d.year, d.month);

  static DateTime endOfMonth(DateTime d) => DateTime(d.year, d.month + 1, 0);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static int daysBetween(DateTime a, DateTime b) =>
      startOfDay(b).difference(startOfDay(a)).inDays;

  static bool isToday(DateTime d) => isSameDay(d, DateTime.now());

  static bool isTomorrow(DateTime d) =>
      isSameDay(d, DateTime.now().add(const Duration(days: 1)));

  static String time(DateTime d) => DateFormat.jm().format(d);

  static String timeFromMinutes(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    final dt = DateTime(2024, 1, 1, h, m);
    return DateFormat.jm().format(dt);
  }

  static String weekdayShort(int weekday) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[(weekday - 1).clamp(0, 6)];
  }

  static String weekdayLong(int weekday) {
    const names = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return names[(weekday - 1).clamp(0, 6)];
  }

  static String monthShort(int month) =>
      DateFormat.MMM().format(DateTime(2024, month));

  static String fullDate(DateTime d) => DateFormat('EEEE, MMMM d').format(d);

  static String shortDate(DateTime d) => DateFormat('MMM d').format(d);

  static String dayAndMonth(DateTime d) => DateFormat('EEE, MMM d').format(d);

  static String monthYear(DateTime d) => DateFormat('MMMM yyyy').format(d);

  static String compactDate(DateTime d) {
    if (isToday(d)) return 'Today';
    if (isTomorrow(d)) return 'Tomorrow';
    if (d.year == DateTime.now().year) {
      return DateFormat('EEE, MMM d').format(d);
    }
    return DateFormat('MMM d, y').format(d);
  }

  static String deadline(DateTime d) {
    final now = DateTime.now();
    if (isToday(d)) return 'Today · ${time(d)}';
    if (isTomorrow(d)) return 'Tomorrow · ${time(d)}';
    final diff = startOfDay(d).difference(startOfDay(now)).inDays;
    if (diff > 0 && diff < 7) {
      return '${DateFormat('EEEE').format(d)} · ${time(d)}';
    }
    if (d.year == now.year) {
      return '${DateFormat('MMM d').format(d)} · ${time(d)}';
    }
    return '${DateFormat('MMM d, y').format(d)} · ${time(d)}';
  }

  static String greeting(DateTime now) {
    final h = now.hour;
    if (h < 5) return 'Still up';
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    if (h < 21) return 'Good evening';
    return 'Good night';
  }

  static String countdown(DateTime target, {DateTime? from}) {
    final now = from ?? DateTime.now();
    final diff = target.difference(now);
    if (diff.isNegative) {
      final past = now.difference(target);
      if (past.inDays >= 1) {
        return '${past.inDays}d ago';
      }
      if (past.inHours >= 1) return '${past.inHours}h ago';
      return '${math.max(1, past.inMinutes)}m ago';
    }
    if (diff.inDays >= 1) {
      return '${diff.inDays}d ${diff.inHours % 24}h left';
    }
    if (diff.inHours >= 1) {
      return '${diff.inHours}h ${diff.inMinutes % 60}m left';
    }
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m left';
    return 'Due now';
  }

  static String relativeDay(DateTime d) {
    final diff = startOfDay(d).difference(startOfDay(DateTime.now())).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    if (diff > 1 && diff < 7) return DateFormat('EEEE').format(d);
    return DateFormat('MMM d').format(d);
  }

  static String minutesLabel(int minutes) {
    if (minutes < 60) return '${minutes}m';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  static String hoursLabel(int minutes) {
    final hours = minutes / 60;
    if (minutes == 0) return '0h';
    if (hours < 10) return '${hours.toStringAsFixed(hours % 60 == 0 ? 0 : 1)}h';
    return '${hours.round()}h';
  }

  static String timer(int totalSeconds) {
    final s = totalSeconds.clamp(0, 359999);
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }
}

String initialsOf(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return 'S';
  final parts = trimmed
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.length == 1) {
    return parts.first.substring(0, 1).toUpperCase();
  }
  return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
      .toUpperCase();
}

String firstNameOf(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return 'there';
  return trimmed.split(RegExp(r'\s+')).first;
}

String plural(int count, String singular, [String? pluralWord]) =>
    count == 1 ? singular : (pluralWord ?? '${singular}s');

String ordinal(int n) {
  if (n % 100 >= 11 && n % 100 <= 13) return '${n}th';
  return switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  };
}

Color priorityColor(int priority, BuildContext context) {
  final p = context.palette;
  return switch (priority) {
    0 => p.muted,
    1 => p.warning,
    _ => p.danger,
  };
}

String priorityLabel(int priority) => switch (priority) {
  0 => 'Low',
  1 => 'Medium',
  _ => 'High',
};

const weekOrder = <int>[1, 2, 3, 4, 5, 6, 7];

String greetingForHour(int hour) {
  if (hour < 5) return 'Still up';
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  if (hour < 21) return 'Good evening';
  return 'Good night';
}

int daysBetween(DateTime a, DateTime b) =>
    Dates.startOfDay(b).difference(Dates.startOfDay(a)).inDays;

extension IntX on int {
  bool get isValidMinute => this >= 0 && this < 24 * 60;
}

extension DateTimeX on DateTime {
  bool get isWeekend => weekday >= DateTime.saturday;
  DateTime get dateOnly => DateTime(year, month, day);
}
