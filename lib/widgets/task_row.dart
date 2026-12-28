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
    this.isNew = false,
    this.hasLine = true,
    this.showDelete = false,
    this.offerUndo = false,
  });

  final Task task;
  final String? caption;
  final bool isOverdue;

  // Puts a violet dot in front of it.
  final bool isNew;

  // Whether a line separates it from what is above it.
  final bool hasLine;
  final bool showDelete;
  final bool offerUndo;

  @override
  Widget build(BuildContext context) {
    final caption = this.caption;
    final text = context.text;
    return Column(
      children: [
        if (hasLine) const _RowLine(),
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
                    // A screen reader reads the words of one task at a time.
                    child: Semantics(
                      container: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                if (isNew) const _NewDot(),
                                StrikeText(
                                  task.title,
                                  strike: strike,
                                  style: text.title,
                                  maxLines: 3,
                                ),
                              ],
                            ),
                            if (caption != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  caption,
                                  style: text.caption.copyWith(
                                    color: isOverdue
                                        ? context.colors.dangerText
                                        : null,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (showDelete)
                    IconButton(
                      tooltip: 'Delete "${task.title}"',
                      onPressed: () => deleteTask(context, task),
                      color: context.colors.outline,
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

// A violet dot in the margin, next to the first line of the title.
class _NewDot extends StatelessWidget {
  const _NewDot();

  static const _size = 7.0;

  @override
  Widget build(BuildContext context) {
    final style = context.text.title;
    final line =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return Positioned(
      left: -(AppGrid.cardPadding + _size) / 2,
      top: (line - _size) / 2,
      child: Semantics(
        label: 'New',
        child: Container(
          width: _size,
          height: _size,
          decoration: BoxDecoration(
            color: context.colors.mark,
            shape: BoxShape.circle,
          ),
        ),
      ),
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
    color: context.colors.line,
  );
}
