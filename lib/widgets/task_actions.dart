import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'cross_out.dart';
import 'strike_text.dart';

// Everything you can do with a task by hand: drag right to cross it out, and
// swipe left to delete it.
class TaskGestures extends StatelessWidget {
  const TaskGestures({
    super.key,
    required this.task,
    this.offerUndo = false,
    this.canDelete = true,
    required this.builder,
  });

  final Task task;

  // For places where a finished task disappears from view.
  final bool offerUndo;
  final bool canDelete;

  // [toggle] finishes the task, or brings it back if it is done already.
  final Widget Function(
    BuildContext context,
    Strike strike,
    VoidCallback toggle,
  )
  builder;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<TaskProvider>();
    final showUndo = undoMessenger(context);

    void reopen() => provider.setDone(task.id, isDone: false);

    return CrossOut(
      crossed: task.isDone,
      onCrossed: () {
        provider.setDone(task.id, isDone: true);
        if (offerUndo) showUndo('Marked as done', reopen);
      },
      onSwipedAway: canDelete ? () => deleteTask(context, task) : null,
      builder: (context, strike, crossOut) =>
          builder(context, strike, task.isDone ? reopen : crossOut),
    );
  }
}

// Deletes a task and offers to bring it back.
void deleteTask(BuildContext context, Task task) {
  final provider = context.read<TaskProvider>();
  final showUndo = undoMessenger(context);
  final index = provider.deleteTask(task.id);
  if (index == -1) return;
  Haptics.remove();
  showUndo('Deleted "${task.title}"', () => provider.restoreTask(index, task));
}

// Looks up everything the message needs right away, because the widget that
// asks for it is often gone by the time the message is shown.
void Function(String message, VoidCallback onUndo, {Duration duration})
undoMessenger(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context);
  final screenWidth = MediaQuery.sizeOf(context).width;

  return (message, onUndo, {duration = const Duration(seconds: 4)}) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        persist: false,
        duration: duration,
        width: math.min(screenWidth, AppGrid.columnWidth) - AppGrid.margin * 2,
        content: Text(message, maxLines: 1, overflow: TextOverflow.ellipsis),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            Haptics.press();
            onUndo();
          },
        ),
      ),
    );
}
