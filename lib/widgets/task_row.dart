import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';
import 'page_column.dart';
import 'strike_text.dart';
import 'task_actions.dart';
import 'task_buttons.dart';
import 'task_check.dart';
import 'task_steps.dart';

// A task in a list. The words are on the left, with the steps below them. The
// check is in the upper right, and the small buttons are in the lower right. Drag
// the row to the right to cross the task out, or to the left to delete it.
class TaskRow extends StatelessWidget {
  const TaskRow({
    super.key,
    required this.task,
    this.caption,
    this.isOverdue = false,
    this.isNew = false,
    this.hasLine = true,
    this.offerUndo = false,
  });

  final Task task;
  final String? caption;
  final bool isOverdue;

  // Puts a violet dot in front of it.
  final bool isNew;

  // Whether a line separates it from what is above it.
  final bool hasLine;
  final bool offerUndo;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (hasLine) const _RowLine(),
        TaskGestures(
          task: task,
          offerUndo: offerUndo,
          builder: (context, strike, toggle) => Stack(
            children: [
              // A screen reader reads the words of one task at a time.
              Semantics(container: true, child: _words(context, strike)),
              Positioned(
                right: AppGrid.cardPadding - TaskButtons.inset,
                bottom: 0,
                child: TaskButtons(task: task),
              ),
              Positioned(
                right: AppGrid.cardPadding - TaskCheck.inset,
                child: TaskCheck(
                  title: task.title,
                  isDone: task.isDone,
                  strike: strike,
                  onTap: toggle,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _words(BuildContext context, Strike strike) {
    final text = context.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          // The circle of the check, with the space above it.
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.only(
            left: AppGrid.cardPadding,
            top: 14,
            right: AppGrid.cardPadding + AppGrid.touchTarget,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  if (isNew) const _NewDot(),
                  StrikeText(task.title, strike: strike, style: text.title),
                ],
              ),
              if (task.note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3, bottom: 5),
                  child: Text(task.note, style: text.caption),
                ),
            ],
          ),
        ),
        TaskSteps(task: task),
        _Caption(
          caption ?? '',
          style: text.caption.copyWith(
            color: isOverdue ? context.colors.dangerText : null,
          ),
          buttons: TaskButtons.widthFor(task),
        ),
      ],
    );
  }
}

// The last line of a row, with room for the buttons on the right. A caption
// that needs more than two lines there goes above the buttons instead.
class _Caption extends StatelessWidget {
  const _Caption(this.caption, {required this.style, required this.buttons});

  final String caption;
  final TextStyle style;

  // How wide the buttons are.
  final double buttons;

  @override
  Widget build(BuildContext context) {
    final height = TaskButtons.buttonSize.height;
    final right = AppGrid.cardPadding - TaskButtons.inset + buttons;
    // Every row is as wide as the page allows. The Week tab measures its rows
    // before they get their place, so a LayoutBuilder can't be used here.
    final width = PageColumn.widthOf(context) - AppGrid.cardPadding - right;
    return Container(
      constraints: BoxConstraints(minHeight: height),
      alignment: Alignment.centerLeft,
      padding: _fits(context, width)
          ? EdgeInsets.fromLTRB(AppGrid.cardPadding, 4, right, 4)
          : EdgeInsets.fromLTRB(
              AppGrid.cardPadding,
              0,
              AppGrid.cardPadding,
              height,
            ),
      child: Text(caption, style: style),
    );
  }

  bool _fits(BuildContext context, double width) {
    final painter = TextPainter(
      text: TextSpan(
        text: caption,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 2,
    )..layout();
    final longestWord = painter.minIntrinsicWidth;
    painter.layout(maxWidth: math.max(0, width));
    final fits = !painter.didExceedMaxLines && longestWord <= width;
    painter.dispose();
    return fits;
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
