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

// When the phone reminds you of a task.
enum Reminder {
  none('None'),
  onTime('On time'),
  tenMinutes('10 min', minutes: 10),
  oneHour('1 hour', minutes: 60),
  oneDay('1 day', minutes: 24 * 60);

  const Reminder(this.label, {this.minutes = 0});

  final String label;

  // How long before the task is due.
  final int minutes;

  // Ten minutes before only means something with a time. And one day before is
  // never the right moment for a task that you do every day.
  bool fits(TimeOfDay? time, Repeat? repeat) => switch (this) {
    none || onTime => true,
    tenMinutes || oneHour => time != null,
    oneDay => repeat != Repeat.daily,
  };
}

// One line of the checklist in a task.
typedef TaskStep = ({String text, bool isDone});

// "no tasks", "1 task", or "12 tasks".
String countOfTasks(int count) => switch (count) {
  0 => 'no tasks',
  1 => '1 task',
  _ => '$count tasks',
};

// A single to-do item. The title is one line, and the note has room for the
// rest. A big task can have steps, which you tick off one by one. The date and
// time are optional. A time only means something together with a date, and so do a
// repeat and a reminder.
//
// Task.kt reads the same tasks when the app is closed. What both of them say
// about a task has to be the same.
class Task {
  const Task({
    required this.id,
    required this.title,
    this.note = '',
    this.steps = const [],
    this.date,
    this.time,
    this.repeat,
    this.monthDay,
    this.reminder,
    this.isPinned = false,
    this.isDone = false,
    this.remindsOnTime = false,
    this.isReminderSeen = false,
    this.snoozedTo,
  });

  final int id;
  final String title;
  final String note;

  // Ticking off the last one doesn't finish the task.
  final List<TaskStep> steps;
  final DateTime? date;
  final TimeOfDay? time;

  // Null for a task that you do only once.
  final Repeat? repeat;

  // The day of a monthly task, such as 31, while its date is the last day of a
  // shorter month.
  final int? monthDay;

  // The one that you have chosen. Null if you left that to the app.
  final Reminder? reminder;

  // A finished task keeps its pin for when you bring it back.
  final bool isPinned;
  final bool isDone;

  // Whether the reminder comes on time: because you want that, or because its
  // moment was over when the task was saved.
  final bool remindsOnTime;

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

  // One day before the task is due.
  DateTime? get dueSoonAt => momentOf(Reminder.oneDay);

  // The moment of the reminder.
  DateTime? get remindAt =>
      snoozedTo ?? momentOf(remindsOnTime ? Reminder.onTime : wantedReminder);

  // Without a choice, it comes one day before, or on time for a task that you do
  // every day.
  Reminder get wantedReminder =>
      reminder ?? (repeat == Repeat.daily ? Reminder.onTime : Reminder.oneDay);

  // When that reminder would come. For a task without a time, that is in the
  // morning.
  DateTime? momentOf(Reminder reminder) {
    final date = this.date;
    if (date == null || reminder == Reminder.none) return null;
    final time = this.time ?? const TimeOfDay(hour: 9, minute: 0);
    return DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute - reminder.minutes,
    );
  }

  // Whether you can choose that reminder now. One that is over still makes sense
  // for the next dates of a task that repeats.
  bool canHave(Reminder reminder, DateTime now) =>
      reminder.fits(time, repeat) &&
      (repeat != null || !_isOver(momentOf(reminder), now));

  // The first reminder that is still to come, on this date or on the next ones.
  DateTime? nextReminder(DateTime now) {
    final remindAt = this.remindAt;
    if (!_isOver(remindAt, now)) return remindAt;
    return next?.nextReminder(now);
  }

  bool isDueSoon(DateTime now) => _isOver(dueSoonAt, now);

  bool isReminded(DateTime now) => _isOver(remindAt, now);

  static bool _isOver(DateTime? moment, DateTime now) =>
      moment != null && !moment.isAfter(now);

  bool isOverdue(DateTime now) => !isDone && (deadline?.isBefore(now) ?? false);

  // The same task on its next date, with all steps still to do. Null if it doesn't
  // repeat.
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
      steps: [for (final step in steps) (text: step.text, isDone: false)],
      date: nextDate,
      time: time,
      repeat: repeat,
      monthDay: repeat == Repeat.monthly && day != nextDate.day ? day : null,
      reminder: reminder,
      isPinned: isPinned,
      remindsOnTime: wantedReminder == Reminder.onTime,
    );
  }

  // The last day of the month, if the month is shorter than that.
  static DateTime _inMonth(int year, int month, int day) {
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, math.min(day, lastDay));
  }

  // The task that counts by now. When you have missed one that repeats, the next
  // one takes its place as soon as that is due within a day. On the day itself,
  // you can still finish it, and after a snooze too, until the next one reminds
  // you.
  Task atNow(DateTime now) {
    var task = this;
    final today = DateUtils.dateOnly(now);
    while (!isDone) {
      final next = task.next;
      if (next == null) break;
      final isMissed = task.snoozedTo == null && task.date!.isBefore(today);
      if (!next.isReminded(now) && !(isMissed && next.isDueSoon(now))) break;
      task = next;
    }
    return task;
  }

  // The task with other words, or on another date. The day of a month stays with
  // the date, and a snooze with everything that decides when to remind you.
  Task edited(
    String title, {
    String note = '',
    List<TaskStep> steps = const [],
    DateTime? date,
    TimeOfDay? time,
    Repeat? repeat,
    Reminder? reminder,
  }) {
    final fits = date != null && (reminder?.fits(time, repeat) ?? false);
    final task = Task(
      id: id,
      title: title,
      note: note,
      steps: steps,
      date: date,
      time: time,
      repeat: repeat,
      monthDay: date == this.date ? monthDay : null,
      reminder: fits ? reminder : null,
      isPinned: isPinned,
      isDone: isDone,
      snoozedTo: snoozedTo,
    );
    final isSameMoment =
        date == this.date &&
        time == this.time &&
        task.wantedReminder == wantedReminder;
    return isSameMoment ? task : task.copyWith(keepsSnooze: false);
  }

  // The task as it is when you save it now. A reminder that would be over comes
  // on time instead. If that is over as well, there is nothing new to tell you. A
  // snooze stays until it is over.
  Task savedAt(DateTime now) {
    final task = atNow(now);
    final wanted = task.wantedReminder;
    final saved = task.copyWith(
      remindsOnTime:
          wanted == Reminder.onTime || _isOver(task.momentOf(wanted), now),
      keepsSnooze: !_isOver(task.snoozedTo, now),
    );
    return saved.copyWith(isReminderSeen: saved.isReminded(now));
  }

  // A finished task no longer repeats, because the next one does.
  Task finished() => Task(
    id: id,
    title: title,
    note: note,
    steps: steps,
    date: date,
    time: time,
    reminder: reminder,
    isPinned: isPinned,
    isDone: true,
    remindsOnTime: remindsOnTime,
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

  // Whether the title, the note, and the steps have every word that you search
  // for.
  bool matches(String search) {
    final lines = [title, note, for (final step in steps) step.text];
    final text = lines.join('\n').toLowerCase();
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
    List<TaskStep>? steps,
    bool? isPinned,
    bool? isDone,
    bool? remindsOnTime,
    bool? isReminderSeen,
    bool keepsSnooze = true,
  }) => Task(
    id: id ?? this.id,
    title: title,
    note: note,
    steps: steps ?? this.steps,
    date: date,
    time: time,
    repeat: repeat,
    monthDay: monthDay,
    reminder: reminder,
    isPinned: isPinned ?? this.isPinned,
    isDone: isDone ?? this.isDone,
    remindsOnTime: remindsOnTime ?? this.remindsOnTime,
    isReminderSeen: isReminderSeen ?? this.isReminderSeen,
    snoozedTo: keepsSnooze ? snoozedTo : null,
  );

  // A task as it is kept on the phone. The date and the time are parts of a
  // calendar and a clock, so they stay the same in another time zone. The steps
  // that are done have a list of their own, with their places. So Task.kt only has
  // to leave that out for the next date.
  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    if (note.isNotEmpty) 'note': note,
    if (steps.isNotEmpty) 'steps': [for (final step in steps) step.text],
    if (steps.any((step) => step.isDone))
      'doneSteps': [
        for (final (i, step) in steps.indexed)
          if (step.isDone) i,
      ],
    if (date case final date?) 'date': [date.year, date.month, date.day],
    if (time case final time?) 'time': [time.hour, time.minute],
    if (repeat case final repeat?) 'repeat': repeat.name,
    'monthDay': ?monthDay,
    if (reminder case final reminder?) 'reminder': reminder.name,
    if (isPinned) 'pinned': true,
    if (isDone) 'done': true,
    if (remindsOnTime) 'onDay': true,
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
      final done = task['doneSteps'];
      return Task(
        id: id,
        title: lines.first,
        note: switch (task['note']) {
          final String note => note,
          _ => lines.skip(1).join('\n').trim(),
        },
        steps: switch (task['steps']) {
          final List<Object?> steps => [
            for (final (i, step) in steps.indexed)
              if (step is String)
                (text: step, isDone: done is List && done.contains(i)),
          ],
          _ => const [],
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
        reminder: Reminder.values.asNameMap()[task['reminder']],
        isPinned: task['pinned'] == true,
        isDone: task['done'] == true,
        remindsOnTime: task['onDay'] == true,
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
