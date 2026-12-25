import 'package:flutter/material.dart';

import '../models/task.dart';

const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];

const weekdayNames = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', //
  'Saturday', 'Sunday',
];

String shortMonth(DateTime date) => monthNames[date.month - 1].substring(0, 3);

// "Friday, December 25"
String longDate(DateTime date) =>
    '${weekdayNames[date.weekday - 1]}, ${monthNames[date.month - 1]} ${date.day}';

// "Today", "Tomorrow", "Yesterday", or a short date such as "Fri, Dec 25".
String relativeDay(DateTime date, DateTime now) {
  // Compared in UTC so a daylight saving change can't shorten a day.
  final days = DateTime.utc(date.year, date.month, date.day)
      .difference(DateTime.utc(now.year, now.month, now.day))
      .inDays;
  return switch (days) {
    0 => 'Today',
    1 => 'Tomorrow',
    -1 => 'Yesterday',
    _ => '${weekdayNames[date.weekday - 1].substring(0, 3)}, '
        '${shortMonth(date)} ${date.day}'
        '${date.year == now.year ? '' : ', ${date.year}'}',
  };
}

// "Today, 9:00 AM", "Tomorrow", or "No date".
String dueLabel(BuildContext context, Task task, DateTime now) {
  final date = task.date;
  if (date == null) return 'No date';
  final time = task.time;
  final day = relativeDay(date, now);
  return time == null ? day : '$day, ${time.format(context)}';
}
