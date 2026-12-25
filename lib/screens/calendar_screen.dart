import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../widgets/empty_state.dart';
import '../widgets/task_card.dart';

// The Calendar tab: a month grid, and a timeline of the selected day.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.selectedDay,
    required this.onDaySelected,
  });

  final DateTime selectedDay;
  final ValueChanged<DateTime> onDaySelected;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _month =
      DateTime(widget.selectedDay.year, widget.selectedDay.month);

  void _changeMonth(int by) =>
      setState(() => _month = DateTime(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final now = DateTime.now();
    final dayTasks = provider.onDay(widget.selectedDay);
    final busyDays = {
      for (final task in provider.tasks)
        if (task.date != null && !task.isDone) DateUtils.dateOnly(task.date!),
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      children: [
        _MonthHeader(month: _month, now: now, onChange: _changeMonth),
        const SizedBox(height: 14),
        _MonthGrid(
          month: _month,
          today: now,
          selectedDay: widget.selectedDay,
          busyDays: busyDays,
          onSelected: widget.onDaySelected,
        ),
        const SizedBox(height: 22),
        Text(
          relativeDay(widget.selectedDay, now),
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        if (dayTasks.isEmpty)
          const EmptyState(
            icon: Icons.event_available_rounded,
            title: 'Nothing planned',
            message: 'Tap + to add a task on this day.',
          )
        else
          ..._timeline(context, dayTasks, now),
      ],
    );
  }

  // Task rows in time order. On today's timeline a line marks the current
  // time, and the next timed task is filled with violet.
  List<Widget> _timeline(BuildContext context, List<Task> tasks, DateTime now) {
    final isToday = DateUtils.isSameDay(widget.selectedDay, now);
    bool isAhead(Task task) => task.time != null && !task.deadline!.isBefore(now);

    final firstAhead = tasks.indexWhere(isAhead);
    final nowIndex = firstAhead == -1 ? tasks.length : firstAhead;
    final highlight =
        isToday ? tasks.indexWhere((t) => isAhead(t) && !t.isDone) : -1;

    return [
      for (final (i, task) in tasks.indexed) ...[
        if (isToday && i == nowIndex) _NowLine(now: now),
        _TimelineRow(
          key: ValueKey(task.id),
          task: task,
          now: now,
          highlighted: i == highlight,
        ),
      ],
      if (isToday && nowIndex == tasks.length) _NowLine(now: now),
    ];
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.now,
    required this.onChange,
  });

  final DateTime month;
  final DateTime now;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    final previous = DateTime(month.year, month.month - 1);
    final next = DateTime(month.year, month.month + 1);
    final style = TextButton.styleFrom(
      foregroundColor: AppColors.textMuted,
      minimumSize: const Size(72, 48),
      textStyle: const TextStyle(
        fontFamily: 'Urbanist',
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    );

    return Row(
      children: [
        TextButton.icon(
          style: style,
          onPressed: () => onChange(-1),
          icon: const Icon(Icons.arrow_back_rounded, size: 18),
          label: Text(shortMonth(previous)),
        ),
        Expanded(
          child: Text(
            '${monthNames[month.month - 1]}'
            '${month.year == now.year ? '' : ' ${month.year}'}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
          ),
        ),
        TextButton.icon(
          style: style,
          onPressed: () => onChange(1),
          iconAlignment: IconAlignment.end,
          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
          label: Text(shortMonth(next)),
        ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.selectedDay,
    required this.busyDays,
    required this.onSelected,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selectedDay;
  final Set<DateTime> busyDays;
  final ValueChanged<DateTime> onSelected;

  static const _headings = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];

  @override
  Widget build(BuildContext context) {
    // DateTime counts Monday as 1 and Sunday as 7. The grid starts on Sunday.
    final leading = month.weekday % 7;
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final weeks = ((leading + days) / 7).ceil();

    return Column(
      children: [
        Row(
          children: [
            for (final heading in _headings)
              Expanded(
                child: ExcludeSemantics(
                  child: Text(
                    heading,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var week = 0; week < weeks; week++)
          Row(
            children: [
              for (var weekday = 0; weekday < 7; weekday++)
                Expanded(child: _day(week * 7 + weekday - leading + 1, days)),
            ],
          ),
      ],
    );
  }

  Widget _day(int day, int daysInMonth) {
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 44);
    final date = DateTime(month.year, month.month, day);
    final busy = busyDays.contains(date);
    final selected = DateUtils.isSameDay(date, selectedDay);
    final isToday = DateUtils.isSameDay(date, today);

    return Semantics(
      button: true,
      selected: selected,
      label: '${longDate(date)}${busy ? ', has tasks' : ''}',
      excludeSemantics: true,
      onTap: () => onSelected(date),
      child: InkResponse(
        onTap: () => onSelected(date),
        radius: 22,
        child: SizedBox(
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withValues(alpha: selected ? 1 : 0),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    '$day',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: isToday && !selected
                          ? AppColors.primaryLight
                          : AppColors.text,
                      fontSize: 15.5,
                      fontWeight: selected || isToday
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                  if (busy)
                    Positioned(
                      bottom: 4,
                      child: Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              selected ? Colors.white : AppColors.primaryLight,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _timeColumnWidth = 74.0;

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    super.key,
    required this.task,
    required this.now,
    required this.highlighted,
  });

  final Task task;
  final DateTime now;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          SizedBox(
            width: _timeColumnWidth,
            child: Text(
              task.time?.format(context) ?? 'Any time',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: TaskCard(
              task: task,
              highlighted: highlighted,
              subtitle: task.isDone
                  ? 'Done'
                  : task.isOverdue(now)
                      ? 'Overdue'
                      : highlighted
                          ? 'Coming up'
                          : 'To do',
            ),
          ),
        ],
      ),
    );
  }
}

class _NowLine extends StatelessWidget {
  const _NowLine({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          SizedBox(
            width: _timeColumnWidth,
            child: Text(
              TimeOfDay.fromDateTime(now).format(context),
              semanticsLabel:
                  'Now, ${TimeOfDay.fromDateTime(now).format(context)}',
              style: const TextStyle(
                color: AppColors.primaryLight,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary,
              border: Border.all(color: Colors.white, width: 3),
            ),
          ),
          Expanded(
            child: Container(height: 1.5, color: AppColors.primary),
          ),
        ],
      ),
    );
  }
}
