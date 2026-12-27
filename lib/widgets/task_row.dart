import 'package:material_ui/material_ui.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';
import 'strike_text.dart';
import 'task_actions.dart';
import 'task_check.dart';

// A task in a list: words on the left, controls on the right. Drag it to the
// right to cross it out, or to the left to delete it.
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
    return Column(
      children: [
        const _RowLine(),
        TaskGestures(
          task: task,
          offerUndo: offerUndo,
          builder: (context, strike, toggle) => Padding(
            padding: const EdgeInsets.only(
              left: AppGrid.cardPadding,
              right: AppGrid.cardPadding - TaskCheck.inset,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 70),
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StrikeText(
                            task.title,
                            strike: strike,
                            style: AppText.title,
                            maxLines: 3,
                          ),
                          if (caption != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                caption,
                                style: isOverdue
                                    ? AppText.caption.copyWith(
                                        color: AppColors.dangerText,
                                      )
                                    : AppText.caption,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (showDelete)
                    IconButton(
                      tooltip: 'Delete "${task.title}"',
                      onPressed: () => deleteTask(context, task),
                      color: AppColors.outline,
                      iconSize: 22,
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  TaskCheck(
                    title: task.title,
                    isDone: task.isDone,
                    strike: strike,
                    onTap: toggle,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// The hairline above a row, from the start of the words to the end of the
// controls.
class _RowLine extends StatelessWidget {
  const _RowLine();

  @override
  Widget build(BuildContext context) => Container(
    height: 1,
    margin: const EdgeInsets.symmetric(horizontal: AppGrid.cardPadding),
    color: AppColors.line,
  );
}
