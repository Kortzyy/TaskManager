import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/task_card.dart';

// Displays the live task list.
// context.watch() listens to TaskProvider so the list rebuilds
// automatically whenever a task is added, finished, or deleted.
class TaskListScreen extends StatelessWidget {
  const TaskListScreen({
    super.key,
    required this.filter,
    required this.onFilterChanged,
  });

  final TaskFilter filter;
  final ValueChanged<TaskFilter> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final tasks = provider.where(filter);

    return CustomScrollView(
      slivers: [
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 28, 20, 18),
          sliver: SliverToBoxAdapter(
            child: Text(
              'My tasks',
              style: TextStyle(
                fontSize: 34,
                height: 1.15,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                for (final option in TaskFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _FilterChip(
                      label: option.label,
                      count: provider.count(option),
                      selected: option == filter,
                      onTap: () => onFilterChanged(option),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (tasks.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: _emptyState(provider.tasks.isEmpty)),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            sliver: SliverList.separated(
              itemCount: tasks.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) => TaskCard(
                key: ValueKey(tasks[index].id),
                task: tasks[index],
              ),
            ),
          ),
      ],
    );
  }

  Widget _emptyState(bool noTasksAtAll) {
    if (noTasksAtAll) {
      return const EmptyState(
        icon: Icons.inbox_rounded,
        title: 'No tasks yet',
        message: 'Tap + to add your first task.',
      );
    }
    return EmptyState(
      icon: Icons.filter_list_rounded,
      title: switch (filter) {
        TaskFilter.done => 'Nothing finished yet',
        TaskFilter.overdue => 'Nothing is overdue',
        TaskFilter.dueToday => 'Nothing else is due today',
        TaskFilter.toDo || TaskFilter.all => 'Everything is done',
      },
      message: 'Choose All to see your other tasks.',
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.primary : AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Text(
              '$label  $count',
              style: TextStyle(
                color: selected ? Colors.white : AppColors.textMuted,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
