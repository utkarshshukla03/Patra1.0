import 'package:flutter/material.dart';

/// One place for how times are written across chats and likes.
abstract final class TimeFormat {
  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

  static String _date(DateTime t, DateTime now) {
    final base = '${t.day} ${_months[t.month - 1]}';
    return t.year == now.year ? base : '$base ${t.year}';
  }

  /// Compact time for list rows: "now", "5m", "3h", "Mon", "12 Dec",
  /// "12 Dec 2025".
  static String short(DateTime time, {DateTime? now}) {
    now ??= DateTime.now();
    final diff = now.difference(time);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    final days = _day(now).difference(_day(time)).inDays;
    if (days < 7) return _weekdays[time.weekday - 1].substring(0, 3);
    return _date(time, now);
  }

  /// Day separator in a conversation: "Today", "Yesterday", "Monday",
  /// "12 Dec".
  static String day(DateTime time, {DateTime? now}) {
    now ??= DateTime.now();
    final days = _day(now).difference(_day(time)).inDays;
    if (days == 0) return 'Today';
    if (days == 1) return 'Yesterday';
    if (days < 7) return _weekdays[time.weekday - 1];
    return _date(time, now);
  }

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Clock time in the phone's format ("3:05 PM" or "15:05").
  static String clock(BuildContext context, DateTime time) {
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(time),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
  }
}
