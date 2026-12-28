import 'package:material_ui/material_ui.dart';

// The sections of the task list, in the order they are shown.
enum TaskGroup {
  overdue('Overdue'),
  today('Today'),
  comingUp('Coming up'),
  noDate('No date'),
  done('Done');

  const TaskGroup(this.label);

  final String label;
}

// A single to-do item. The date and time are optional, and a time only means
// something together with a date.
class Task {
  const Task({
    required this.id,
    required this.title,
    this.date,
    this.time,
    this.isDone = false,
    this.isReminderSeen = false,
  });

  final int id;
  final String title;
  final DateTime? date;
  final TimeOfDay? time;
  final bool isDone;

  // The title for places that have room for one line only.
  String get oneLineTitle => title.replaceAll(RegExp(r'\s*\n\s*'), ' ');

  // Whether you have opened the notifications since the reminder came.
  final bool isReminderSeen;

  // The moment the task becomes overdue. A task without a time is due by the
  // end of its day.
  DateTime? get deadline {
    final date = this.date;
    if (date == null) return null;
    final time = this.time;
    if (time == null) return DateTime(date.year, date.month, date.day + 1);
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  // The moment of the reminder: one day before the task is due. Without a time,
  // it comes in the morning of the day before.
  DateTime? get remindAt {
    final date = this.date;
    if (date == null) return null;
    final time = this.time ?? const TimeOfDay(hour: 9, minute: 0);
    return DateTime(
      date.year,
      date.month,
      date.day - 1,
      time.hour,
      time.minute,
    );
  }

  bool isReminded(DateTime now) {
    final remindAt = this.remindAt;
    return remindAt != null && !remindAt.isAfter(now);
  }

  TaskGroup groupAt(DateTime now) {
    final deadline = this.deadline;
    if (isDone) return TaskGroup.done;
    if (deadline == null) return TaskGroup.noDate;
    if (deadline.isBefore(now)) return TaskGroup.overdue;
    if (DateUtils.isSameDay(date, now)) return TaskGroup.today;
    return TaskGroup.comingUp;
  }

  bool isOverdue(DateTime now) => groupAt(now) == TaskGroup.overdue;

  // Nearest deadline first, and tasks without a date last. Equal deadlines keep
  // the order in which the tasks were added.
  static int byDeadline(Task a, Task b) {
    final first = a.deadline;
    final second = b.deadline;
    if (first == null && second != null) return 1;
    if (first != null && second == null) return -1;
    final order =
        first == null || second == null ? 0 : first.compareTo(second);
    return order != 0 ? order : a.id.compareTo(b.id);
  }

  // The newest reminder first.
  static int byReminder(Task a, Task b) => b.remindAt!.compareTo(a.remindAt!);

  Task copyWith({bool? isDone, bool? isReminderSeen}) => Task(
        id: id,
        title: title,
        date: date,
        time: time,
        isDone: isDone ?? this.isDone,
        isReminderSeen: isReminderSeen ?? this.isReminderSeen,
      );

  // A task as it is kept on the phone. The date and the time are parts of a
  // calendar and a clock, so they stay the same in another time zone.
  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        if (date case final date?) 'date': [date.year, date.month, date.day],
        if (time case final time?) 'time': [time.hour, time.minute],
        if (isDone) 'done': true,
        if (isReminderSeen) 'seen': true,
      };

  // Null if this is not a task.
  static Task? fromJson(Object? json) {
    if (json case {
      'id': final int id,
      'title': final String title,
    } && final Map<String, Object?> task) {
      return Task(
        id: id,
        title: title,
        date: switch (task['date']) {
          [final int year, final int month, final int day] =>
            DateTime(year, month, day),
          _ => null,
        },
        time: switch (task['time']) {
          [final int hour, final int minute] =>
            TimeOfDay(hour: hour, minute: minute),
          _ => null,
        },
        isDone: task['done'] == true,
        isReminderSeen: task['seen'] == true,
      );
    }
    return null;
  }
}
