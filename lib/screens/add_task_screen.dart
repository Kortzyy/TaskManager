import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../utils/haptics.dart';
import '../widgets/animated_rows.dart';
import '../widgets/backdrop.dart';
import '../widgets/day_strip.dart';
import '../widgets/key_button.dart';
import '../widgets/page_column.dart';
import '../widgets/time_dial.dart';

// Collects a title and an optional date and time. It closes with true when the
// task has been saved.
// Uses context.read() to call addTask() without listening for changes,
// since this screen only writes to the Provider, never reads from it.
class AddTaskScreen extends StatefulWidget {
  const AddTaskScreen({super.key, required this.initialDate});

  final DateTime initialDate;

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen>
    with SingleTickerProviderStateMixin {
  // On a screen with less room than this, such as a phone on its side with the
  // keyboard open, the save key scrolls along instead of covering the words.
  static const _roomForKey = 340.0;

  // How far above the save key the page starts to fade out.
  static const _fade = 24.0;

  final _title = TextEditingController();
  final _titleFocus = FocusNode();
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  Animation<double>? _opening;
  late DateTime? _date = widget.initialDate;
  TimeOfDay? _time;
  bool _titleIsMissing = false;

  // The keyboard waits until the page is fully open. Two things moving at once
  // would make both of them stutter.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final opening = ModalRoute.of(context)?.animation;
    if (opening == _opening) return;
    _opening?.removeStatusListener(_onOpened);
    _opening = opening?..addStatusListener(_onOpened);
  }

  void _onOpened(AnimationStatus status) {
    if (status.isCompleted) _titleFocus.requestFocus();
  }

  @override
  void dispose() {
    _opening?.removeStatusListener(_onOpened);
    _title.dispose();
    _titleFocus.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _setDate(DateTime? date) => setState(() {
    _date = date;
    if (date == null) _time = null;
  });

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final initial = _date ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: initial.isBefore(today) ? initial : today,
      lastDate: DateTime(today.year + 5, 12, 31),
    );
    if (picked != null && mounted) _setDate(picked);
  }

  Future<void> _pickTime(TimeOfDay restingTime) async {
    Haptics.press();
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? restingTime,
    );
    if (picked != null && mounted) setState(() => _time = picked);
  }

  void _save() {
    // Keyboards leave a space behind the last word of a line.
    final lines = LineSplitter.split(_title.text.trim());
    final title = lines.map((line) => line.trimRight()).join('\n');
    if (title.isEmpty) {
      Haptics.error();
      setState(() => _titleIsMissing = true);
      _titleFocus.requestFocus();
      if (!MediaQuery.disableAnimationsOf(context)) _shake.forward(from: 0);
      return;
    }
    context.read<TaskProvider>().addTask(title, date: _date, time: _time);
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final hasRoom = constraints.maxHeight >= _roomForKey;
              return Column(
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SingleChildScrollView(
                          padding: EdgeInsets.only(
                            top: MediaQuery.paddingOf(context).top,
                          ),
                          child: Column(
                            children: [
                              _fields(),
                              const SizedBox(height: _fade),
                              if (!hasRoom) _saveKey(),
                            ],
                          ),
                        ),
                        if (hasRoom) _shade(),
                      ],
                    ),
                  ),
                  if (hasRoom)
                    ColoredBox(
                      color: context.colors.background,
                      child: _saveKey(),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _shade() {
    final color = context.colors.background;
    return Align(
      alignment: Alignment.bottomCenter,
      child: IgnorePointer(
        child: Container(
          height: _fade,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color.withValues(alpha: 0), color],
            ),
          ),
        ),
      ),
    );
  }

  Widget _fields() {
    final now = DateTime.now();
    final date = _date;

    return Column(
      children: [
        PageColumn(child: _header()),
        PageColumn(child: _titleField()),
        const SizedBox(height: 20),
        PageColumn(
          child: _SectionTitle(
            'Day',
            value: Text(
              date == null ? 'No date' : relativeDay(date, now),
              style: context.text.accent,
            ),
          ),
        ),
        PageColumn(
          margin: 0,
          child: DayStrip(
            date: date,
            now: now,
            onChanged: _setDate,
            onPickOther: _pickDate,
          ),
        ),
        // A time needs a date, so it only shows with one.
        AnimatedRows(
          rows: [
            if (date != null)
              PageColumn(
                key: const ValueKey('time'),
                child: _timeSection(date, now),
              ),
          ],
        ),
      ],
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 16),
      child: Row(
        children: [
          Expanded(child: Text('New task', style: context.text.heading)),
          SizedBox(
            width: 50,
            height: AppGrid.touchTarget,
            child: KeyButton(
              onTap: () => Navigator.pop(context),
              radius: 17,
              tooltip: 'Close',
              child: const Icon(Icons.close_rounded, size: 24),
            ),
          ),
        ],
      ),
    );
  }

  Widget _titleField() {
    // The type is large already, so it follows the text size setting only up
    // to a point.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);
    final style = context.text.display(44, height: 1.08);
    final colors = context.colors;

    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) => Transform.translate(
        offset: Offset(
          math.sin(_shake.value * math.pi * 6) * 10 * (1 - _shake.value),
          0,
        ),
        child: child,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: scaler),
            child: TextField(
              controller: _title,
              focusNode: _titleFocus,
              minLines: 2,
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              // Enter starts a new line. Only the save key saves the task.
              textInputAction: TextInputAction.newline,
              onChanged: (_) {
                if (_titleIsMissing) setState(() => _titleIsMissing = false);
              },
              cursorColor: colors.mark,
              cursorWidth: 5,
              cursorRadius: const Radius.circular(3),
              style: style,
              decoration: InputDecoration.collapsed(
                hintText: 'What needs doing?',
                hintStyle: style.copyWith(
                  color: colors.text.withValues(alpha: 0.36),
                ),
              ),
            ),
          ),
          // The space is always there, so nothing moves when it is needed.
          Semantics(
            liveRegion: _titleIsMissing,
            child: Text(
              _titleIsMissing ? 'Write down what it is first' : '',
              style: context.text.caption.copyWith(color: colors.dangerText),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeSection(DateTime date, DateTime now) {
    // Until there is a time, the dial stands at the next hour or at 9:00.
    final restingTime = DateUtils.isSameDay(date, now)
        ? TimeOfDay(hour: math.min(now.hour + 1, 23), minute: 0)
        : const TimeOfDay(hour: 9, minute: 0);
    final time = _time;

    return Column(
      children: [
        _SectionTitle(
          'Time',
          value: Row(
            children: [
              TextButton(
                onPressed: () => _pickTime(restingTime),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, AppGrid.touchTarget),
                  textStyle: context.text.accent.copyWith(
                    fontFamily: AppText.family,
                  ),
                ),
                child: Text(time?.format(context) ?? 'Any time'),
              ),
              if (time != null)
                Transform.translate(
                  // The icon has 12 of empty space around it.
                  offset: const Offset(12, 0),
                  child: IconButton(
                    tooltip: 'Any time',
                    onPressed: () {
                      Haptics.press();
                      setState(() => _time = null);
                    },
                    color: context.colors.textMuted,
                    iconSize: 24,
                    icon: const Icon(Icons.cancel_rounded),
                  ),
                ),
            ],
          ),
        ),
        TimeDial(
          time: time,
          restingTime: restingTime,
          onChanged: (time) => setState(() => _time = time),
        ),
      ],
    );
  }

  Widget _saveKey() {
    return PageColumn(
      child: Container(
        height: 64,
        margin: const EdgeInsets.only(bottom: 20),
        child: KeyButton(
          onTap: _save,
          style: AppSurfaces.violetKey,
          radius: 22,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Save task',
                    style: context.text.heading.copyWith(
                      color: AppColors.onPrimary,
                    ),
                  ),
                ),
                const Icon(
                  Icons.check_rounded,
                  size: 28,
                  color: AppColors.onPrimary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// The name of a section on the left, and what is chosen in it on the right.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {required this.value});

  final String text;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppGrid.touchTarget),
      child: Row(
        children: [
          Text(
            text,
            style: context.text.accent.copyWith(color: context.colors.text),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: value,
            ),
          ),
        ],
      ),
    );
  }
}
