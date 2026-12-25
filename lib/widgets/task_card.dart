import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import 'task_check.dart';

// One task with its checkbox, due date, and delete button.
// Swiping left deletes too, and every delete can be undone.
class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    this.subtitle,
    this.highlighted = false,
  });

  final Task task;

  // Replaces the due date line, for places that already show the date.
  final String? subtitle;
  final bool highlighted;

  void _delete(BuildContext context) {
    final provider = context.read<TaskProvider>();
    final index = provider.deleteTask(task.id);
    if (index == -1) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          content: Text(
            'Deleted "${task.title}"',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => provider.restoreTask(index, task),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final overdue = task.isOverdue(now);
    final muted = highlighted
        ? Colors.white.withValues(alpha: 0.9)
        : AppColors.textMuted;

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _delete(context),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
      ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
        decoration: BoxDecoration(
          color: highlighted
              ? AppColors.primary
              : task.isDone
                  ? AppColors.cardMuted
                  : AppColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            TaskCheck(
              title: task.title,
              isDone: task.isDone,
              onAccent: highlighted,
              onTap: () => context.read<TaskProvider>().toggleDone(task.id),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: task.isDone ? AppColors.textMuted : AppColors.text,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w600,
                      decoration:
                          task.isDone ? TextDecoration.lineThrough : null,
                      decorationColor: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle ??
                        '${overdue ? 'Overdue: ' : ''}${dueLabel(context, task, now)}',
                    style: TextStyle(
                      color: overdue && !highlighted ? AppColors.danger : muted,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Delete "${task.title}"',
              onPressed: () => _delete(context),
              icon: Icon(Icons.delete_outline_rounded, size: 20, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
