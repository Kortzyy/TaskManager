import 'package:material_ui/material_ui.dart';

import '../models/task.dart';

const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];

const weekdayNames = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', //
  'Saturday', 'Sunday',
];

String weekday(DateTime date) => weekdayNames[date.weekday - 1];

String shortWeekday(DateTime date) => weekday(date).substring(0, 3);

String shortMonth(DateTime date) => monthNames[date.month - 1].substring(0, 3);

// "Dec 25", with the year added when it isn't the current one.
String shortDate(DateTime date, DateTime now) =>
    '${shortMonth(date)} ${date.day}'
    '${date.year == now.year ? '' : ', ${date.year}'}';

// Compared in UTC so a daylight saving change can't shorten a day.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

// "Today", "Tomorrow", "Yesterday", or a short date such as "Fri, Dec 25".
String relativeDay(DateTime date, DateTime now) =>
    switch (daysBetween(now, date)) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      _ => '${shortWeekday(date)}, ${shortDate(date, now)}',
    };

// The same label for the middle of a sentence: "today" instead of "Today".
String inSentence(String label) => label.replaceFirstMapped(
  RegExp('^(Today|Tomorrow|Yesterday)'),
  (day) => day[0]!.toLowerCase(),
);

// "Today at 9:00 AM", "Tomorrow", "No date", or "Was due yesterday", and how
// often the task comes back: "Tomorrow · Weekly".
String dueLabel(BuildContext context, Task task, DateTime now) {
  final date = task.date;
  if (date == null) return 'No date';
  final label = dayAndTime(context, date, task.time, now);
  return _withRepeat(
    task,
    task.isOverdue(now) ? 'Was due ${inSentence(label)}' : label,
  );
}

// "Today at 9:00 AM", or only the day. When this takes two lines, the time is on
// the second one.
String dayAndTime(
  BuildContext context,
  DateTime date,
  TimeOfDay? time,
  DateTime now,
) => [
  _keepTogether(relativeDay(date, now)),
  if (time != null) _keepTogether('at ${time.format(context)}'),
].join(' ');

String _keepTogether(String words) => words.replaceAll(' ', '\u00A0');

// "9:00 AM", or "Any time · Daily", for a place that already has the day.
String timeLabel(BuildContext context, Task task) =>
    _withRepeat(task, task.time?.format(context) ?? 'Any time');

String _withRepeat(Task task, String label) => switch (task.repeat) {
  null => label,
  final repeat => '$label\u00A0· ${repeat.label}',
};

// "Every day", "Every Thursday", or "Every month on the 31st".
String repeatLabel(Repeat repeat, DateTime date, {int? monthDay}) =>
    switch (repeat) {
      Repeat.daily => 'Every day',
      Repeat.weekly => 'Every ${weekday(date)}',
      Repeat.monthly => 'Every month on the ${_nth(monthDay ?? date.day)}',
    };

// "1st", "2nd", "3rd", or "11th".
String _nth(int day) => switch (day) {
  1 || 21 || 31 => '${day}st',
  2 || 22 => '${day}nd',
  3 || 23 => '${day}rd',
  _ => '${day}th',
};

// "Due tomorrow at 9:00 AM", or "Was due yesterday". After a snooze, the next line
// says when the reminder comes back.
String reminderLabel(BuildContext context, Task task, DateTime now) {
  final label = dueLabel(context, task, now);
  final due = task.isOverdue(now) ? label : 'Due ${inSentence(label)}';
  final snooze = snoozeLabel(context, task, now);
  return snooze == null ? due : '$due\n$snooze';
}

// "Snoozed until 9:00 AM". Null if the task isn't snoozed.
String? snoozeLabel(BuildContext context, Task task, DateTime now) {
  final snoozedTo = task.snoozedTo;
  if (snoozedTo == null || !snoozedTo.isAfter(now)) return null;
  final time = TimeOfDay.fromDateTime(snoozedTo).format(context);
  return 'Snoozed until ${_keepTogether(time)}';
}

DateTime addDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

// [firstWeekday] is 0 for Sunday, as in MaterialLocalizations.
DateTime startOfWeek(DateTime date, int firstWeekday) =>
    addDays(date, -((date.weekday - firstWeekday) % 7));

// "This week", "Next week", "Last week", or the month the week starts in.
String weekTitle(DateTime start, DateTime thisWeek) =>
    switch (daysBetween(thisWeek, start)) {
      0 => 'This week',
      7 => 'Next week',
      -7 => 'Last week',
      _ => monthNames[start.month - 1],
    };

// "Dec 20 to 26", or "Dec 27 to Jan 2, 2027" when the month or year changes.
String weekRange(DateTime start, DateTime now) {
  final end = addDays(start, 6);
  final from = shortDate(start, start);
  if (start.month != end.month) return '$from to ${shortDate(end, now)}';
  return '$from to ${end.day}${end.year == now.year ? '' : ', ${end.year}'}';
}
