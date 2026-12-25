import 'package:flutter/material.dart';

import '../models/task.dart';

// TaskProvider extends ChangeNotifier to manage task data and notify the UI whenever the list changes.
class TaskProvider extends ChangeNotifier {
  final List<Task> _tasks = [];
  int _nextId = 0;

  // Exposes the task list as read-only to the UI.
  List<Task> get tasks => List.unmodifiable(_tasks);

  int count(TaskFilter filter) {
    final now = DateTime.now();
    return _tasks.where((task) => filter.matches(task, now)).length;
  }

  List<Task> where(TaskFilter filter) {
    final now = DateTime.now();
    return _tasks.where((task) => filter.matches(task, now)).toList();
  }

  // The unfinished task with the nearest deadline. Tasks without a date come last.
  Task? get nextUp {
    Task? next;
    for (final task in _tasks) {
      if (task.isDone) continue;
      final deadline = task.deadline;
      final best = next?.deadline;
      if (next == null ||
          (deadline != null && (best == null || deadline.isBefore(best)))) {
        next = task;
      }
    }
    return next;
  }

  // Tasks on one day: untimed tasks first, then the rest by time.
  List<Task> onDay(DateTime day) {
    int minutes(Task task) {
      final time = task.time;
      return time == null ? -1 : time.hour * 60 + time.minute;
    }

    return _tasks.where((task) => DateUtils.isSameDay(task.date, day)).toList()
      ..sort((a, b) => minutes(a).compareTo(minutes(b)));
  }

  // Adds a new task to the list and triggers a UI rebuild on all widgets that are listening via context.watch() or Consumer.
  void addTask(String title, {DateTime? date, TimeOfDay? time}) {
    _tasks.add(Task(id: _nextId++, title: title, date: date, time: time));
    notifyListeners();
  }

  void toggleDone(int id) {
    final index = _tasks.indexWhere((task) => task.id == id);
    if (index == -1) return;
    _tasks[index] = _tasks[index].copyWith(isDone: !_tasks[index].isDone);
    notifyListeners();
  }

  // Removes a task and returns the position it had, so the UI can offer an undo.
  int deleteTask(int id) {
    final index = _tasks.indexWhere((task) => task.id == id);
    if (index == -1) return index;
    _tasks.removeAt(index);
    notifyListeners();
    return index;
  }

  // Puts a deleted task back where it was.
  void restoreTask(int index, Task task) {
    _tasks.insert(index.clamp(0, _tasks.length), task);
    notifyListeners();
  }
}
