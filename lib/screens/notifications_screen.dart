import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/reminders_provider.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../utils/phone.dart';
import '../widgets/animated_rows.dart';
import '../widgets/backdrop.dart';
import '../widgets/bell_key.dart';
import '../widgets/expand_route.dart';
import '../widgets/key_button.dart';
import '../widgets/page_column.dart';
import '../widgets/surface.dart';
import '../widgets/task_row.dart';
import '../widgets/wide_key.dart';

// The page behind the bell: the tasks that are due within a day, and the ones
// that are overdue. If the phone can block the reminders, it helps with that.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.fresh});

  static const _routeName = '/notifications';

  // The tasks whose reminder was still new when the page opened.
  final Set<int> fresh;

  // Opens the page out of the bell, which is at [from].
  static Future<void> open(BuildContext context, {required Rect from}) async {
    final navigator = Navigator.of(context);
    if (_isOpen(navigator)) return;

    context.read<RemindersProvider>().check();
    final provider = context.read<TaskProvider>();
    await navigator.push(
      ExpandRoute<void>(
        settings: const RouteSettings(name: _routeName),
        from: from,
        radius: BellKey.radius,
        fill: context.surfaces.key.fill,
        page: NotificationsScreen(fresh: provider.seeReminders(DateTime.now())),
      ),
    );
    // One more can have come while the page was open.
    provider.seeReminders(DateTime.now());
  }

  static bool _isOpen(NavigatorState navigator) {
    var isOpen = false;
    // This only looks at the page on top, and closes nothing.
    navigator.popUntil((route) {
      isOpen = route.settings.name == _routeName;
      return true;
    });
    return isOpen;
  }

  static Widget _fix(
    ReminderProblem problem,
    String? maker,
  ) => switch (problem) {
    ReminderProblem.isOff => _Fix(
      title: 'Notifications are off',
      text: 'Turn them on, and your phone reminds you before a task is due.',
      label: 'Turn on',
      icon: Icons.notifications_active_rounded,
      onTap: () => Phone.turnOnNotifications(orOpenSettings: true),
    ),
    ReminderProblem.wasStopped => _Fix(
      title: 'Your phone stopped ToDos',
      text:
          'It can do that when you close the app, and then no reminder '
          'comes. ${_switchOn(maker)}',
      label: 'Open settings',
      icon: Icons.settings_rounded,
      onTap: Phone.openAppSettings,
    ),
    ReminderProblem.canGetLost => _Fix(
      title: 'Reminders can get lost',
      text:
          'Your phone can stop ToDos when you close it, and then no '
          'reminder comes. ${_switchOn(maker)}',
      label: 'Open settings',
      icon: Icons.settings_rounded,
      onTap: Phone.openAppSettings,
    ),
    ReminderProblem.canBeHeldBack => _Fix(
      title: 'Reminders can come late',
      text:
          'To save its battery, your phone can hold them back while the app '
          'is closed.',
      label: 'Let them through',
      icon: Icons.battery_saver_rounded,
      onTap: Phone.askToRunInBackground,
    ),
  };

  // The switch that lets a closed app come back has another name and place on
  // every brand.
  static String _switchOn(String? maker) => switch (maker) {
    'oppo' || 'realme' || 'oneplus' =>
      'In the settings of ToDos, tap Battery usage, and turn on Allow auto '
          'launch and Allow background activity.',
    _ =>
      'In the settings of ToDos, look under Permissions or Battery, and turn '
          'on Autostart or Auto launch.',
  };

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final tasks = context.watch<TaskProvider>().dueSoon(now);
    final reminders = context.watch<RemindersProvider>();

    return Scaffold(
      body: Backdrop(
        child: ListView(
          padding:
              MediaQuery.paddingOf(context) +
              const EdgeInsets.only(top: 20, bottom: 24),
          children: [
            PageColumn(
              child: PageTitle(
                'Notifications',
                trailing: SizedBox.fromSize(
                  size: BellKey.size,
                  child: KeyButton(
                    onTap: () => Navigator.pop(context),
                    radius: BellKey.radius,
                    tooltip: 'Close',
                    child: const Icon(Icons.close_rounded, size: 24),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            AnimatedRows(
              rows: [
                if (reminders.problem case final problem?)
                  PageColumn(
                    key: ValueKey(problem),
                    child: _fix(problem, reminders.maker),
                  ),
              ],
            ),
            if (tasks.isEmpty)
              PageColumn(
                child: Text(
                  'Nothing is due soon. Tasks show up here one day before '
                  'they are due.',
                  style: context.text.title.copyWith(
                    height: 1.4,
                    color: context.colors.textMuted,
                  ),
                ),
              )
            else
              PageColumn(
                child: Surface(
                  style: context.surfaces.panel,
                  radius: 26,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: AnimatedRows(
                        rows: [
                          for (final (i, task) in tasks.indexed)
                            TaskRow(
                              key: ValueKey(task.id),
                              task: task,
                              caption: reminderLabel(context, task, now),
                              isOverdue: task.isOverdue(now),
                              isNew: fresh.contains(task.id),
                              hasLine: i > 0,
                              offerUndo: true,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// Says what is wrong, with a key that helps.
class _Fix extends StatelessWidget {
  const _Fix({
    required this.title,
    required this.text,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String text;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Surface(
        style: context.surfaces.panel,
        radius: 26,
        child: Padding(
          padding: const EdgeInsets.all(AppGrid.cardPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: context.text.title),
              const SizedBox(height: 4),
              Text(text, style: context.text.caption),
              const SizedBox(height: 16),
              WideKey(label: label, icon: Icon(icon, size: 26), onTap: onTap),
            ],
          ),
        ),
      ),
    );
  }
}
