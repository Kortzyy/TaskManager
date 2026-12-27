import 'package:material_ui/material_ui.dart';

import '../models/task.dart';

// TaskProvider extends ChangeNotifier to manage task data and notify the UI whenever the list changes.
class TaskProvider extends ChangeNotifier {
  final List<Task> _tasks = [];
  int _nextId = 0;

  // Exposes the task list as read-only to the UI.
  List<Task> get tasks => List.unmodifiable(_tasks);

  // Everything that still has to be done. The first task is the one to do next.
  List<Task> get pending => _sorted((task) => !task.isDone);

  List<Task> inGroup(TaskGroup group, DateTime now) =>
      _sorted((task) => task.groupAt(now) == group);

  List<Task> onDay(DateTime day) =>
      _sorted((task) => DateUtils.isSameDay(task.date, day));

  List<Task> _sorted(bool Function(Task task) test) =>
      _tasks.where(test).toList()..sort(Task.byDeadline);

  // Adds a new task to the list and triggers a UI rebuild on all widgets that are listening via context.watch() or Consumer.
  void addTask(String title, {DateTime? date, TimeOfDay? time}) {
    _tasks.add(Task(id: _nextId++, title: title, date: date, time: time));
    notifyListeners();
  }

  void setDone(int id, {required bool isDone}) {
    final index = _tasks.indexWhere((task) => task.id == id);
    if (index == -1) return;
    _tasks[index] = _tasks[index].copyWith(isDone: isDone);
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
