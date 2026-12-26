import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../widgets/cross_out_text.dart';
import '../widgets/page_column.dart';
import '../widgets/smooth_height.dart';
import '../widgets/task_actions.dart';
import '../widgets/task_check.dart';

// The Week tab: seven lines, one for each day. The selected day opens up to
// show its tasks.
class WeekScreen extends StatelessWidget {
  const WeekScreen({
    super.key,
    required this.selectedDay,
    required this.onDaySelected,
  });

  final DateTime selectedDay;
  final ValueChanged<DateTime> onDaySelected;

  Future<void> _pickDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDay,
      firstDate: DateTime(selectedDay.year - 5),
      lastDate: DateTime(selectedDay.year + 5, 12, 31),
    );
    if (picked != null) onDaySelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final now = DateTime.now();
    final firstWeekday =
        MaterialLocalizations.of(context).firstDayOfWeekIndex;
    final start = startOfWeek(selectedDay, firstWeekday);
    final thisWeek = startOfWeek(now, firstWeekday);

    return SafeArea(
      left: false,
      right: false,
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.only(top: 20, bottom: 24),
        children: [
          _WeekHeader(
            title: weekTitle(start, thisWeek),
            range: weekRange(start, now),
            onPrevious: () => onDaySelected(addDays(selectedDay, -7)),
            onNext: () => onDaySelected(addDays(selectedDay, 7)),
            onPickDate: () => _pickDate(context),
            onToday: DateUtils.isSameDay(start, thisWeek)
                ? null
                : () => onDaySelected(DateUtils.dateOnly(now)),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < 7; i++)
            _Day(
              day: addDays(start, i),
              now: now,
              tasks: provider.onDay(addDays(start, i)),
              isOpen: DateUtils.isSameDay(addDays(start, i), selectedDay),
              onOpen: () => onDaySelected(addDays(start, i)),
            ),
        ],
      ),
    );
  }
}

class _WeekHeader extends StatelessWidget {
  const _WeekHeader({
    required this.title,
    required this.range,
    required this.onPrevious,
    required this.onNext,
    required this.onPickDate,
    required this.onToday,
  });

  final String title;
  final String range;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onPickDate;
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    final buttonText = AppText.title.copyWith(
      fontFamily: 'Bricolage Grotesque',
      fontSize: 16,
    );

    return Column(
      children: [
        PageColumn(
          // The arrow has 12 of padding of its own, and 4 inside the icon.
          end: AppGrid.margin - 16,
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(title, style: AppText.display(52)),
                ),
              ),
              IconButton(
                tooltip: 'Previous week',
                onPressed: onPrevious,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              IconButton(
                tooltip: 'Next week',
                onPressed: onNext,
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ],
          ),
        ),
        PageColumn(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: TextButton.icon(
                  onPressed: onPickDate,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, AppGrid.touchTarget),
                    foregroundColor: AppColors.textMuted,
                    textStyle: buttonText,
                  ),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.expand_more_rounded, size: 20),
                  label: FittedBox(fit: BoxFit.scaleDown, child: Text(range)),
                ),
              ),
              if (onToday != null)
                TextButton(
                  onPressed: onToday,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize:
                        const Size(AppGrid.touchTarget, AppGrid.touchTarget),
                    alignment: Alignment.centerRight,
                    textStyle: buttonText,
                  ),
                  child: const Text('Today'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// Dates and times share the first column, and tasks share the second.
const _dateColumn = 102.0;

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.now,
    required this.tasks,
    required this.isOpen,
    required this.onOpen,
  });

  final DateTime day;
  final DateTime now;
  final List<Task> tasks;
  final bool isOpen;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: SmoothHeight.duration,
      curve: SmoothHeight.curve,
      decoration: BoxDecoration(
        gradient: isOpen
            ? const LinearGradient(colors: [AppColors.glow, AppColors.indigo])
            : null,
        border: Border(
          top: BorderSide(
            color: isOpen ? AppColors.primaryLight : AppColors.line,
          ),
        ),
      ),
      child: SmoothHeight(
        child: Material(
          type: MaterialType.transparency,
          child: isOpen
              ? _OpenDay(day: day, now: now, tasks: tasks)
              : _ClosedDay(day: day, now: now, tasks: tasks, onOpen: onOpen),
        ),
      ),
    );
  }
}

class _ClosedDay extends StatelessWidget {
  const _ClosedDay({
    required this.day,
    required this.now,
    required this.tasks,
    required this.onOpen,
  });

  final DateTime day;
  final DateTime now;
  final List<Task> tasks;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isPast = daysBetween(now, day) < 0;
    final isToday = daysBetween(now, day) == 0;
    final pending = tasks.where((task) => !task.isDone).toList();
    final isOverdue = pending.any((task) => task.isOverdue(now));
    final faded = Colors.white.withValues(alpha: 0.5);

    final summary = pending.isNotEmpty
        ? pending.map((task) => task.title).join(', ')
        : tasks.isNotEmpty
            ? 'All done'
            : isPast
                ? ''
                : 'Free';

    return Semantics(
      button: true,
      label: '${weekday(day)}, ${shortDate(day, now)}. '
          '${summary.isEmpty ? 'No tasks' : summary}',
      excludeSemantics: true,
      onTap: onOpen,
      child: InkWell(
        onTap: onOpen,
        child: PageColumn(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Row(
              children: [
                _DateCell(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      SizedBox(
                        width: 38,
                        child: Text(
                          '${day.day}',
                          style: AppText.display(28).copyWith(
                            color: isToday
                                ? AppColors.primaryLight
                                : isPast
                                    ? faded
                                    : null,
                          ),
                        ),
                      ),
                      Text(
                        isToday ? 'Today' : shortWeekday(day),
                        style: AppText.caption.copyWith(fontSize: 15),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Text(
                    summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.title.copyWith(
                      fontSize: 17,
                      color: isOverdue
                          ? AppColors.danger
                          : pending.isEmpty
                              ? faded
                              : null,
                    ),
                  ),
                ),
                if (pending.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text('${pending.length}', style: AppText.heading),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OpenDay extends StatelessWidget {
  const _OpenDay({required this.day, required this.now, required this.tasks});

  final DateTime day;
  final DateTime now;
  final List<Task> tasks;

  @override
  Widget build(BuildContext context) {
    final isToday = daysBetween(now, day) == 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          PageColumn(
            child: Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 10),
              child: Semantics(
                header: true,
                label: '${weekday(day)}, ${shortDate(day, now)}',
                excludeSemantics: true,
                child: Row(
                  children: [
                    _DateCell(
                      child: Text(
                        '${day.day}',
                        style: AppText.display(52)
                            .copyWith(color: AppColors.primaryLight),
                      ),
                    ),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          isToday ? 'Today' : weekday(day),
                          style: AppText.display(52),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (tasks.isEmpty) ...[
            const _SheetLine(),
            const PageColumn(
              child: Padding(
                padding: EdgeInsets.fromLTRB(_dateColumn, 14, 0, 14),
                child: Text(
                  'Nothing planned. Tap + to add a task on this day.',
                  style: AppText.heading,
                ),
              ),
            ),
          ],
          for (final task in tasks) ...[
            const _SheetLine(),
            _DayTask(key: ValueKey(task.id), task: task),
          ],
        ],
      ),
    );
  }
}

class _DayTask extends StatelessWidget {
  const _DayTask({super.key, required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    return SwipeToDelete(
      task: task,
      child: FinishTask(
        task: task,
        builder: (context, crossedOut, toggle) => PageColumn(
          end: TaskCheck.rowEnd,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Row(
              children: [
                _DateCell(
                  child: Text(
                    task.time?.format(context) ?? 'Any time',
                    style: AppText.heading.copyWith(
                      color: crossedOut
                          ? AppColors.textDone
                          : AppColors.primaryLight,
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: CrossOutText(
                      task.title,
                      crossedOut: crossedOut,
                      style: AppText.heading,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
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

// The first column. It only follows the text size setting up to a point, so
// that there is always room left for the tasks.
class _DateCell extends StatelessWidget {
  const _DateCell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _dateColumn,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.1,
        child: child,
      ),
    );
  }
}

// A rule on the open day, from edge to edge.
class _SheetLine extends StatelessWidget {
  const _SheetLine();

  @override
  Widget build(BuildContext context) =>
      Container(height: 1, color: AppColors.rule);
}
