import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'strike_text.dart';
import 'task_check.dart';

// The checklist of a task. Tap a line to tick it off.
class TaskSteps extends StatelessWidget {
  const TaskSteps({
    super.key,
    required this.task,
    this.left = AppGrid.cardPadding,
    this.textScaler,
  });

  final Task task;

  // The empty space in front of the lines. A tap there counts too, because the
  // circles are small.
  final double left;
  final TextScaler? textScaler;

  static TextStyle styleOf(AppText text) =>
      text.title.copyWith(fontSize: 16, fontWeight: FontWeight.w500);

  // How high the list is when its lines are this wide, circles included.
  static double heightOf(
    List<TaskStep> steps, {
    required TextStyle style,
    required TextScaler scaler,
    required double width,
  }) {
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    );
    var height = 0.0;
    for (final step in steps) {
      painter
        ..text = TextSpan(text: step.text, style: style)
        ..layout(maxWidth: width - CheckCircle.small - _StepLine.gap);
      height +=
          math.max(CheckCircle.small, painter.height) + _StepLine.space * 2;
    }
    painter.dispose();
    return height;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<TaskProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, step) in task.steps.indexed)
          _StepLine(
            step: step,
            left: left,
            scaler: textScaler ?? MediaQuery.textScalerOf(context),
            // What is left of a finished task stays as it was.
            onTap: task.isDone
                ? null
                : () {
                    Haptics.tick();
                    provider.toggleStep(task.id, i);
                  },
          ),
      ],
    );
  }
}

class _StepLine extends StatefulWidget {
  const _StepLine({
    required this.step,
    required this.left,
    required this.scaler,
    required this.onTap,
  });

  // Between the circle and the words, and above and below them.
  static const gap = 12.0;
  static const space = 9.0;

  final TaskStep step;
  final double left;
  final TextScaler scaler;
  final VoidCallback? onTap;

  @override
  State<_StepLine> createState() => _StepLineState();
}

class _StepLineState extends State<_StepLine>
    with SingleTickerProviderStateMixin {
  late final _line = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: _end,
  );
  late final _strike = Strike(line: _line, held: kAlwaysDismissedAnimation);

  double get _end => widget.step.isDone ? 1 : 0;

  @override
  void didUpdateWidget(_StepLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.step.isDone != oldWidget.step.isDone) {
      _line.animateTo(_end, curve: Curves.easeInOut);
    }
  }

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = TaskSteps.styleOf(context.text);
    // The circle is in the middle of the first line.
    final line = math.max(
      CheckCircle.small,
      widget.scaler.scale(style.fontSize!) * style.height!,
    );
    return Semantics(
      container: true,
      checked: widget.step.isDone,
      child: InkWell(
        onTap: widget.onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            widget.left,
            _StepLine.space,
            AppGrid.cardPadding,
            _StepLine.space,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: line,
                child: Center(
                  child: CheckCircle(_strike, size: CheckCircle.small),
                ),
              ),
              const SizedBox(width: _StepLine.gap),
              Expanded(
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: CheckCircle.small,
                  ),
                  alignment: Alignment.centerLeft,
                  child: StrikeText(
                    widget.step.text,
                    strike: _strike,
                    style: style,
                    textScaler: widget.scaler,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
