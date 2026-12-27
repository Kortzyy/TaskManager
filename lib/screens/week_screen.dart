import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../utils/haptics.dart';
import '../widgets/day_sheet.dart';
import '../widgets/key_button.dart';
import '../widgets/page_column.dart';

// The Week tab: how full each day is, and the tasks of the day that is open.
class WeekScreen extends StatelessWidget {
  const WeekScreen({
    super.key,
    required this.selectedDay,
    required this.onDaySelected,
  });

  final DateTime selectedDay;
  final ValueChanged<DateTime> onDaySelected;

  Future<void> _pickDate(BuildContext context) async {
    Haptics.press();
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDay,
      firstDate: DateTime(selectedDay.year - 5),
      lastDate: DateTime(selectedDay.year + 5, 12, 31),
    );
    if (picked != null) onDaySelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final now = DateTime.now();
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
                onPrevious: () => onDaySelected(addDays(selectedDay, -7)),
                onNext: () => onDaySelected(addDays(selectedDay, 7)),
                onPickDate: () => _pickDate(context),
                onToday: DateUtils.isSameDay(selectedDay, now)
                    ? null
                    : () => onDaySelected(DateUtils.dateOnly(now)),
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
              onDaySelected: onDaySelected,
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
    final text = AppText.caption.copyWith(
      fontFamily: AppText.family,
      fontSize: 16,
    );
    final button = TextButton.styleFrom(
      padding: EdgeInsets.zero,
      minimumSize: const Size(0, AppGrid.touchTarget),
      textStyle: text,
    );

    return Column(
      children: [
        PageTitle(
          title,
          trailing: Row(
            children: [
              _arrow('Previous week', Icons.chevron_left_rounded, onPrevious),
              const SizedBox(width: 8),
              _arrow('Next week', Icons.chevron_right_rounded, onNext),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: TextButton.icon(
                onPressed: onPickDate,
                style: button.copyWith(
                  foregroundColor: WidgetStatePropertyAll(AppColors.textMuted),
                ),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.expand_more_rounded, size: 20),
                label: FittedBox(fit: BoxFit.scaleDown, child: Text(range)),
              ),
            ),
            if (onToday != null)
              TextButton(
                onPressed: () {
                  Haptics.press();
                  onToday!();
                },
                style: button,
                child: const Text('Back to today'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _arrow(String tooltip, IconData icon, VoidCallback onTap) => SizedBox(
    width: 50,
    height: AppGrid.touchTarget,
    child: KeyButton(
      onTap: onTap,
      radius: 17,
      tooltip: tooltip,
      child: Icon(icon, size: 28),
    ),
  );
}
