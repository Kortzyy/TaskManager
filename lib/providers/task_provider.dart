import 'package:flutter/material.dart';

// TaskProvider extends ChangeNotifier to manage task data and notify the UI whenever the list changes.
class TaskProvider extends ChangeNotifier {
  final List<String> _tasks = [];

  // Exposes the task list as read-only to the UI.
  List<String> get tasks => _tasks;

  // Adds a new task to the list and triggers a UI rebuild on all widgets that are listening via context.watch() or Consumer.
  void addTask(String title) {
    _tasks.add(title);
    notifyListeners();
  }

  // Removes a task at the given index and triggers a UI rebuild.
  void deleteTask(int index) {
    _tasks.removeAt(index);
    notifyListeners();
  }
}