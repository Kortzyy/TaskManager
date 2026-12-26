import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/page_column.dart';
import 'add_task_screen.dart';
import 'task_list_screen.dart';
import 'today_screen.dart';
import 'week_screen.dart';

// Holds the three tabs and the bar that switches between them.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _allTab = 1;
  static const _weekTab = 2;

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

  // Opens the add screen with a bottom-up slide transition. From the Week tab,
  // the new task starts on the day that is open there.
  void _addTask() {
    final date =
        _tab == _weekTab ? _selectedDay : DateUtils.dateOnly(DateTime.now());
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (_, _, _) => AddTaskScreen(initialDate: date),
        transitionsBuilder: (_, animation, _, child) => SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          TodayScreen(onAdd: _addTask, onSeeAll: () => _openTab(_allTab)),
          TaskListScreen(),
          WeekScreen(
            selectedDay: _selectedDay,
            onDaySelected: (day) => setState(() => _selectedDay = day),
          ),
        ],
      ),
      bottomNavigationBar: _BottomBar(
        index: _tab,
        onSelected: _openTab,
        onAdd: _addTask,
      ),
    );
  }
}

// The tabs are plain words on the left, and the add button is on the right.
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.index,
    required this.onSelected,
    required this.onAdd,
  });

  static const _tabs = ['Today', 'All', 'Week'];

  final int index;
  final ValueChanged<int> onSelected;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: PageColumn(
            start: AppGrid.margin - _TabWord.padding,
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        for (final (i, label) in _tabs.indexed)
                          _TabWord(
                            label: label,
                            selected: i == index,
                            onTap: () => onSelected(i),
                          ),
                      ],
                    ),
                  ),
                ),
                _AddButton(onTap: onAdd),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TabWord extends StatelessWidget {
  const _TabWord({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  static const padding = 14.0;

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 84,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: padding),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  label,
                  textScaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.2),
                  style: AppText.heading.copyWith(
                    color: selected ? AppColors.text : AppColors.textMuted,
                  ),
                ),
                // A line along the top of the bar marks the open tab.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: selected ? 1 : 0),
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    builder: (context, width, _) => FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: width,
                      child: Container(height: 4, color: AppColors.primary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Tooltip(
      message: 'Add task',
      child: Material(
        color: Colors.transparent,
        child: Ink(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: radius,
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: const Icon(Icons.add_rounded, size: 30),
          ),
        ),
      ),
    );
  }
}
