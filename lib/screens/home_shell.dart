import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';
import '../widgets/screen_backdrop.dart';
import 'add_task_screen.dart';
import 'calendar_screen.dart';
import 'dashboard_screen.dart';
import 'task_list_screen.dart';

// Holds the three tabs and the bar that switches between them.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _calendarTab = 2;

  int _tab = 0;
  TaskFilter _filter = TaskFilter.all;
  DateTime _selectedDay = DateUtils.dateOnly(DateTime.now());

  void _openTasks(TaskFilter filter) => setState(() {
        _filter = filter;
        _tab = 1;
      });

  // Opens the add screen with a bottom-up slide transition. From the calendar,
  // the new task starts on the day that is selected there.
  void _addTask() {
    final date = _tab == _calendarTab
        ? _selectedDay
        : DateUtils.dateOnly(DateTime.now());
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
      body: ScreenBackdrop(
        child: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _tab,
            children: [
              DashboardScreen(
                onOpenTasks: _openTasks,
                onOpenCalendar: () => setState(() => _tab = _calendarTab),
              ),
              TaskListScreen(
                filter: _filter,
                onFilterChanged: (filter) => setState(() => _filter = filter),
              ),
              CalendarScreen(
                selectedDay: _selectedDay,
                onDaySelected: (day) => setState(() => _selectedDay = day),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _BottomBar(
        index: _tab,
        onSelected: (tab) => setState(() => _tab = tab),
        onAdd: _addTask,
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.index,
    required this.onSelected,
    required this.onAdd,
  });

  final int index;
  final ValueChanged<int> onSelected;
  final VoidCallback onAdd;

  static const _items = [
    (icon: Icons.home_rounded, label: 'Home'),
    (icon: Icons.checklist_rounded, label: 'Tasks'),
    (icon: Icons.calendar_today_rounded, label: 'Calendar'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 64,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        for (final (i, item) in _items.indexed)
                          Expanded(
                            child: _NavItem(
                              icon: item.icon,
                              label: item.label,
                              selected: i == index,
                              onTap: () => onSelected(i),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _AddButton(onTap: onAdd),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.text : AppColors.textMuted;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: selected ? 0.24 : 0),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 21,
                color: selected ? AppColors.primaryLight : color,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.2),
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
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
    final radius = BorderRadius.circular(24);
    return Tooltip(
      message: 'Add task',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.4),
              blurRadius: 22,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: Ink(
            width: 64,
            height: 64,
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
      ),
    );
  }
}
