import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../utils/haptics.dart';
import '../widgets/bell_key.dart';
import '../widgets/day_sheet.dart';
import '../widgets/dock_icons.dart';
import '../widgets/key_button.dart';
import '../widgets/page_column.dart';
import '../widgets/spring.dart';

// The Week tab: how full each day is, and the tasks of the day that is open.
class WeekScreen extends StatelessWidget {
  const WeekScreen({
    super.key,
    required this.openDay,
    required this.onDaySelected,
  });

  // Null for today.
  final DateTime? openDay;
  final ValueChanged<DateTime?> onDaySelected;

  Future<void> _pickDate(BuildContext context, DateTime selectedDay) async {
    Haptics.press();
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDay,
      firstDate: DateTime(selectedDay.year - 5),
      lastDate: DateTime(selectedDay.year + 5, 12, 31),
    );
    if (picked != null) _select(picked);
  }

  void _select(DateTime day) =>
      onDaySelected(DateUtils.isSameDay(day, DateTime.now()) ? null : day);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final now = DateTime.now();
    final selectedDay = openDay ?? DateUtils.dateOnly(now);
    final firstWeekday = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    final start = startOfWeek(selectedDay, firstWeekday);
    final thisWeek = startOfWeek(now, firstWeekday);
    final safe = MediaQuery.paddingOf(context);

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: safe.top + 20),
            child: PageColumn(
              child: _WeekHeader(
                title: weekTitle(start, thisWeek),
                range: weekRange(start, now),
                onPrevious: () => _select(addDays(selectedDay, -7)),
                onNext: () => _select(addDays(selectedDay, 7)),
                onPickDate: () => _pickDate(context, selectedDay),
                onToday: DateUtils.isSameDay(selectedDay, now)
                    ? null
                    : () => onDaySelected(null),
              ),
            ),
          ),
        ),
        // The sheet always reaches the bottom of the screen, however few tasks
        // there are on it. It is measured at the width it is given here, so the
        // margins have to be outside of it.
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: PageColumn.sideOf(context)),
          sliver: SliverFillRemaining(
            hasScrollBody: false,
            child: DaySheet(
              start: start,
              selectedDay: selectedDay,
              now: now,
              tasksOn: provider.onDay,
              onDaySelected: _select,
              bottomSpace: safe.bottom + 24,
            ),
          ),
        ),
      ],
    );
  }
}

class _WeekHeader extends StatelessWidget {
  const _WeekHeader({
    required this.title,
    required this.range,
    required this.onPrevious,
    required this.onNext,
    required this.onPickDate,
    required this.onToday,
  });

  final String title;
  final String range;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onPickDate;
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        PageTitle(
          title,
          leading: PageTitle.logo,
          trailing: Row(children: [_todayKey(), const BellKey()]),
        ),
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: _range(context),
              ),
            ),
            const SizedBox(width: 8),
            // Each arrow is right below a key of the title.
            _arrow('Previous week', Icons.chevron_left_rounded, onPrevious),
            const SizedBox(width: 8),
            _arrow('Next week', Icons.chevron_right_rounded, onNext),
          ],
        ),
      ],
    );
  }

  Widget _range(BuildContext context) {
    return TextButton.icon(
      onPressed: onPickDate,
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, AppGrid.touchTarget),
        foregroundColor: context.colors.textMuted,
        textStyle: context.text.caption.copyWith(
          fontFamily: AppText.family,
          fontSize: 16,
        ),
      ),
      iconAlignment: IconAlignment.end,
      icon: const Icon(Icons.expand_more_rounded, size: 20),
      label: FittedBox(fit: BoxFit.scaleDown, child: Text(range)),
    );
  }

  // While another day is open, this key stands next to the bell. It comes out
  // from behind the bell, so that a long title makes room for it bit by bit.
  Widget _todayKey() => Spring(
    value: onToday == null ? 0 : 1,
    bounce: 0,
    builder: (context, value) {
      final shown = value.clamp(0.0, 1.0);
      if (shown == 0) return const SizedBox();
      return IgnorePointer(
        ignoring: onToday == null,
        child: Opacity(
          opacity: shown,
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: shown,
            child: Container(
              width: BellKey.size.width,
              height: BellKey.size.height,
              margin: const EdgeInsets.only(right: 8),
              child: KeyButton(
                onTap: () => onToday?.call(),
                radius: BellKey.radius,
                tooltip: 'Back to today',
                child: Center(
                  child: DockIconView(
                    icon: DockIcon.today,
                    selected: false,
                    today: DateTime.now(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _arrow(String tooltip, IconData icon, VoidCallback onTap) =>
      IconButton(
        tooltip: tooltip,
        onPressed: () {
          Haptics.press();
          onTap();
        },
        style: IconButton.styleFrom(
          fixedSize: BellKey.size,
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        iconSize: 30,
        icon: Icon(icon),
      );
}
