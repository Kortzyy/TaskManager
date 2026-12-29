import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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
// that are overdue. A task shows up here at the moment of its reminder.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.fresh});

  static const _routeName = '/notifications';

  // The tasks whose reminder was still new when the page opened.
  final Set<int> fresh;

  // Opens the page out of the bell, which is at [from].
  static Future<void> open(BuildContext context, {required Rect from}) async {
    final navigator = Navigator.of(context);
    if (_isOpen(navigator)) return;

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

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final AppLifecycleListener _lifecycle;

  // Null while this is not known, and when the reminders can come.
  _Problem? _problem;

  @override
  void initState() {
    super.initState();
    _check();
    // The question for permission and the settings lie on top of the app, so the
    // answer is known when it comes back.
    _lifecycle = AppLifecycleListener(onResume: _check);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final problem = await _findProblem();
    if (mounted) setState(() => _problem = problem);
  }

  // One at a time, and the worst one first.
  static Future<_Problem?> _findProblem() async {
    final canNotify = await Phone.canNotify();
    if (canNotify == null) return null;
    if (!canNotify) return _Problem.isOff;
    if (await Phone.canGetLost() ?? false) return _Problem.canGetLost;
    if (await Phone.canBeHeldBack() ?? false) return _Problem.canBeHeldBack;
    return null;
  }

  Widget _fix(_Problem problem) => switch (problem) {
    _Problem.isOff => _Fix(
      title: 'Notifications are off',
      text:
          'Turn them on, and your phone reminds you one day before a task is '
          'due.',
      label: 'Turn on',
      icon: Icons.notifications_active_rounded,
      onTap: () => Phone.turnOnNotifications(orOpenSettings: true),
    ),
    _Problem.canGetLost => _Fix(
      title: 'Reminders can get lost',
      text:
          'Your phone can drop them when you close the app. In the settings of '
          'ToDos, look under Permissions or Battery, and turn on Autostart or '
          'Auto launch.',
      label: 'Open settings',
      icon: Icons.settings_rounded,
      onTap: Phone.openAppSettings,
    ),
    _Problem.canBeHeldBack => _Fix(
      title: 'Reminders can come late',
      text:
          'To save its battery, your phone can hold them back while the app is '
          'closed.',
      label: 'Let them through',
      icon: Icons.battery_saver_rounded,
      onTap: Phone.askToRunInBackground,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final tasks = context.watch<TaskProvider>().reminded(now);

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
                if (_problem case final problem?)
                  PageColumn(key: ValueKey(problem), child: _fix(problem)),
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
                              isNew: widget.fresh.contains(task.id),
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

// What can keep the reminders from coming.
enum _Problem { isOff, canGetLost, canBeHeldBack }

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
