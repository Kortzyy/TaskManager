import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../widgets/about_app.dart';
import '../widgets/animated_rows.dart';
import '../widgets/page_column.dart';
import '../widgets/slide_in.dart';
import '../widgets/sliding_keys.dart';
import '../widgets/surface.dart';
import '../widgets/task_row.dart';

// The All tab: every task, in groups, with the finished ones on a page of
// their own.
// context.watch() listens to TaskProvider so the list rebuilds
// automatically whenever a task is added, finished, or deleted.
class TaskListScreen extends StatefulWidget {
  const TaskListScreen({super.key});

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  bool _showsDone = false;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final now = DateTime.now();
    final pending = provider.pending.length;
    final done = provider.tasks.length - pending;
    final groups = [
      for (final group in TaskGroup.values)
        if ((group == TaskGroup.done) == _showsDone) group,
    ];
    final isEmpty = _showsDone ? done == 0 : pending == 0;
    final safe = MediaQuery.paddingOf(context);

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: safe.top + 20),
              const PageColumn(child: PageTitle('All tasks')),
              const SizedBox(height: 8),
              PageColumn(
                child: _Switch(
                  labels: const ['To do', 'Done'],
                  counts: [pending, done],
                  index: _showsDone ? 1 : 0,
                  onSelected: (i) => setState(() => _showsDone = i == 1),
                ),
              ),
              SlideIn(
                page: _showsDone ? 1 : 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isEmpty)
                      PageColumn(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 32),
                          child: Text(
                            _showsDone
                                ? 'Finished tasks will show up here.'
                                : 'Nothing to do. Tap + to add a task.',
                            style: AppText.title.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    // The other side starts afresh instead of moving rows
                    // around.
                    AnimatedRows(
                      key: ValueKey(_showsDone),
                      rows: [
                        for (final group in groups)
                          if (provider.inGroup(group, now) case final tasks
                              when tasks.isNotEmpty)
                            _Group(
                              key: ValueKey(group),
                              group: group,
                              tasks: tasks,
                              now: now,
                            ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // On a short page, the version is at the end of the screen instead of
        // right below the tasks.
        SliverFillRemaining(
          hasScrollBody: false,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.only(top: 40, bottom: safe.bottom + 24),
              child: const PageColumn(child: AboutApp()),
            ),
          ),
        ),
      ],
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({
    required this.labels,
    required this.counts,
    required this.index,
    required this.onSelected,
  });

  static const _radius = 20.0;
  static const _padding = 5.0;

  final List<String> labels;
  final List<int> counts;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      child: Surface(
        style: SurfaceStyle.track,
        radius: _radius,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(_padding),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.4,
              child: SlidingKeys(
                index: index,
                count: labels.length,
                radius: _radius - _padding,
                onSelected: onSelected,
                itemBuilder: (context, i, selected) => Text.rich(
                  TextSpan(
                    text: '${labels[i]}  ',
                    children: [
                      TextSpan(
                        text: '${counts[i]}',
                        style: TextStyle(
                          color: selected ? AppColors.accentText : null,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  style: AppText.title.copyWith(
                    fontSize: 17,
                    color: selected ? AppColors.text : AppColors.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({
    super.key,
    required this.group,
    required this.tasks,
    required this.now,
  });

  final TaskGroup group;
  final List<Task> tasks;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final style = AppText.accent.copyWith(
      fontSize: 16,
      color: group == TaskGroup.overdue ? AppColors.dangerText : null,
    );
    return PageColumn(
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Surface(
          style: SurfaceStyle.panel,
          radius: 26,
          child: Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppGrid.cardPadding,
                      16,
                      AppGrid.cardPadding,
                      12,
                    ),
                    child: Semantics(
                      header: true,
                      child: Row(
                        children: [
                          Expanded(child: Text(group.label, style: style)),
                          Text('${tasks.length}', style: style),
                        ],
                      ),
                    ),
                  ),
                  AnimatedRows(
                    rows: [
                      for (final task in tasks)
                        TaskRow(
                          key: ValueKey(task.id),
                          task: task,
                          // The heading already says when these are due, so
                          // only the time is left to add.
                          caption: switch (group) {
                            TaskGroup.today =>
                              task.time?.format(context) ?? 'Any time',
                            TaskGroup.noDate => null,
                            _ => dueLabel(context, task, now),
                          },
                          isOverdue: group == TaskGroup.overdue,
                          showDelete: true,
                          offerUndo: true,
                        ),
                    ],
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
