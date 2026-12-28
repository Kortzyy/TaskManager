import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../widgets/animated_rows.dart';
import '../widgets/bell_key.dart';
import '../widgets/page_column.dart';
import '../widgets/search_field.dart';
import '../widgets/slide_in.dart';
import '../widgets/sliding_keys.dart';
import '../widgets/surface.dart';
import '../widgets/task_row.dart';

// The All tab: every task, in groups, with the finished ones on a page of
// their own, and a field to search both.
// context.watch() listens to TaskProvider so the list rebuilds
// automatically whenever a task is added, changed, finished, or deleted.
class TaskListScreen extends StatefulWidget {
  const TaskListScreen({super.key, required this.search});

  // What you search for.
  final TextEditingController search;

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  bool _showsDone = false;

  // What the page says when there are no tasks on it.
  String _emptyMessage(String search, {required bool isOnOtherSide}) {
    if (search.isEmpty) {
      return _showsDone
          ? 'Finished tasks will show up here.'
          : 'Nothing to do. Tap + to add a task.';
    }
    if (!isOnOtherSide) return 'Nothing found for "$search".';
    return 'Nothing found here. Look under ${_showsDone ? 'To do' : 'Done'}.';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.search,
    builder: (context, _) => _page(context, widget.search.text.trim()),
  );

  Widget _page(BuildContext context, String search) {
    final provider = context.watch<TaskProvider>();
    final now = DateTime.now();
    final found = {
      for (final group in TaskGroup.values)
        group: [
          for (final task in provider.inGroup(group, now))
            if (task.matches(search)) task,
        ],
    };
    final done = found.remove(TaskGroup.done)!;
    final pending = found.values.fold(0, (sum, tasks) => sum + tasks.length);
    final groups = _showsDone ? {TaskGroup.done: done} : found;
    final isEmpty = groups.values.every((tasks) => tasks.isEmpty);

    return ListView(
      padding:
          MediaQuery.paddingOf(context) +
          const EdgeInsets.only(top: 20, bottom: 24),
      children: [
        const PageColumn(
          child: PageTitle(
            'All tasks',
            leading: PageTitle.logo,
            trailing: BellKey(),
          ),
        ),
        const SizedBox(height: 8),
        PageColumn(child: SearchField(controller: widget.search)),
        const SizedBox(height: 12),
        PageColumn(
          child: _Switch(
            labels: const ['To do', 'Done'],
            counts: [pending, done.length],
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
                      _emptyMessage(
                        search,
                        isOnOtherSide: pending + done.length > 0,
                      ),
                      style: context.text.title.copyWith(
                        color: context.colors.textMuted,
                      ),
                    ),
                  ),
                ),
              // The other side starts afresh instead of moving rows around.
              AnimatedRows(
                key: ValueKey(_showsDone),
                rows: [
                  for (final MapEntry(key: group, value: tasks)
                      in groups.entries)
                    if (tasks.isNotEmpty)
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
        style: context.surfaces.track,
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
                          color: selected ? context.colors.accentText : null,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  style: context.text.title.copyWith(
                    fontSize: 17,
                    color: selected ? null : context.colors.textMuted,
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
    final style = context.text.accent.copyWith(
      fontSize: 16,
      color: group == TaskGroup.overdue ? context.colors.dangerText : null,
    );
    return PageColumn(
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Surface(
          style: context.surfaces.panel,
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
                          isOverdue: task.isOverdue(now),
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
