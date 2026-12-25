import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../widgets/screen_backdrop.dart';

// Collects a title and an optional date and time.
// Uses context.read() to call addTask() without listening for changes,
// since this screen only writes to the Provider, never reads from it.
class AddTaskScreen extends StatefulWidget {
  const AddTaskScreen({super.key, required this.initialDate});

  final DateTime initialDate;

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen> {
  final _title = TextEditingController();
  late DateTime? _date = widget.initialDate;
  TimeOfDay? _time;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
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
      setState(() => _error = 'Enter a title for the task.');
      return;
    }
    context.read<TaskProvider>().addTask(title, date: _date, time: _time);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    final date = _date;
    final isCustomDate = date != null &&
        !DateUtils.isSameDay(date, today) &&
        !DateUtils.isSameDay(date, tomorrow);

    return Scaffold(
      body: ScreenBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  children: [
                    Row(
                      children: [
                        IconButton.outlined(
                          tooltip: 'Back',
                          onPressed: () => Navigator.pop(context),
                          style: IconButton.styleFrom(
                            fixedSize: const Size(48, 48),
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.18),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          icon: const Icon(Icons.arrow_back_rounded, size: 20),
                        ),
                        const SizedBox(width: 16),
                        const Expanded(
                          child: Text(
                            'New task',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    TextField(
                      controller: _title,
                      autofocus: true,
                      minLines: 1,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _save(),
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      cursorColor: AppColors.primaryLight,
                      style: const TextStyle(
                        fontSize: 28,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        hintText: 'What do you need to do?',
                        hintMaxLines: 2,
                        hintStyle: TextStyle(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                        errorText: _error,
                        errorStyle: const TextStyle(fontSize: 14),
                        contentPadding: const EdgeInsets.only(bottom: 14),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        focusedBorder: const UnderlineInputBorder(
                          borderSide:
                              BorderSide(color: AppColors.primary, width: 2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 34),
                    const _SectionLabel('Date'),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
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
                        _Choice(
                          icon: Icons.calendar_today_rounded,
                          label:
                              isCustomDate ? relativeDay(date, now) : 'Pick a date',
                          selected: isCustomDate,
                          onTap: _pickDate,
                        ),
                        _Choice(
                          label: 'No date',
                          selected: date == null,
                          onTap: () => _setDate(null),
                        ),
                      ],
                    ),
                    // A time needs a date, so it only shows once there is one.
                    if (date != null) ...[
                      const SizedBox(height: 28),
                      const _SectionLabel('Time'),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _Choice(
                            label: 'Any time',
                            selected: _time == null,
                            onTap: () => setState(() => _time = null),
                          ),
                          _Choice(
                            icon: Icons.schedule_rounded,
                            label: _time?.format(context) ?? 'Pick a time',
                            selected: _time != null,
                            onTap: _pickTime,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: _SaveButton(onTap: _save),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    final color = selected ? Colors.white : AppColors.textMuted;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.primary : AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 17, color: color),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: color,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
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

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: radius,
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: const SizedBox(
              width: double.infinity,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Text(
                  'Save task',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
