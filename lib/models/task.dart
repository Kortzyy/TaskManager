import 'package:flutter/material.dart';

// A single to-do item. The date and time are optional, and a time only means
// something together with a date.
class Task {
  const Task({
    required this.id,
    required this.title,
    this.date,
    this.time,
    this.isDone = false,
  });

  final int id;
  final String title;
  final DateTime? date;
  final TimeOfDay? time;
  final bool isDone;

  // The moment the task becomes overdue. A task without a time is due by the
  // end of its day.
  DateTime? get deadline {
    final date = this.date;
    if (date == null) return null;
    final time = this.time;
    if (time == null) return DateTime(date.year, date.month, date.day + 1);
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  bool isOverdue(DateTime now) =>
      !isDone && (deadline?.isBefore(now) ?? false);

  bool isDueToday(DateTime now) =>
      !isDone && !isOverdue(now) && DateUtils.isSameDay(date, now);

  Task copyWith({bool? isDone}) => Task(
        id: id,
        title: title,
        date: date,
        time: time,
        isDone: isDone ?? this.isDone,
      );
}

// The views offered on the Tasks tab and by the dashboard tiles.
enum TaskFilter {
  all('All'),
  toDo('To do'),
  dueToday('Due today'),
  overdue('Overdue'),
  done('Done');

  const TaskFilter(this.label);

  final String label;

  bool matches(Task task, DateTime now) => switch (this) {
        TaskFilter.all => true,
        TaskFilter.toDo => !task.isDone,
        TaskFilter.dueToday => task.isDueToday(now),
        TaskFilter.overdue => task.isOverdue(now),
        TaskFilter.done => task.isDone,
      };
}
