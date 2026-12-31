import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/reminders_provider.dart';
import '../providers/task_provider.dart';
import '../utils/date_labels.dart';
import '../theme/app_theme.dart';
import '../utils/phone.dart';
import '../widgets/add_key.dart';
import '../widgets/backdrop.dart';
import '../widgets/bell_key.dart';
import '../widgets/dock.dart';
import '../widgets/expand_route.dart';
import '../widgets/page_column.dart';
import 'add_task_screen.dart';
import 'more_screen.dart';
import 'notifications_screen.dart';
import 'task_list_screen.dart';
import 'today_screen.dart';
import 'week_screen.dart';

// Holds the four tabs, the dock that switches between them, and the key that
// adds a task.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.firstPage});

  // The page that opens right away, if there is one.
  final AppPage? firstPage;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _weekTab = 1;
  static const _allTab = 2;
  static const _moreTab = 3;

  // Finds the add key again, because the page for a new task grows out of it.
  final _addKey = GlobalKey();
  late final _tasks = context.read<TaskProvider>();
  late final _reminders = context.read<RemindersProvider>();
  late final AppLifecycleListener _lifecycle;
  late Timer _clock;
  int _tab = 0;

  // The day that is open on the Week tab. Null for today, because that is
  // another day after midnight.
  DateTime? _openDay;

  // What you search for on the All tab, and which side of it is open. Both start
  // again when you leave the tab or add a task, because otherwise it could look
  // as if tasks were gone.
  final _search = TextEditingController();
  bool _showsDone = false;

  @override
  void initState() {
    super.initState();
    // By the time the app is opened again, "today" can be another day, and you
    // can have been to the settings. And while it is open, a reminder can come.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _tasks.timePassed();
        _reminders.check();
      },
    );
    _waitForNextMinute();
    Phone.onPageOpened(_openPage);
    if (widget.firstPage case final page?) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openPage(page));
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _clock.cancel();
    _search.dispose();
    super.dispose();
  }

  // A reminder comes at the start of a minute, and so does midnight.
  void _waitForNextMinute() {
    final now = DateTime.now();
    final passed = Duration(seconds: now.second, milliseconds: now.millisecond);
    _clock = Timer(const Duration(minutes: 1) - passed, () {
      _tasks.timePassed();
      _waitForNextMinute();
    });
  }

  void _openTab(int tab) {
    if (tab != _allTab) _resetAllTab();
    setState(() => _tab = tab);
  }

  void _resetAllTab() {
    _search.clear();
    setState(() => _showsDone = false);
  }

  // Opens the page for a new task out of the add key. From the Week tab, the
  // new task starts on the day that is open there.
  void _addTask() {
    _resetAllTab();
    final openDay = _tab == _weekTab ? _openDay : null;
    final page = AddTaskScreen(
      initialDate: openDay ?? DateUtils.dateOnly(DateTime.now()),
    );
    page.open(
      context,
      from: ExpandRoute.placeOf(_addKey.currentContext!),
      radius: AddKey.radius,
      fill: AppColors.keyGradient,
    );
  }

  // After a tap on a reminder or on the widget, wherever you are in the app.
  void _openPage(AppPage page) {
    if (!mounted) return;
    switch (page) {
      case AppPage.notifications:
        _showNotifications();
      case AppPage.newTask:
        // The widget is about today, and only this tab always has the add key.
        _openTab(0);
        WidgetsBinding.instance.addPostFrameCallback((_) => _addTask());
    }
  }

  // The page comes out of the corner with the bell.
  void _showNotifications() {
    final media = MediaQuery.of(context);
    final right = media.size.width - PageColumn.sideFor(media.size.width);
    final top = media.padding.top + PageTitle.top;
    NotificationsScreen.open(
      context,
      from: Offset(right - BellKey.size.width, top) & BellKey.size,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Going back leads to the first tab, and from there out of the app.
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _openTab(0);
      },
      child: Scaffold(
        // The pages scroll on below the dock.
        extendBody: true,
        // The keyboard lies on top of the dock, and moves nothing.
        resizeToAvoidBottomInset: false,
        body: Backdrop(child: Builder(builder: _pages)),
        bottomNavigationBar: Builder(builder: _dock),
        floatingActionButton: _tab == _moreTab
            ? null
            : AddKey(key: _addKey, onTap: _addTask),
        floatingActionButtonLocation: const AddKeyLocation(),
      ),
    );
  }

  Widget _pages(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding + EdgeInsets.only(bottom: AddKey.coverOn(media)),
      ),
      child: _TabPages(
        index: _tab,
        children: [
          TodayScreen(onAdd: _addTask, onSeeAll: () => _openTab(_allTab)),
          WeekScreen(
            openDay: _openDay,
            onDaySelected: (day) => setState(() => _openDay = day),
          ),
          TaskListScreen(
            search: _search,
            showsDone: _showsDone,
            onSideSelected: (done) => setState(() => _showsDone = done),
          ),
          const MoreScreen(),
        ],
      ),
    );
  }

  Widget _dock(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final now = DateTime.now();
    final start = startOfWeek(
      now,
      MaterialLocalizations.of(context).firstDayOfWeekIndex,
    );
    return Dock(
      index: _tab,
      onSelected: _openTab,
      today: now,
      load: [
        for (var i = 0; i < 7; i++) provider.onDay(addDays(start, i)).length,
      ],
    );
  }
}

// Keeps every tab alive, and moves between them in the direction of the dock:
// a tab further to the right comes in from the right.
class _TabPages extends StatefulWidget {
  const _TabPages({required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<_TabPages> createState() => _TabPagesState();
}

class _TabPagesState extends State<_TabPages>
    with SingleTickerProviderStateMixin {
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    value: 1,
  );
  late int _previous = widget.index;

  @override
  void didUpdateWidget(_TabPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index == oldWidget.index) return;
    _previous = oldWidget.index;
    _move.forward(from: 0);
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _move,
      builder: (context, _) => Stack(
        fit: StackFit.expand,
        children: [
          for (final (i, page) in widget.children.indexed) _page(i, page),
        ],
      ),
    );
  }

  Widget _page(int i, Widget page) {
    final time = _move.value;
    final direction = (widget.index - _previous).sign;
    final isCurrent = i == widget.index;

    // The old page is gone quickly, and the new one takes its time.
    final leaving = (time / 0.3).clamp(0.0, 1.0);
    final isLeaving = i == _previous && !isCurrent && leaving < 1;
    final entering = Curves.easeOutCubic.transform(
      ((time - 0.12) / 0.88).clamp(0.0, 1.0),
    );

    return Offstage(
      offstage: !isCurrent && !isLeaving,
      child: TickerMode(
        enabled: isCurrent,
        child: ExcludeFocus(
          excluding: !isCurrent,
          child: IgnorePointer(
            ignoring: !isCurrent,
            child: Opacity(
              opacity: isCurrent ? entering : 1 - leaving,
              child: Transform.translate(
                offset: Offset(
                  isCurrent
                      ? direction * 36 * (1 - entering)
                      : direction * -18 * leaving,
                  0,
                ),
                child: RepaintBoundary(child: page),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
