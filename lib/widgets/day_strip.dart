import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import 'key_button.dart';

// Two weeks of days to choose from in one tap. The first key is for no date at
// all, and the last one opens a calendar for any other date.
class DayStrip extends StatefulWidget {
  const DayStrip({
    super.key,
    required this.date,
    required this.now,
    required this.onChanged,
    required this.onPickOther,
  });

  final DateTime? date;
  final DateTime now;
  final ValueChanged<DateTime?> onChanged;
  final VoidCallback onPickOther;

  @override
  State<DayStrip> createState() => _DayStripState();
}

class _DayStripState extends State<DayStrip> {
  static const _days = 14;
  static const _width = 60.0;
  static const _gap = 8.0;

  late final _scroll = ScrollController(
    initialScrollOffset: math.max(0.0, (_selected - 2) * (_width + _gap)),
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // The key that is selected: 0 for no date, then one for each day, and the
  // last one for a date that has no key of its own.
  int get _selected {
    final date = widget.date;
    if (date == null) return 0;
    final day = daysBetween(widget.now, date);
    return day >= 0 && day < _days ? day + 1 : _days + 1;
  }

  @override
  void didUpdateWidget(DayStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.date == oldWidget.date) return;
    // Brings the key into full view when it was only partly visible.
    const spare = 40.0;
    final position = _scroll.position;
    final start = _selected * (_width + _gap);
    final view = position.viewportDimension - AppGrid.margin * 2;
    final double least = math.max(0, start + _width + spare - view);
    final double most = math.max(least, start - spare);
    final offset = position.pixels.clamp(least, most);
    if (offset == position.pixels) return;
    _scroll.animateTo(
      math.min(offset, position.maxScrollExtent),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: SizedBox(
        height: 104,
        child: ScrollConfiguration(
          // Lets a mouse pull the strip too.
          behavior: ScrollConfiguration.of(context).copyWith(
            scrollbars: false,
            dragDevices: PointerDeviceKind.values.toSet(),
          ),
          child: ClipRect(
            clipper: const _ClipSides(),
            child: ListView.separated(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.fromLTRB(
                AppGrid.margin,
                0,
                AppGrid.margin,
                24,
              ),
              itemCount: _days + 2,
              separatorBuilder: (_, _) => const SizedBox(width: _gap),
              itemBuilder: (context, i) =>
                  SizedBox(width: _width, child: _key(i, i == selected)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _key(int i, bool isSelected) {
    if (i == 0) {
      return _DayKey(
        top: 'No',
        bottom: 'date',
        isWord: true,
        label: 'No date',
        isSelected: isSelected,
        onTap: () => widget.onChanged(null),
      );
    }
    if (i > _days) {
      final date = isSelected ? widget.date : null;
      return _DayKey(
        top: date == null ? 'Other' : shortMonth(date),
        bottom: date == null ? null : '${date.day}',
        label: date == null
            ? 'Pick another date'
            : '${shortDate(date, widget.now)}, pick another date',
        isSelected: isSelected,
        onTap: widget.onPickOther,
      );
    }
    final day = addDays(DateUtils.dateOnly(widget.now), i - 1);
    return _DayKey(
      top: shortWeekday(day),
      bottom: '${day.day}',
      label: relativeDay(day, widget.now),
      isSelected: isSelected,
      onTap: () => widget.onChanged(day),
    );
  }
}

// Cuts the strip off at its two ends only, because the selected key glows above
// and below it.
class _ClipSides extends CustomClipper<Rect> {
  const _ClipSides();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, -AppGrid.margin * 2, size.width, size.height * 2);

  @override
  bool shouldReclip(_ClipSides oldClipper) => false;
}

class _DayKey extends StatelessWidget {
  const _DayKey({
    required this.top,
    required this.bottom,
    this.isWord = false,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String top;

  // Without it, the key shows a calendar.
  final String? bottom;
  final bool isWord;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bottom = this.bottom;
    final text = context.text;
    final color = isSelected ? AppColors.onPrimary : context.colors.text;
    final muted = isSelected ? AppColors.onPrimary : context.colors.textMuted;
    return KeyButton(
      onTap: onTap,
      style: isSelected ? AppSurfaces.violetDay : null,
      radius: 20,
      selected: isSelected,
      semanticLabel: label,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            top,
            style: isWord
                ? text.title.copyWith(fontSize: 16, color: muted)
                : text.label.copyWith(color: muted),
          ),
          if (!isWord) const SizedBox(height: 3),
          if (bottom == null)
            Icon(Icons.calendar_month_rounded, size: 24, color: color)
          else
            Text(
              bottom,
              style: isWord
                  ? text.title.copyWith(fontSize: 16, color: muted)
                  : text.display(24).copyWith(color: color),
            ),
        ],
      ),
    );
  }
}
