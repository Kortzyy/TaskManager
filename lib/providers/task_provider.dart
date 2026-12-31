import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/task.dart';
import '../utils/phone.dart';

// TaskProvider extends ChangeNotifier to manage task data and notify the UI whenever the list changes.
class TaskProvider extends ChangeNotifier {
  TaskProvider([List<Task> tasks = const []])
    : _tasks = [...tasks],
      _nextId = _idAfter(tasks);

  // The tasks that were kept on the phone the last time.
  static Future<TaskProvider> load() async {
    final provider = TaskProvider(_decode(await Phone.read(_name)));
    Phone.onTasksChanged(provider._changedOutside);
    provider.timePassed();
    Phone.refresh();
    return provider;
  }

  // The name under which the phone keeps the tasks.
  static const _name = 'tasks';

  List<Task> _tasks;
  int _nextId;

  static int _idAfter(List<Task> tasks) =>
      tasks.fold(0, (next, task) => math.max(next, task.id + 1));

  // Exposes the task list as read-only to the UI.
  List<Task> get tasks => List.unmodifiable(_tasks);

  // Everything that still has to be done. The first task is the one to do next.
  List<Task> get pending => _sorted((task) => !task.isDone);

  List<Task> inGroup(TaskGroup group, DateTime now) =>
      _sorted((task) => task.groupAt(now) == group);

  List<Task> onDay(DateTime day) =>
      _sorted((task) => DateUtils.isSameDay(task.date, day));

  // The tasks that are due within a day, and the ones that are overdue.
  List<Task> dueSoon(DateTime now) =>
      _tasks.where((task) => !task.isDone && task.isDueSoon(now)).toList()
        ..sort(Task.newestFirst);

  // How many reminders have come that you have not seen yet.
  int newReminders(DateTime now) => _tasks
      .where(
        (task) => !task.isDone && !task.isReminderSeen && task.isReminded(now),
      )
      .length;

  List<Task> _sorted(bool Function(Task task) test) =>
      _tasks.where(test).toList()..sort(Task.inOrder);

  // Adds a new task to the list and triggers a UI rebuild on all widgets that are listening via context.watch() or Consumer.
  void addTask(
    String title, {
    String note = '',
    DateTime? date,
    TimeOfDay? time,
    Repeat? repeat,
  }) {
    final task = Task(
      id: _nextId++,
      title: title,
      note: note,
      date: date,
      time: time,
      repeat: repeat,
    );
    _tasks.add(_justSaved(task));
    _changed();
  }

  // Changes what a task says, and when it is due.
  void editTask(
    int id,
    String title, {
    String note = '',
    DateTime? date,
    TimeOfDay? time,
    Repeat? repeat,
  }) => _replace(
    id,
    (task) => _justSaved(
      Task(
        id: id,
        title: title,
        note: note,
        date: date,
        time: time,
        repeat: repeat,
        monthDay: date == task.date ? task.monthDay : null,
        isPinned: task.isPinned,
        isDone: task.isDone,
        snoozedTo: date == task.date && time == task.time
            ? task.snoozedTo
            : null,
      ),
    ),
  );

  void setPinned(int id, {required bool isPinned}) =>
      _replace(id, (task) => task.copyWith(isPinned: isPinned));

  // Finishes a task, and adds the next one if it repeats. The other part of the
  // answer undoes all of that. Tasks.kt does the same for the widget and for a
  // reminder.
  ({Task? next, VoidCallback undo}) finish(int id) {
    final task = _tasks.where((task) => task.id == id).firstOrNull;
    var next = task?.next;
    if (next != null) {
      next = _justSaved(next.copyWith(id: _nextId++, isPinned: false));
      _tasks.add(next);
    }
    _replace(id, (task) => task.finished());
    return (
      next: next,
      undo: () {
        _tasks.removeWhere((other) => other.id == next?.id);
        _replace(id, (finished) => task ?? finished);
      },
    );
  }

  void reopen(int id) => _replace(id, (task) => task.copyWith(isDone: false));

  void _replace(int id, Task Function(Task task) change) {
    final index = _tasks.indexWhere((task) => task.id == id);
    if (index == -1) return;
    _tasks[index] = change(_tasks[index]);
    _changed();
  }

  // When it is too late to remind you one day before, the reminder comes on the
  // day itself. If that is over as well, there is nothing new to tell you. One
  // day before is never the right moment for a task that you do every day. A
  // snooze stays until it is over.
  static Task _justSaved(Task task) {
    final now = DateTime.now();
    var saved = task.atNow(now);
    saved = saved.copyWith(
      remindsOnDay: saved.repeat == Repeat.daily || saved.isDueSoon(now),
      keepsSnooze: saved.snoozedTo?.isAfter(now) ?? false,
    );
    return saved.copyWith(isReminderSeen: saved.isReminded(now));
  }

  // Removes a task and returns the position it had, so the UI can offer an undo.
  int deleteTask(int id) {
    final index = _tasks.indexWhere((task) => task.id == id);
    if (index == -1) return index;
    _tasks.removeAt(index);
    _changed();
    return index;
  }

  // Puts a deleted task back where it was.
  void restoreTask(int index, Task task) {
    _tasks.insert(index.clamp(0, _tasks.length), task);
    _changed();
  }

  // Puts the tasks of a backup in the place of all others. The answer undoes
  // that, and keeps what you have added since.
  VoidCallback replaceAll(List<Task> backup) {
    final before = _tasks;
    // The phone knows a reminder by the number of its task, so these tasks get
    // new ones, and their reminders start again.
    _tasks = [
      for (final task in backup) _justSaved(task.copyWith(id: _nextId++)),
    ];
    final next = _nextId;
    _changed();
    return () {
      _tasks = [...before, ..._tasks.where((task) => task.id >= next)];
      _changed();
    };
  }

  // Remembers that you have seen the reminders, and returns the ids of the
  // tasks whose reminder was still new.
  Set<int> seeReminders(DateTime now) {
    final seen = <int>{};
    for (final (i, task) in _tasks.indexed) {
      if (task.isReminderSeen || !task.isReminded(now)) continue;
      _tasks[i] = task.copyWith(isReminderSeen: true);
      if (!task.isDone) seen.add(task.id);
    }
    if (seen.isNotEmpty) _changed();
    return seen;
  }

  // Time changes the lists too: a reminder comes, a task becomes overdue, or the
  // next one takes the place of a task that you have missed.
  void timePassed() {
    final now = DateTime.now();
    var isChanged = false;
    for (final (i, task) in _tasks.indexed) {
      _tasks[i] = task.atNow(now);
      if (_tasks[i] != task) isChanged = true;
    }
    isChanged ? _changed() : notifyListeners();
  }

  // Once you have seen a task in the app, its notification goes away. This does
  // that too.
  void _changed() {
    notifyListeners();
    Phone.write(_name, jsonEncode(_tasks));
    Phone.refresh();
  }

  // The phone has already saved these tasks.
  void _changedOutside(String tasks) {
    _tasks = _decode(tasks);
    _nextId = math.max(_nextId, _idAfter(_tasks));
    notifyListeners();
  }

  static List<Task> _decode(String? text) {
    if (text == null) return const [];
    try {
      if (jsonDecode(text) case final List<Object?> tasks) {
        return tasks.map(Task.fromJson).nonNulls.toList();
      }
    } on FormatException {
      // Not something that the app has written.
    }
    return const [];
  }
}
