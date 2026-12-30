import 'dart:convert';

import '../utils/app_version.dart';
import 'task.dart';

// All tasks in one text, for a file that you keep outside the app. The app can
// read it again, also on another phone.
class Backup {
  const Backup(this.tasks, {required this.savedAt, this.version = appVersion});

  // Any other text is a FormatException.
  factory Backup.fromText(String text) {
    if (jsonDecode(text) case {
      'app': _app,
      'version': final String version,
      'savedAt': final String savedAt,
      'tasks': final List<Object?> tasks,
    }) {
      return Backup(
        tasks.map(Task.fromJson).nonNulls.toList(),
        savedAt: DateTime.parse(savedAt).toLocal(),
        version: versionIn(version),
      );
    }
    throw const FormatException('This is not a backup');
  }

  static const _app = 'ToDos';

  final List<Task> tasks;
  final DateTime savedAt;

  // The version of the app that has made it.
  final String version;

  // An older app would lose what it doesn't know about yet.
  bool get isTooNew => isNewer(version, appVersion);

  // Such as "todos-2026-12-31.json".
  String get fileName =>
      'todos-${savedAt.toIso8601String().split('T').first}.json';

  String toText() => const JsonEncoder.withIndent('  ').convert({
    'app': _app,
    'version': version,
    'savedAt': savedAt.toUtc().toIso8601String(),
    'tasks': tasks,
  });
}
