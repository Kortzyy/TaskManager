import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../widgets/glow_card.dart';
import '../widgets/task_check.dart';

// The Home tab: what to do next, and how the whole list is going.
// context.watch() rebuilds it whenever a task is added, finished, or deleted.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.onOpenTasks,
    required this.onOpenCalendar,
  });

  final ValueChanged<TaskFilter> onOpenTasks;
  final VoidCallback onOpenCalendar;

  static String _greeting(int hour) => switch (hour) {
        < 12 => 'Good morning',
        < 18 => 'Good afternoon',
        _ => 'Good evening',
      };

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final now = DateTime.now();
    final pending = provider.count(TaskFilter.toDo);

    Widget tile(TaskFilter filter, double height, {bool alert = false}) =>
        _StatTile(
          count: provider.count(filter),
          label: filter.label,
          minHeight: height,
          alert: alert,
          onTap: () => onOpenTasks(filter),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      children: [
        Text(
          longDate(now),
          style: const TextStyle(
            color: AppColors.primaryLight,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _greeting(now.hour),
          style: const TextStyle(
            fontSize: 34,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          switch (pending) {
            0 => 'Nothing is pending',
            1 => '1 task is pending',
            _ => '$pending tasks are pending',
          },
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 26),
        _NextUpCard(task: provider.nextUp, now: now),
        const SizedBox(height: 28),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Overview',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
            ),
            IconButton.filled(
              tooltip: 'Open calendar',
              onPressed: onOpenCalendar,
              iconSize: 20,
              icon: const Icon(Icons.calendar_today_rounded),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [
                  tile(TaskFilter.done, 164),
                  const SizedBox(height: 14),
                  tile(TaskFilter.dueToday, 128),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                children: [
                  tile(TaskFilter.overdue, 128, alert: true),
                  const SizedBox(height: 14),
                  tile(TaskFilter.toDo, 164),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _NextUpCard extends StatelessWidget {
  const _NextUpCard({required this.task, required this.now});

  final Task? task;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final task = this.task;
    final overdue = task?.isOverdue(now) ?? false;

    return GlowCard(
      glowCenter: Alignment.centerRight,
      glowStrength: 0.62,
      glowRadius: 2,
      padding: const EdgeInsets.fromLTRB(20, 18, 10, 18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task == null ? 'All clear' : 'Next up',
                  style: const TextStyle(
                    color: Color(0xFFB5B1FF),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  task?.title ?? 'Tap + to add a task',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 21,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (task != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${overdue ? 'Overdue: ' : ''}${dueLabel(context, task, now)}',
                    style: TextStyle(
                      color: overdue ? AppColors.danger : AppColors.textMuted,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (task != null)
            TaskCheck(
              title: task.title,
              isDone: false,
              onAccent: true,
              onTap: () => context.read<TaskProvider>().toggleDone(task.id),
            ),
        ],
      ),
    );
  }
}

// A count that opens the matching list when tapped.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.count,
    required this.label,
    required this.minHeight,
    required this.alert,
    required this.onTap,
  });

  final int count;
  final String label;
  final double minHeight;
  final bool alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: GlowCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: minHeight - 24,
            minWidth: double.infinity,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$count',
                style: TextStyle(
                  color: alert && count > 0 ? AppColors.danger : AppColors.text,
                  fontSize: 34,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
