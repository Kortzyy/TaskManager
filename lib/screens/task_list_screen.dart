import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../widgets/page_column.dart';
import '../widgets/task_row.dart';

// The All tab: every task, in groups.
// context.watch() listens to TaskProvider so the list rebuilds
// automatically whenever a task is added, finished, or deleted.
class TaskListScreen extends StatelessWidget {
  const TaskListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final now = DateTime.now();

    return SafeArea(
      left: false,
      right: false,
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.only(top: 20, bottom: 24),
        children: [
          PageColumn(child: Text('All tasks', style: AppText.display(52))),
          if (provider.tasks.isEmpty)
            const PageColumn(
              child: Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text(
                  'Your list is empty. Tap + to write down the first thing.',
                  style: AppText.title,
                ),
              ),
            ),
          for (final group in TaskGroup.values)
            ..._group(context, group, provider.inGroup(group, now), now),
        ],
      ),
    );
  }

  List<Widget> _group(
    BuildContext context,
    TaskGroup group,
    List<Task> tasks,
    DateTime now,
  ) {
    if (tasks.isEmpty) return const [];
    return [
      PageColumn(
        child: Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Semantics(
            header: true,
            child: Text(
              group.label,
              style: AppText.heading.copyWith(
                fontSize: 16,
                color: group == TaskGroup.overdue
                    ? AppColors.danger
                    : AppColors.primaryLight,
              ),
            ),
          ),
        ),
      ),
      for (final task in tasks) ...[
        const ColumnLine(),
        TaskRow(
          key: ValueKey(task.id),
          task: task,
          // The heading already says when these are due, so only the time is
          // left to add.
          caption: switch (group) {
            TaskGroup.today => task.time?.format(context) ?? 'Any time',
            TaskGroup.noDate || TaskGroup.done => null,
            _ => dueLabel(context, task, now),
          },
          isOverdue: group == TaskGroup.overdue,
          showDelete: true,
        ),
      ],
    ];
  }
}
