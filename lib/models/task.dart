import 'package:material_ui/material_ui.dart';

// The sections of the task list, in the order they are shown.
enum TaskGroup {
  pinned('Pinned'),
  overdue('Overdue'),
  today('Today'),
  comingUp('Coming up'),
  noDate('No date'),
  done('Done');

  const TaskGroup(this.label);

  final String label;
}

// "no tasks", "1 task", or "12 tasks".
String countOfTasks(int count) => switch (count) {
  0 => 'no tasks',
  1 => '1 task',
  _ => '$count tasks',
};

// A single to-do item. The title is one line, and the note has room for the
// rest. The date and time are optional, and a time only means something together
// with a date.
class Task {
  const Task({
    required this.id,
    required this.title,
    this.note = '',
    this.date,
    this.time,
    this.isPinned = false,
    this.isDone = false,
    this.remindsOnDay = false,
    this.isReminderSeen = false,
  });

  final int id;
  final String title;
  final String note;
  final DateTime? date;
  final TimeOfDay? time;

  // A finished task keeps its pin for when you bring it back.
  final bool isPinned;
  final bool isDone;

  // Whether the reminder comes on the day itself, because the task was saved
  // after the moment one day before.
  final bool remindsOnDay;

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

  // One day before the task is due. Without a time, that is in the morning of
  // the day before.
  DateTime? get dueSoonAt => _momentBefore(days: 1);

  // The moment of the reminder.
  DateTime? get remindAt => remindsOnDay ? _momentBefore(days: 0) : dueSoonAt;

  DateTime? _momentBefore({required int days}) {
    final date = this.date;
    if (date == null) return null;
    final time = this.time ?? const TimeOfDay(hour: 9, minute: 0);
    return DateTime(
      date.year,
      date.month,
      date.day - days,
      time.hour,
      time.minute,
    );
  }

  bool isDueSoon(DateTime now) => _isOver(dueSoonAt, now);

  bool isReminded(DateTime now) => _isOver(remindAt, now);

  static bool _isOver(DateTime? moment, DateTime now) =>
      moment != null && !moment.isAfter(now);

  bool isOverdue(DateTime now) => !isDone && (deadline?.isBefore(now) ?? false);

  TaskGroup groupAt(DateTime now) {
    if (isDone) return TaskGroup.done;
    if (isPinned) return TaskGroup.pinned;
    if (date == null) return TaskGroup.noDate;
    if (isOverdue(now)) return TaskGroup.overdue;
    if (DateUtils.isSameDay(date, now)) return TaskGroup.today;
    return TaskGroup.comingUp;
  }

  // Whether the title and the note have every word that you search for.
  bool matches(String search) {
    final text = '$title\n$note'.toLowerCase();
    return search.toLowerCase().split(RegExp(r'\s+')).every(text.contains);
  }

  // The order of a list: pinned tasks first, then the nearest deadline, and
  // tasks without a date last. Equal deadlines keep the order in which the tasks
  // were added.
  static int inOrder(Task a, Task b) {
    bool isOnTop(Task task) => task.isPinned && !task.isDone;
    if (isOnTop(a) != isOnTop(b)) return isOnTop(a) ? -1 : 1;
    final first = a.deadline;
    final second = b.deadline;
    if (first == null && second != null) return 1;
    if (first != null && second == null) return -1;
    final order = first == null || second == null ? 0 : first.compareTo(second);
    return order != 0 ? order : a.id.compareTo(b.id);
  }

  // The order of the notifications: what became due soon last comes first.
  static int newestFirst(Task a, Task b) =>
      b.dueSoonAt!.compareTo(a.dueSoonAt!);

  Task copyWith({
    int? id,
    bool? isPinned,
    bool? isDone,
    bool? remindsOnDay,
    bool? isReminderSeen,
  }) => Task(
    id: id ?? this.id,
    title: title,
    note: note,
    date: date,
    time: time,
    isPinned: isPinned ?? this.isPinned,
    isDone: isDone ?? this.isDone,
    remindsOnDay: remindsOnDay ?? this.remindsOnDay,
    isReminderSeen: isReminderSeen ?? this.isReminderSeen,
  );

  // A task as it is kept on the phone. The date and the time are parts of a
  // calendar and a clock, so they stay the same in another time zone.
  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    if (note.isNotEmpty) 'note': note,
    if (date case final date?) 'date': [date.year, date.month, date.day],
    if (time case final time?) 'time': [time.hour, time.minute],
    if (isPinned) 'pinned': true,
    if (isDone) 'done': true,
    if (remindsOnDay) 'onDay': true,
    if (isReminderSeen) 'seen': true,
  };

  // Null if this is not a task.
  static Task? fromJson(Object? json) {
    if (json
        case {'id': final int id, 'title': final String title} &&
            final Map<String, Object?> task) {
      // Before there were notes, a title could have more than one line.
      final lines = title.split('\n');
      return Task(
        id: id,
        title: lines.first,
        note: switch (task['note']) {
          final String note => note,
          _ => lines.skip(1).join('\n').trim(),
        },
        date: switch (task['date']) {
          [final int year, final int month, final int day] => DateTime(
            year,
            month,
            day,
          ),
          _ => null,
        },
        time: switch (task['time']) {
          [final int hour, final int minute] => TimeOfDay(
            hour: hour,
            minute: minute,
          ),
          _ => null,
        },
        isPinned: task['pinned'] == true,
        isDone: task['done'] == true,
        remindsOnDay: task['onDay'] == true,
        isReminderSeen: task['seen'] == true,
      );
    }
    return null;
  }
}
