import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../utils/haptics.dart';
import 'animated_rows.dart';
import 'slide_in.dart';
import 'spring.dart';
import 'surface.dart';
import 'task_row.dart';

// The days of a week, with a sheet below them for the day that is open. The
// sheet has a tab that reaches up around that day, and slides along when you
// open another one. Every block above a date is a task.
class DaySheet extends StatefulWidget {
  const DaySheet({
    super.key,
    required this.start,
    required this.selectedDay,
    required this.now,
    required this.tasksOn,
    required this.onDaySelected,
    required this.bottomSpace,
  });

  final DateTime start;
  final DateTime selectedDay;
  final DateTime now;
  final List<Task> Function(DateTime day) tasksOn;
  final ValueChanged<DateTime> onDaySelected;

  // Room for the bar that lies on top of the sheet.
  final double bottomSpace;

  @override
  State<DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<DaySheet> {
  static const _tabHeight = 178.0;

  int get _index => daysBetween(widget.start, widget.selectedDay);

  void _open(int index) {
    if (index == _index) return;
    Haptics.tick();
    widget.onDaySelected(addDays(widget.start, index));
  }

  // Sliding a finger over the days opens them one after the other.
  void _slide(DragUpdateDetails drag, double width) =>
      _open((drag.localPosition.dx / width * 7).floor().clamp(0, 6));

  @override
  Widget build(BuildContext context) {
    return Spring(
      value: _index.toDouble(),
      bounce: 0.1,
      duration: const Duration(milliseconds: 360),
      builder: (context, tab) => CustomPaint(
        painter: _SheetPainter(
          tab: tab,
          tabHeight: _tabHeight,
          style: context.surfaces.sheet,
        ),
        child: _content(context),
      ),
    );
  }

  Widget _content(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: _tabHeight,
            child: GestureDetector(
              excludeFromSemantics: true,
              onHorizontalDragUpdate: (drag) =>
                  _slide(drag, context.size!.width),
              child: SlideIn(
                page: widget.start,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: _Day(
                          day: addDays(widget.start, i),
                          now: widget.now,
                          tasks: widget.tasksOn(addDays(widget.start, i)),
                          isOpen: i == _index,
                          onTap: () => _open(i),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SlideIn(
            page: widget.selectedDay,
            child: _OpenDay(
              day: widget.selectedDay,
              now: widget.now,
              tasks: widget.tasksOn(widget.selectedDay),
            ),
          ),
          SizedBox(height: widget.bottomSpace),
        ],
      ),
    );
  }
}

// The outline of the sheet with its tab, whose corners flow into the sheet.
class _SheetPainter extends CustomPainter {
  const _SheetPainter({
    required this.tab,
    required this.tabHeight,
    required this.style,
  });

  // The day the tab is at. Halfway between two days while it slides.
  final double tab;
  final double tabHeight;
  final SurfaceStyle style;

  static const _corner = 28.0;
  static const _tabCorner = 20.0;
  static const _flow = 16.0;

  @override
  void paint(Canvas canvas, Size size) {
    final day = size.width / 7;
    final left = (tab * day).clamp(0.0, size.width - day);
    final right = left + day;
    final outline = _outline(size, left, right);
    final box = Offset.zero & size;

    for (final shadow in style.shadows) {
      canvas.drawPath(outline.shift(shadow.offset), shadow.toPaint());
    }
    canvas
      ..drawPath(outline, Paint()..shader = style.fill.createShader(box))
      ..drawPath(outline, rimPaint(box, style));
  }

  Path _outline(Size size, double left, double right) {
    // Close to the sides there is less room for the corners, and at the very
    // edge the tab and the sheet share one straight side.
    final before = math.min(1.0, left / (_corner + _flow));
    final after = math.min(1.0, (size.width - right) / (_corner + _flow));
    const tabCorner = Radius.circular(_tabCorner);

    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, tabHeight + _corner * before);
    if (before > 0) {
      path
        ..arcToPoint(
          Offset(_corner * before, tabHeight),
          radius: Radius.circular(_corner * before),
        )
        ..lineTo(left - _flow * before, tabHeight)
        ..arcToPoint(
          Offset(left, tabHeight - _flow * before),
          radius: Radius.circular(_flow * before),
          clockwise: false,
        );
    }
    path
      ..lineTo(left, _tabCorner)
      ..arcToPoint(Offset(left + _tabCorner, 0), radius: tabCorner)
      ..lineTo(right - _tabCorner, 0)
      ..arcToPoint(Offset(right, _tabCorner), radius: tabCorner);
    if (after > 0) {
      path
        ..lineTo(right, tabHeight - _flow * after)
        ..arcToPoint(
          Offset(right + _flow * after, tabHeight),
          radius: Radius.circular(_flow * after),
          clockwise: false,
        )
        ..lineTo(size.width - _corner * after, tabHeight)
        ..arcToPoint(
          Offset(size.width, tabHeight + _corner * after),
          radius: Radius.circular(_corner * after),
        );
    }
    return path
      ..lineTo(size.width, size.height)
      ..close();
  }

  @override
  bool shouldRepaint(_SheetPainter oldDelegate) =>
      tab != oldDelegate.tab || style != oldDelegate.style;
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.now,
    required this.tasks,
    required this.isOpen,
    required this.onTap,
  });

  final DateTime day;
  final DateTime now;
  final List<Task> tasks;
  final bool isOpen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fromToday = daysBetween(now, day);
    final isPast = fromToday < 0;
    final colors = context.colors;
    final text = context.text;
    final count = switch (tasks.length) {
      0 => 'no tasks',
      1 => '1 task',
      final n => '$n tasks',
    };

    return Semantics(
      container: true,
      button: true,
      selected: isOpen,
      label: '${weekday(day)}, ${shortDate(day, now)}, $count',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 12),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15,
            child: Column(
              children: [
                Expanded(
                  child: _Blocks(day: day, tasks: tasks, now: now),
                ),
                const SizedBox(height: 10),
                Text(
                  '${day.day}',
                  style: text
                      .display(23)
                      .copyWith(
                        color: fromToday == 0 && !isOpen
                            ? colors.accentText
                            : isPast && !isOpen
                            ? colors.textFaint
                            : null,
                      ),
                ),
                const SizedBox(height: 3),
                Text(
                  shortWeekday(day),
                  style: text.label.copyWith(
                    color: isOpen ? colors.text : colors.textFaint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// One block for each task, piled up from the bottom. Finished tasks are filled
// in, and they lie below the others.
class _Blocks extends StatelessWidget {
  const _Blocks({required this.day, required this.tasks, required this.now});

  final DateTime day;
  final List<Task> tasks;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final done = tasks.where((task) => task.isDone).length;
    final overdue = tasks.where((task) => task.isOverdue(now)).length;
    final colors = context.colors;
    // Every week piles up its own blocks, a little later for each day.
    return TweenAnimationBuilder<double>(
      key: ValueKey(day),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + day.weekday * 45),
      curve: Curves.easeOutCubic,
      builder: (context, risen, _) => CustomPaint(
        size: Size.infinite,
        painter: _BlocksPainter(
          count: tasks.length,
          done: done,
          overdue: overdue,
          risen: risen,
          colors: colors,
        ),
      ),
    );
  }
}

class _BlocksPainter extends CustomPainter {
  const _BlocksPainter({
    required this.count,
    required this.done,
    required this.overdue,
    required this.risen,
    required this.colors,
  });

  static const _mostBlocks = 12;

  final int count;
  final int done;
  final int overdue;
  final double risen;
  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final width = math.min(30.0, size.width - 12);
    final left = (size.width - width) / 2;

    if (count == 0) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          size.width / 2 - 5,
          size.height - 4,
          size.width / 2 + 5,
          size.height,
          const Radius.circular(2),
        ),
        Paint()..color = colors.text.withValues(alpha: 0.14),
      );
      return;
    }

    // Blocks get thinner when there are many, and past a point each one stands
    // for more than one task.
    final shown = math.min(count, _mostBlocks);
    final pitch = math.min(19.0, size.height / shown);
    final height = pitch * 0.74;
    final radius = Radius.circular(math.min(5, height / 2));
    final doneBlocks = (done * shown / count).floor();
    final overdueBlocks = (overdue * shown / count).ceil();

    for (var i = 0; i < shown; i++) {
      final bottom = size.height - i * pitch * risen;
      final block = RRect.fromLTRBR(
        left,
        bottom - height,
        left + width,
        bottom,
        radius,
      );
      if (i < doneBlocks) {
        canvas.drawRRect(block, Paint()..color = colors.mark);
        continue;
      }
      final color = i < doneBlocks + overdueBlocks
          ? colors.danger
          : colors.mark;
      canvas
        ..drawRRect(block, Paint()..color = color.withValues(alpha: 0.16))
        ..drawRRect(
          block.deflate(0.75),
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
    }
  }

  @override
  bool shouldRepaint(_BlocksPainter oldDelegate) =>
      count != oldDelegate.count ||
      done != oldDelegate.done ||
      overdue != oldDelegate.overdue ||
      risen != oldDelegate.risen ||
      colors != oldDelegate.colors;
}

// The tasks of the open day.
class _OpenDay extends StatelessWidget {
  const _OpenDay({required this.day, required this.now, required this.tasks});

  final DateTime day;
  final DateTime now;
  final List<Task> tasks;

  @override
  Widget build(BuildContext context) {
    final done = tasks.where((task) => task.isDone).length;
    final title = switch (daysBetween(now, day)) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      _ => weekday(day),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppGrid.cardPadding,
            22,
            AppGrid.cardPadding,
            16,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: context.text.heading),
                ),
              ),
              if (tasks.isNotEmpty)
                Text(
                  '$done of ${tasks.length} done',
                  style: context.text.caption,
                ),
            ],
          ),
        ),
        if (tasks.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppGrid.cardPadding,
            ),
            child: Text(
              'Nothing planned. Tap + to add a task on this day.',
              style: context.text.title.copyWith(
                fontWeight: FontWeight.w500,
                color: context.colors.textMuted,
              ),
            ),
          ),
        AnimatedRows(
          // Another day starts afresh instead of moving rows around.
          key: ValueKey(day),
          rows: [
            for (final task in tasks)
              TaskRow(
                key: ValueKey(task.id),
                task: task,
                caption: task.time?.format(context) ?? 'Any time',
                isOverdue: task.isOverdue(now),
              ),
          ],
        ),
      ],
    );
  }
}
