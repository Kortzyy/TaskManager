import 'dart:math' as math;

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

// How often a task comes back after you have finished it.
enum Repeat {
  daily('Daily'),
  weekly('Weekly'),
  monthly('Monthly');

  const Repeat(this.label);

  final String label;
}

// "no tasks", "1 task", or "12 tasks".
String countOfTasks(int count) => switch (count) {
  0 => 'no tasks',
  1 => '1 task',
  _ => '$count tasks',
};

// A single to-do item. The title is one line, and the note has room for the
// rest. The date and time are optional. A time only means something together with
// a date, and so does a repeat.
//
// Task.kt reads the same tasks when the app is closed. What both of them say
// about a task has to be the same.
class Task {
  const Task({
    required this.id,
    required this.title,
    this.note = '',
    this.date,
    this.time,
    this.repeat,
    this.monthDay,
    this.isPinned = false,
    this.isDone = false,
    this.remindsOnDay = false,
    this.isReminderSeen = false,
    this.snoozedTo,
  });

  final int id;
  final String title;
  final String note;
  final DateTime? date;
  final TimeOfDay? time;

  // Null for a task that you do only once.
  final Repeat? repeat;

  // The day of a monthly task, such as 31, while its date is the last day of a
  // shorter month.
  final int? monthDay;

  // A finished task keeps its pin for when you bring it back.
  final bool isPinned;
  final bool isDone;

  // Whether the reminder comes on the day itself, because the task was saved
  // after the moment one day before, or because it comes back every day.
  final bool remindsOnDay;

  // Whether you have opened the notifications since the reminder came.
  final bool isReminderSeen;

  // When to remind you again, after a tap on Snooze in a notification.
  final DateTime? snoozedTo;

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
  DateTime? get remindAt =>
      snoozedTo ?? (remindsOnDay ? _momentBefore(days: 0) : dueSoonAt);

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

  // The same task on its next date. Null if it doesn't repeat.
  Task? get next {
    final (date, repeat) = (this.date, this.repeat);
    if (date == null || repeat == null) return null;
    final day = monthDay ?? date.day;
    final nextDate = switch (repeat) {
      Repeat.daily => DateTime(date.year, date.month, date.day + 1),
      Repeat.weekly => DateTime(date.year, date.month, date.day + 7),
      Repeat.monthly => _inMonth(date.year, date.month + 1, day),
    };
    return Task(
      id: id,
      title: title,
      note: note,
      date: nextDate,
      time: time,
      repeat: repeat,
      monthDay: repeat == Repeat.monthly && day != nextDate.day ? day : null,
      isPinned: isPinned,
      remindsOnDay: repeat == Repeat.daily,
    );
  }

  // The last day of the month, if the month is shorter than that.
  static DateTime _inMonth(int year, int month, int day) {
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, math.min(day, lastDay));
  }

  // The task that counts by now. When you have missed one that repeats, the next
  // one takes its place as soon as that is due within a day. On the day itself,
  // you can still finish it. After a snooze you can do that until the next one
  // reminds you.
  Task atNow(DateTime now) {
    var task = this;
    final today = DateUtils.dateOnly(now);
    while (!isDone && (task.date?.isBefore(today) ?? false)) {
      final next = task.next;
      if (next == null) break;
      final isSnoozed = task.snoozedTo != null;
      if (!(isSnoozed ? next.isReminded(now) : next.isDueSoon(now))) break;
      task = next;
    }
    return task;
  }

  // A finished task no longer repeats, because the next one does.
  Task finished() => Task(
    id: id,
    title: title,
    note: note,
    date: date,
    time: time,
    isPinned: isPinned,
    isDone: true,
    remindsOnDay: remindsOnDay,
    isReminderSeen: isReminderSeen,
  );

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
    bool keepsSnooze = true,
  }) => Task(
    id: id ?? this.id,
    title: title,
    note: note,
    date: date,
    time: time,
    repeat: repeat,
    monthDay: monthDay,
    isPinned: isPinned ?? this.isPinned,
    isDone: isDone ?? this.isDone,
    remindsOnDay: remindsOnDay ?? this.remindsOnDay,
    isReminderSeen: isReminderSeen ?? this.isReminderSeen,
    snoozedTo: keepsSnooze ? snoozedTo : null,
  );

  // A task as it is kept on the phone. The date and the time are parts of a
  // calendar and a clock, so they stay the same in another time zone.
  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    if (note.isNotEmpty) 'note': note,
    if (date case final date?) 'date': [date.year, date.month, date.day],
    if (time case final time?) 'time': [time.hour, time.minute],
    if (repeat case final repeat?) 'repeat': repeat.name,
    'monthDay': ?monthDay,
    if (isPinned) 'pinned': true,
    if (isDone) 'done': true,
    if (remindsOnDay) 'onDay': true,
    if (isReminderSeen) 'seen': true,
    if (snoozedTo case final to?)
      'snooze': [to.year, to.month, to.day, to.hour, to.minute],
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
        repeat: Repeat.values.asNameMap()[task['repeat']],
        monthDay: switch (task['monthDay']) {
          final int day => day,
          _ => null,
        },
        isPinned: task['pinned'] == true,
        isDone: task['done'] == true,
        remindsOnDay: task['onDay'] == true,
        isReminderSeen: task['seen'] == true,
        snoozedTo: switch (task['snooze']) {
          [
            final int year,
            final int month,
            final int day,
            final int hour,
            final int minute,
          ] =>
            DateTime(year, month, day, hour, minute),
          _ => null,
        },
      );
    }
    return null;
  }
}
