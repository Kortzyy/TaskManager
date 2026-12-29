import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../widgets/bell_key.dart';
import '../widgets/page_column.dart';
import '../widgets/progress_line.dart';
import '../widgets/task_pile.dart';

// The Today tab: how far along the day is, and the pile of tasks to do next.
// context.watch() rebuilds it whenever a task is added, finished, or deleted.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.onAdd, required this.onSeeAll});

  // The logo and the title fly here from the welcome page.
  static const logoHero = 'logo';
  static const titleHero = 'today';

  final VoidCallback onAdd;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final now = DateTime.now();
    final today = provider.onDay(now);

    return ListView(
      padding:
          MediaQuery.paddingOf(context) +
          const EdgeInsets.only(top: 20, bottom: 24),
      children: [
        PageColumn(
          child: PageTitle(
            'Today',
            heroTag: titleHero,
            leading: const Hero(tag: logoHero, child: PageTitle.logo),
            trailing: Row(
              children: [
                Text(
                  '${shortWeekday(now)}\n${shortDate(now, now)}',
                  textAlign: TextAlign.end,
                  // Even with large text, the title stays larger than the date.
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.2),
                  style: context.text.caption.copyWith(fontSize: 16),
                ),
                const SizedBox(width: 14),
                const BellKey(),
              ],
            ),
          ),
        ),
        PageColumn(child: _Progress(today)),
        const SizedBox(height: 20),
        PageColumn(
          child: TaskPile(
            tasks: provider.pending,
            now: now,
            hasTasks: provider.tasks.isNotEmpty,
            onAdd: onAdd,
            onSeeAll: onSeeAll,
          ),
        ),
      ],
    );
  }
}

// How much of today is done.
class _Progress extends StatelessWidget {
  const _Progress(this.today);

  final List<Task> today;

  @override
  Widget build(BuildContext context) {
    final done = today.where((task) => task.isDone).length;
    final total = today.length;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: ProgressLine(
        part: total == 0 ? 0 : done / total,
        label: total == 0 ? 'Nothing due today' : '$done of $total done',
      ),
    );
  }
}
