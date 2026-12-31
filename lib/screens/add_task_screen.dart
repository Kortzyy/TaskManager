import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../utils/haptics.dart';
import '../utils/phone.dart';
import '../widgets/animated_rows.dart';
import '../widgets/backdrop.dart';
import '../widgets/day_strip.dart';
import '../widgets/expand_route.dart';
import '../widgets/key_button.dart';
import '../widgets/key_track.dart';
import '../widgets/page_column.dart';
import '../widgets/question.dart';
import '../widgets/steps_field.dart';
import '../widgets/surface.dart';
import '../widgets/time_dial.dart';

// The page for a new task, and for changing one: a title, a note, and optionally
// a checklist, a date, a time, a repeat, and a reminder. It closes with true when
// the task has been saved.
// Uses context.read() to call addTask() or editTask() without listening for
// changes, since this screen only writes to the Provider, never reads from it.
class AddTaskScreen extends StatefulWidget {
  const AddTaskScreen({super.key, required this.initialDate}) : task = null;

  AddTaskScreen.edit(Task this.task, {super.key}) : initialDate = task.date;

  static const _newTaskRoute = '/new-task';

  final DateTime? initialDate;

  // The task to change, if it isn't a new one.
  final Task? task;

  // Opens the page out of a key, and lets it land there again.
  Future<void> open(
    BuildContext context, {
    required Rect from,
    required double radius,
    required Gradient fill,
  }) async {
    final navigator = Navigator.of(context);
    // The key on the widget can ask for a new task once more. What you have
    // written so far stays.
    final isNew = task == null;
    if (isNew && ExpandRoute.isOnTop(navigator, _newTaskRoute)) return;

    final provider = context.read<TaskProvider>();
    final route = ExpandRoute<bool>(
      settings: RouteSettings(name: isNew ? _newTaskRoute : null),
      from: from,
      radius: radius,
      fill: fill,
      page: this,
    );
    navigator.push(route);
    // The phone confirms a saved task at the moment the page lands in the key.
    if (await route.completed != true) return;
    Haptics.success();
    await _askToNotify(provider.pending);
  }

  // The first time that there is something to remind you of, the phone asks if
  // the app may do that. After a refusal, the page behind the bell has a key
  // to turn the notifications on. The time after that, it asks if the reminders
  // may come while the app is closed. Two questions at once would be too much.
  static Future<void> _askToNotify(List<Task> tasks) async {
    final now = DateTime.now();
    final isUseful = tasks.any((task) => task.remindAt?.isAfter(now) ?? false);
    if (!isUseful) return;
    if (await Phone.read('asked') == null) {
      await Phone.write('asked', 'yes');
      await Phone.turnOnNotifications(orOpenSettings: false);
    } else if (await Phone.read('askedBackground') == null &&
        await Phone.canNotify() == true &&
        await Phone.canBeHeldBack() == true) {
      await Phone.write('askedBackground', 'yes');
      await Phone.askToRunInBackground();
    }
  }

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

  late final _title = TextEditingController(text: widget.task?.title);
  late final _note = TextEditingController(text: widget.task?.note);
  late final _steps = StepsController(widget.task?.steps ?? const []);
  final _titleFocus = FocusNode();
  final _noteFocus = FocusNode();
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  Animation<double>? _opening;
  late DateTime? _date = widget.initialDate;
  late TimeOfDay? _time = widget.task?.time;
  late Repeat? _repeat = widget.task?.repeat;
  late Reminder? _reminder = widget.task?.reminder;
  bool _titleIsMissing = false;

  // A new task starts with its title. The keyboard waits until the page is fully
  // open, because two things moving at once would make both of them stutter.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.task != null) return;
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
    _note.dispose();
    _steps.dispose();
    _titleFocus.dispose();
    _noteFocus.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _setDate(DateTime? date) => setState(() {
    _date = date;
    if (date != null) return;
    _time = _repeat = _reminder = null;
  });

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final initial = _date ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: initial.isBefore(today) ? initial : today,
      lastDate: DateTime(math.max(today.year, initial.year) + 5, 12, 31),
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

  // Enter goes on from the title to the note. When you paste several lines, the
  // first one is the title, and the note gets the rest.
  TextEditingValue _keepOneLine(TextEditingValue old, TextEditingValue typed) {
    final end = typed.text.indexOf('\n');
    if (end == -1) return typed;
    _noteFocus.requestFocus();
    final place = old.selection;
    if (place.isValid &&
        typed.text == old.text.replaceRange(place.start, place.end, '\n')) {
      return old;
    }
    final rest = typed.text.substring(end).trim();
    if (rest.isNotEmpty) {
      final note = [rest, if (_note.text.isNotEmpty) _note.text].join('\n');
      _note.value = TextEditingValue(
        text: note,
        selection: TextSelection.collapsed(offset: rest.length),
      );
    }
    return TextEditingValue(
      text: typed.text.substring(0, end),
      selection: TextSelection.collapsed(offset: end),
    );
  }

  // The task with everything that you have chosen so far.
  Task get _draft => (widget.task ?? const Task(id: 0, title: '')).edited(
    '',
    date: _date,
    time: _time,
    repeat: _repeat,
    reminder: _reminder,
  );

  // Whether closing the page would lose something that you have typed or changed.
  bool get _hasChanges {
    final task = widget.task;
    if (task == null) {
      return '${_title.text}${_note.text}'.trim().isNotEmpty ||
          _steps.steps.isNotEmpty;
    }
    return _title.text != task.title ||
        _note.text != task.note ||
        !listEquals(_steps.steps, task.steps) ||
        _date != task.date ||
        _time != task.time ||
        _repeat != task.repeat ||
        _draft.wantedReminder != task.wantedReminder;
  }

  Future<void> _close() async {
    if (_hasChanges && !await _askToDiscard()) return;
    if (mounted) Navigator.pop(context);
  }

  Future<bool> _askToDiscard() => askBeforeLosing(
    context,
    widget.task == null ? 'Discard this task?' : 'Discard your changes?',
    yes: 'Discard',
    no: 'Keep editing',
  );

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      Haptics.error();
      setState(() => _titleIsMissing = true);
      _titleFocus.requestFocus();
      if (!MediaQuery.disableAnimationsOf(context)) _shake.forward(from: 0);
      return;
    }
    // Keyboards leave a space behind the last word of a line.
    final lines = LineSplitter.split(_note.text.trim());
    final note = lines.map((line) => line.trimRight()).join('\n');
    final provider = context.read<TaskProvider>();
    if (widget.task case final task?) {
      provider.editTask(
        task.id,
        title,
        note: note,
        steps: _steps.steps,
        date: _date,
        time: _time,
        repeat: _repeat,
        reminder: _reminder,
      );
    } else {
      provider.addTask(
        title,
        note: note,
        steps: _steps.steps,
        date: _date,
        time: _time,
        repeat: _repeat,
        reminder: _reminder,
      );
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    // Going back with the phone asks the same as the close key.
    return ListenableBuilder(
      listenable: Listenable.merge([_title, _note, _steps]),
      builder: (context, page) => PopScope(
        canPop: !_hasChanges,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: page!,
      ),
      // With a messenger of its own, the Undo of the page behind this one
      // doesn't come along and cover the save key.
      child: ScaffoldMessenger(child: _page()),
    );
  }

  Widget _page() {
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
    final draft = _draft;

    return Column(
      children: [
        PageColumn(child: _header()),
        PageColumn(child: _titleField()),
        const SizedBox(height: 8),
        PageColumn(child: _noteField()),
        const SizedBox(height: 8),
        PageColumn(
          child: StepsField(controller: _steps, style: _wordsStyle),
        ),
        const SizedBox(height: 16),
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
        // The other choices need a date, so they only show with one.
        AnimatedRows(
          rows: [
            if (date != null)
              PageColumn(
                key: const ValueKey('time'),
                child: Column(
                  children: [
                    _timeSection(date, now),
                    const SizedBox(height: 16),
                    _repeatSection(date, draft),
                    const SizedBox(height: 16),
                    _reminderSection(draft, now),
                  ],
                ),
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
          Expanded(
            child: Text(
              widget.task == null ? 'New task' : 'Edit task',
              style: context.text.heading,
            ),
          ),
          SizedBox(
            width: 50,
            height: AppGrid.touchTarget,
            child: KeyButton(
              onTap: _close,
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
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              // This gives the keyboard an Enter key. Only the save key saves
              // the task.
              textInputAction: TextInputAction.newline,
              inputFormatters: [TextInputFormatter.withFunction(_keepOneLine)],
              onChanged: (_) {
                if (_titleIsMissing) setState(() => _titleIsMissing = false);
              },
              cursorColor: colors.mark,
              cursorWidth: 5,
              cursorRadius: const Radius.circular(3),
              style: style,
              decoration: InputDecoration.collapsed(
                hintText: 'Title',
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
              _titleIsMissing ? 'Give the task a title first' : '',
              style: context.text.caption.copyWith(color: colors.dangerText),
            ),
          ),
        ],
      ),
    );
  }

  // Of everything that you write below the title.
  TextStyle get _wordsStyle => context.text.title.copyWith(
    fontSize: 17,
    height: 1.4,
    fontWeight: FontWeight.w500,
  );

  Widget _noteField() {
    final style = _wordsStyle;
    return Surface(
      style: context.surfaces.track,
      radius: 20,
      child: TextField(
        controller: _note,
        focusNode: _noteFocus,
        minLines: 3,
        maxLines: null,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.newline,
        cursorColor: context.colors.mark,
        style: style,
        decoration: InputDecoration(
          hintText: 'Note',
          hintStyle: style.copyWith(color: context.colors.textFaint),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(16),
        ),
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

  Widget _repeatSection(DateTime date, Task draft) {
    final repeat = _repeat;
    return Column(
      children: [
        _SectionTitle(
          'Repeat',
          value: Text(
            repeat == null
                ? 'Never'
                : repeatLabel(repeat, date, monthDay: draft.monthDay),
            style: context.text.accent,
          ),
        ),
        KeyTrack(
          labels: ['Never', for (final repeat in Repeat.values) repeat.label],
          index: repeat == null ? 0 : repeat.index + 1,
          onSelected: (i) =>
              setState(() => _repeat = i == 0 ? null : Repeat.values[i - 1]),
        ),
      ],
    );
  }

  // The words on the right say when the reminder really comes. A key that can't
  // work any more, such as one day before a task for today, is dimmed.
  Widget _reminderSection(Task draft, DateTime now) {
    final saved = draft.savedAt(now);
    final next = saved.nextReminder(now);
    final wanted = draft.wantedReminder;
    final isPossible = draft.canHave(wanted, now) || saved.snoozedTo != null;
    final chosen = switch (next) {
      null => Reminder.none,
      _ => isPossible ? wanted : Reminder.onTime,
    };
    return Column(
      children: [
        _SectionTitle(
          'Reminder',
          value: Text(
            snoozeLabel(context, saved, now) ??
                switch (next) {
                  final next? => dayAndTime(
                    context,
                    next,
                    TimeOfDay.fromDateTime(next),
                    now,
                  ),
                  null when wanted != Reminder.none && _time == null =>
                    'Choose a time first',
                  null => 'None',
                },
            style: context.text.accent,
          ),
        ),
        KeyTrack(
          labels: [for (final reminder in Reminder.values) reminder.label],
          canSelect: (i) => draft.canHave(Reminder.values[i], now),
          index: chosen.index,
          onSelected: (i) => setState(() => _reminder = Reminder.values[i]),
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
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      widget.task == null ? 'Save task' : 'Save changes',
                      style: context.text.heading.copyWith(
                        color: AppColors.onPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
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
