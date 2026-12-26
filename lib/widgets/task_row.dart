import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';
import 'cross_out_text.dart';
import 'page_column.dart';
import 'task_actions.dart';
import 'task_check.dart';

// A task in a list: words on the left, controls on the right.
// Swiping left deletes it, and every delete can be undone.
class TaskRow extends StatelessWidget {
  const TaskRow({
    super.key,
    required this.task,
    this.caption,
    this.isOverdue = false,
    this.showDelete = false,
    this.offerUndo = false,
  });

  final Task task;
  final String? caption;
  final bool isOverdue;
  final bool showDelete;
  final bool offerUndo;

  @override
  Widget build(BuildContext context) {
    final caption = this.caption;
    return SwipeToDelete(
      task: task,
      child: FinishTask(
        task: task,
        offerUndo: offerUndo,
        builder: (context, crossedOut, toggle) => PageColumn(
          end: TaskCheck.rowEnd,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CrossOutText(
                        task.title,
                        crossedOut: crossedOut,
                        style: AppText.title,
                        crossedOutColor: AppColors.textMuted,
                        lineColor: AppColors.primaryLight,
                      ),
                      if (caption != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            caption,
                            style: isOverdue
                                ? AppText.caption
                                    .copyWith(color: AppColors.danger)
                                : AppText.caption,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (showDelete)
                  IconButton(
                    tooltip: 'Delete "${task.title}"',
                    onPressed: () => deleteTask(context, task),
                    color: AppColors.textMuted,
                    iconSize: 22,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                TaskCheck(
                  title: task.title,
                  isDone: crossedOut,
                  onTap: toggle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
