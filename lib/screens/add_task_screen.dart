import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../widgets/page_column.dart';
import '../widgets/ruled_sheet.dart';

// Collects a title and an optional date and time. The title is written on the
// same sheet, in the same place, as the next task on the Today tab.
// Uses context.read() to call addTask() without listening for changes,
// since this screen only writes to the Provider, never reads from it.
class AddTaskScreen extends StatefulWidget {
  const AddTaskScreen({super.key, required this.initialDate});

  final DateTime initialDate;

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen> {
  static const _pitch = 48.0;
  static const _titleSize = 44.0;

  final _title = TextEditingController();
  final _titleFocus = FocusNode();
  late DateTime? _date = widget.initialDate;
  TimeOfDay? _time;
  bool _titleIsMissing = false;

  @override
  void dispose() {
    _title.dispose();
    _titleFocus.dispose();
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

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null && mounted) setState(() => _time = picked);
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _titleIsMissing = true);
      _titleFocus.requestFocus();
      return;
    }
    context.read<TaskProvider>().addTask(title, date: _date, time: _time);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final tomorrow = addDays(today, 1);
    final date = _date;
    final isOtherDate = date != null &&
        !DateUtils.isSameDay(date, today) &&
        !DateUtils.isSameDay(date, tomorrow);

    return Scaffold(
      // The violet of the sheet continues behind the status bar.
      backgroundColor: AppColors.primary,
      body: SafeArea(
        left: false,
        right: false,
        bottom: false,
        child: Material(
          color: AppColors.background,
          child: ListView(
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.only(
              bottom: 24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              _sheet(now),
              const _Heading('Day'),
              _ChoiceRow(
                _Choice(
                  label: 'Today',
                  selected: DateUtils.isSameDay(date, today),
                  onTap: () => _setDate(today),
                ),
                _Choice(
                  label: 'Tomorrow',
                  selected: DateUtils.isSameDay(date, tomorrow),
                  onTap: () => _setDate(tomorrow),
                ),
              ),
              const SizedBox(height: 10),
              _ChoiceRow(
                _Choice(
                  label: isOtherDate ? shortDate(date, now) : 'Pick a date',
                  selected: isOtherDate,
                  onTap: _pickDate,
                ),
                _Choice(
                  label: 'No date',
                  selected: date == null,
                  onTap: () => _setDate(null),
                ),
              ),
              // A time needs a date, so it only shows once there is one.
              if (date != null) ...[
                const _Heading('Time'),
                _ChoiceRow(
                  _Choice(
                    label: 'Any time',
                    selected: _time == null,
                    onTap: () => setState(() => _time = null),
                  ),
                  _Choice(
                    label: _time?.format(context) ?? 'Pick a time',
                    selected: _time != null,
                    onTap: _pickTime,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheet(DateTime now) {
    // The type is large already, so it follows the text size setting only up
    // to a point.
    final scaler =
        MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final fontSize = scaler.scale(_titleSize);
    final pitch = _pitch * fontSize / _titleSize;
    final style = AppText.display(_titleSize, height: pitch / fontSize);

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: RuledSheet(
        pitch: pitch,
        children: [
          SheetRow(
            pitch: pitch,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                const Expanded(child: Text('New task', style: AppText.heading)),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.text,
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerRight,
                    minimumSize: const Size(72, AppGrid.touchTarget),
                  ),
                  child: const Text('Cancel', style: AppText.heading),
                ),
              ],
            ),
          ),
          SizedBox(height: pitch),
          TextField(
            controller: _title,
            focusNode: _titleFocus,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            onChanged: (_) {
              if (_titleIsMissing) setState(() => _titleIsMissing = false);
            },
            cursorColor: AppColors.background,
            cursorWidth: 4,
            style: style,
            decoration: InputDecoration.collapsed(
              hintText: 'What needs doing?',
              hintStyle: style.copyWith(color: AppColors.indigo),
            ),
          ),
          SheetRow(
            pitch: pitch,
            child: Semantics(
              liveRegion: _titleIsMissing,
              child: Text(
                _titleIsMissing
                    ? 'Write down what it is first'
                    : dueLabel(
                        context,
                        Task(id: -1, title: '', date: _date, time: _time),
                        now,
                      ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.heading,
              ),
            ),
          ),
          SheetButton(
            pitch: pitch,
            label: 'Save task',
            icon: Icons.check_rounded,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return PageColumn(
      child: Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 12),
        child: Text(text, style: AppText.heading),
      ),
    );
  }
}

// Two choices of equal width, from margin to margin.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow(this.first, this.second);

  final _Choice first;
  final _Choice second;

  @override
  Widget build(BuildContext context) {
    return PageColumn(
      child: Row(
        children: [
          Expanded(child: first),
          const SizedBox(width: 10),
          Expanded(child: second),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.primary : AppColors.card,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.heading,
            ),
          ),
        ),
      ),
    );
  }
}
