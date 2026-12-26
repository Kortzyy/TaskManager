import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import 'cross_out_text.dart';
import 'page_column.dart';

// Crosses a task out first, and marks it as done once the line is drawn.
class FinishTask extends StatefulWidget {
  const FinishTask({
    super.key,
    required this.task,
    required this.builder,
    this.offerUndo = false,
  });

  final Task task;
  final Widget Function(
    BuildContext context,
    bool crossedOut,
    VoidCallback toggle,
  ) builder;

  // For places where a finished task disappears from view.
  final bool offerUndo;

  @override
  State<FinishTask> createState() => _FinishTaskState();
}

class _FinishTaskState extends State<FinishTask> {
  bool _isCrossingOut = false;

  Future<void> _toggle() async {
    if (_isCrossingOut) return;
    final task = widget.task;
    final provider = context.read<TaskProvider>();
    final showUndo = _undoMessenger(context);

    if (!task.isDone && !MediaQuery.disableAnimationsOf(context)) {
      setState(() => _isCrossingOut = true);
      await Future<void>.delayed(
        CrossOutText.duration + const Duration(milliseconds: 160),
      );
      if (mounted) setState(() => _isCrossingOut = false);
    }

    provider.setDone(task.id, isDone: !task.isDone);
    if (!task.isDone && widget.offerUndo) {
      showUndo(
        'Marked as done',
        () => provider.setDone(task.id, isDone: false),
      );
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, widget.task.isDone || _isCrossingOut, _toggle);
}

// Swiping a task to the left deletes it.
class SwipeToDelete extends StatelessWidget {
  const SwipeToDelete({super.key, required this.task, required this.child});

  final Task task;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => deleteTask(context, task),
      background: const ColoredBox(
        color: AppColors.card,
        child: PageColumn(
          child: Align(
            alignment: Alignment.centerRight,
            child: Icon(
              Icons.delete_outline_rounded,
              color: AppColors.danger,
              size: 28,
            ),
          ),
        ),
      ),
      child: child,
    );
  }
}

// Deletes a task and offers to bring it back.
void deleteTask(BuildContext context, Task task) {
  final provider = context.read<TaskProvider>();
  final showUndo = _undoMessenger(context);
  final index = provider.deleteTask(task.id);
  if (index == -1) return;
  showUndo(
    'Deleted "${task.title}"',
    () => provider.restoreTask(index, task),
  );
}

// Looks up everything the message needs right away, because the widget that
// asks for it is often gone by the time the message is shown.
void Function(String message, VoidCallback onUndo) _undoMessenger(
  BuildContext context,
) {
  final messenger = ScaffoldMessenger.of(context);
  final screenWidth = MediaQuery.sizeOf(context).width;

  return (message, onUndo) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        persist: false,
        width: math.min(screenWidth, AppGrid.columnWidth) - AppGrid.margin * 2,
        content: Text(message, maxLines: 1, overflow: TextOverflow.ellipsis),
        action: SnackBarAction(label: 'Undo', onPressed: onUndo),
      ),
    );
}
