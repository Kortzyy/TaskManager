import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/task_provider.dart';
import '../utils/date_labels.dart';
import '../utils/haptics.dart';
import '../widgets/add_key.dart';
import '../widgets/backdrop.dart';
import '../widgets/dock.dart';
import '../widgets/expand_route.dart';
import 'add_task_screen.dart';
import 'task_list_screen.dart';
import 'today_screen.dart';
import 'week_screen.dart';

// Holds the three tabs, the dock that switches between them, and the key that
// adds a task.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _weekTab = 1;
  static const _allTab = 2;

  // Finds the add key again, because the page for a new task grows out of it.
  final _addKey = GlobalKey();
  late final AppLifecycleListener _lifecycle;
  int _tab = 0;
  DateTime _selectedDay = DateUtils.dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    // By the time the app is opened again, "today" can be another day.
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _openTab(int tab) => setState(() => _tab = tab);

  // Opens the page for a new task out of the add key. From the Week tab, the
  // new task starts on the day that is open there.
  Future<void> _addTask() async {
    final key = _addKey.currentContext!.findRenderObject()! as RenderBox;
    final route = ExpandRoute<bool>(
      from: key.localToGlobal(Offset.zero) & key.size,
      radius: AddKey.radius,
      page: AddTaskScreen(
        initialDate: _tab == _weekTab
            ? _selectedDay
            : DateUtils.dateOnly(DateTime.now()),
      ),
    );
    Navigator.of(context).push(route);
    // The phone confirms a saved task at the moment the page lands in the key.
    if (await route.completed == true) Haptics.success();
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
        // Nobody types here, so the keyboard of another page moves nothing.
        resizeToAvoidBottomInset: false,
        body: Backdrop(child: Builder(builder: _pages)),
        bottomNavigationBar: Builder(builder: _dock),
        floatingActionButton: AddKey(key: _addKey, onTap: _addTask),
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
            selectedDay: _selectedDay,
            onDaySelected: (day) => setState(() => _selectedDay = day),
          ),
          // Not const, because it has to be built again on another day.
          TaskListScreen(),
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
