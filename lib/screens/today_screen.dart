import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../widgets/cross_out_text.dart';
import '../widgets/page_column.dart';
import '../widgets/ruled_sheet.dart';
import '../widgets/smooth_height.dart';
import '../widgets/task_actions.dart';
import '../widgets/task_row.dart';

// The Today tab: the one task to do next, and what comes after it.
// context.watch() rebuilds it whenever a task is added, finished, or deleted.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.onAdd, required this.onSeeAll});

  final VoidCallback onAdd;
  final VoidCallback onSeeAll;

  static const _shownAfterNext = 4;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final now = DateTime.now();
    final pending = provider.pending;
    final after = pending.skip(1).toList();

    // The violet of the sheet continues behind the status bar.
    return ColoredBox(
      color: AppColors.primary,
      child: SafeArea(
        left: false,
        right: false,
        bottom: false,
        child: Material(
          color: AppColors.background,
          child: ListView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              _NextSheet(
                next: pending.firstOrNull,
                today: provider.onDay(now),
                hasTasks: provider.tasks.isNotEmpty,
                now: now,
                onAdd: onAdd,
              ),
              if (pending.isNotEmpty) ...[
                _AfterHeading(
                  title: after.isEmpty ? 'Nothing after this' : 'After this',
                  onSeeAll: after.length > _shownAfterNext ? onSeeAll : null,
                ),
                for (final task in after.take(_shownAfterNext)) ...[
                  const ColumnLine(),
                  TaskRow(
                    key: ValueKey(task.id),
                    task: task,
                    caption: dueLabel(context, task, now),
                    isOverdue: task.isOverdue(now),
                    offerUndo: true,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AfterHeading extends StatelessWidget {
  const _AfterHeading({required this.title, required this.onSeeAll});

  final String title;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return PageColumn(
      // The button has 12 of padding of its own.
      end: AppGrid.margin - 12,
      child: Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppGrid.touchTarget),
          child: Row(
            children: [
              Expanded(child: Text(title, style: AppText.heading)),
              if (onSeeAll != null)
                TextButton(
                  onPressed: onSeeAll,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    textStyle: AppText.title.copyWith(
                      fontFamily: 'Bricolage Grotesque',
                      fontSize: 16,
                    ),
                  ),
                  child: const Text('See all'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// The violet sheet with the next task written on it in large type.
class _NextSheet extends StatelessWidget {
  const _NextSheet({
    required this.next,
    required this.today,
    required this.hasTasks,
    required this.now,
    required this.onAdd,
  });

  final Task? next;
  final List<Task> today;
  final bool hasTasks;
  final DateTime now;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final next = this.next;
    final (title, caption) = next != null
        ? (next.title, dueLabel(context, next, now))
        : hasTasks
            ? ('All done', 'Nothing is waiting for you')
            : ('Nothing yet', 'Add the first thing on your mind');

    return LayoutBuilder(
      builder: (context, constraints) {
        final column = math.min(constraints.maxWidth, AppGrid.columnWidth) -
            AppGrid.margin * 2;
        // The type is large already, so it follows the text size setting only
        // up to a point.
        final scaler =
            MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
        final fit = _TitleFit.of(title, width: column, scaler: scaler);

        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: SmoothHeight(
            child: RuledSheet(
              pitch: fit.pitch,
              children: [
                _DayRow(
                  pitch: fit.pitch,
                  label: '${weekday(now)}, ${shortDate(now, now)}',
                  done: today.where((task) => task.isDone).length,
                  total: today.length,
                ),
                SizedBox(height: fit.pitch),
                if (next == null)
                  _SheetBody(
                    fit: fit,
                    title: title,
                    caption: caption,
                    button: 'Add a task',
                    icon: Icons.add_rounded,
                    onPressed: onAdd,
                  )
                else
                  FinishTask(
                    key: ValueKey(next.id),
                    task: next,
                    offerUndo: true,
                    builder: (context, crossedOut, toggle) => _SheetBody(
                      fit: fit,
                      title: title,
                      crossedOut: crossedOut,
                      caption: caption,
                      button: 'Mark as done',
                      icon: Icons.check_rounded,
                      onPressed: toggle,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SheetBody extends StatelessWidget {
  const _SheetBody({
    required this.fit,
    required this.title,
    this.crossedOut = false,
    required this.caption,
    required this.button,
    required this.icon,
    required this.onPressed,
  });

  final _TitleFit fit;
  final String title;
  final bool crossedOut;
  final String caption;
  final String button;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CrossOutText(
          title,
          crossedOut: crossedOut,
          maxLines: fit.maxLines,
          style: fit.style,
          crossedOutColor: AppColors.indigo,
          lineColor: AppColors.indigo,
        ),
        SheetRow(
          pitch: fit.pitch,
          child: Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.heading,
          ),
        ),
        SheetButton(
          pitch: fit.pitch,
          label: button,
          icon: icon,
          onPressed: onPressed,
        ),
      ],
    );
  }
}

// The size at which a title is written on the sheet: as large as possible, but
// without splitting a word or running over too many lines.
class _TitleFit {
  const _TitleFit(this.style, this.pitch, this.maxLines);

  factory _TitleFit.of(
    String title, {
    required double width,
    required TextScaler scaler,
  }) {
    late _TitleFit fit;
    for (final (size, maxLines) in const [(58.0, 3), (46.0, 4), (36.0, 5)]) {
      final fontSize = scaler.scale(size);
      final pitch = math.max(AppGrid.touchTarget, fontSize * 1.035);
      final style = AppText.display(size, height: pitch / fontSize);
      final painter = TextPainter(
        text: TextSpan(text: title, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: maxLines,
      )..layout(maxWidth: width);
      final fits =
          !painter.didExceedMaxLines && painter.minIntrinsicWidth <= width;
      painter.dispose();
      fit = _TitleFit(style, pitch, maxLines);
      if (fits) break;
    }
    return fit;
  }

  final TextStyle style;
  final double pitch;
  final int maxLines;
}

// The date, and how far along today's tasks are. The first rule of the sheet is
// the progress bar, with one piece for each task.
class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.pitch,
    required this.label,
    required this.done,
    required this.total,
  });

  final double pitch;
  final String label;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SheetRow(
          pitch: pitch,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.heading,
                ),
              ),
              if (total > 0)
                Text('$done of $total done', style: AppText.heading),
            ],
          ),
        ),
        if (total > 0)
          Positioned(
            top: RuledSheet.ruleIn(pitch),
            left: 0,
            right: 0,
            height: 5,
            child: Row(
              // With many tasks the gaps shrink, to leave room for the pieces.
              spacing: math.min(5, 60 / total),
              children: [
                for (var i = 0; i < total; i++)
                  Expanded(
                    child: Container(
                      color: i < done
                          ? Colors.white
                          : Color.lerp(AppColors.primary, Colors.white, 0.3),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
