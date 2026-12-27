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

  Task copyWith({bool? isDone}) => Task(
        id: id,
        title: title,
        date: date,
        time: time,
        isDone: isDone ?? this.isDone,
      );
}
