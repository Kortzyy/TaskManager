import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/backup.dart';
import '../models/task.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../utils/haptics.dart';
import '../utils/phone.dart';
import 'question.dart';
import 'task_actions.dart';
import 'wide_key.dart';

// A key that saves all tasks in a file, and one that brings them back from it.
class BackupKeys extends StatefulWidget {
  const BackupKeys({super.key});

  @override
  State<BackupKeys> createState() => _BackupKeysState();
}

class _BackupKeysState extends State<BackupKeys> {
  // The name under which the phone keeps the moment of the last backup.
  static const _name = 'backup';

  DateTime? _lastBackup;

  // What went wrong after the last tap.
  String? _problem;

  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _findLastBackup();
  }

  Future<void> _findLastBackup() async {
    final moment = await Phone.read(_name);
    if (moment == null || !mounted) return;
    setState(() => _lastBackup = DateTime.tryParse(moment));
  }

  // [work] answers with what went wrong. While you choose a file, one more tap
  // does nothing.
  Future<void> _start(Future<String?> Function() work) async {
    if (_isBusy) return;
    _isBusy = true;
    final problem = await work();
    _isBusy = false;
    if (problem != null) Haptics.error();
    if (mounted) setState(() => _problem = problem);
  }

  Future<String?> _save() async {
    final tasks = context.read<TaskProvider>().tasks;
    if (tasks.isEmpty) return 'There are no tasks to save yet.';

    final backup = Backup(tasks, savedAt: DateTime.now());
    final isSaved = await Phone.saveFile(backup.fileName, backup.toText());
    if (isSaved == null) return null;
    if (!isSaved) return "Couldn't save it there. Try another place.";

    Haptics.success();
    _lastBackup = backup.savedAt;
    await Phone.write(_name, backup.savedAt.toIso8601String());
    return null;
  }

  Future<String?> _restore() async {
    final text = await Phone.openFile();
    if (text == null || !mounted) return null;

    final Backup backup;
    try {
      backup = Backup.fromText(text);
    } on FormatException {
      return "That file isn't a backup of ToDos.";
    }
    if (backup.isTooNew) {
      return 'That backup is from version ${backup.version}. Update the app '
          'first.';
    }
    final count = countOfTasks(backup.tasks.length);
    if (backup.tasks.isEmpty) return 'That backup has $count.';

    final provider = context.read<TaskProvider>();
    final showUndo = undoMessenger(context);
    if (provider.tasks.isNotEmpty) {
      final goesOn = await askBeforeLosing(
        context,
        'Replace your tasks?',
        details:
            'This backup has $count, saved ${_labelOf(backup.savedAt)}. It '
            'replaces the ${countOfTasks(provider.tasks.length)} in the app.',
        yes: 'Replace',
        no: 'Cancel',
      );
      if (!goesOn) return null;
    }
    final undo = provider.replaceAll(backup.tasks);
    Haptics.success();
    // Time to look at the tasks before you decide.
    showUndo('Restored $count', undo, duration: const Duration(seconds: 12));
    return null;
  }

  // "today at 9:00 AM", or "Fri, Dec 25 at 9:00 AM".
  String _labelOf(DateTime moment) {
    final time = TimeOfDay.fromDateTime(moment).format(context);
    return '${inSentence(relativeDay(moment, DateTime.now()))} at $time';
  }

  @override
  Widget build(BuildContext context) {
    // This also keeps "today" right after midnight.
    context.watch<TaskProvider>();
    final text = context.text;
    final lastBackup = _lastBackup;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppGrid.cardPadding,
        20,
        AppGrid.cardPadding,
        16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('Backup', style: text.accent.copyWith(fontSize: 16)),
          ),
          const SizedBox(height: 8),
          Text(
            'Your tasks are only on this phone. Save a copy, for example in '
            'Google Drive, and you can always bring them back.',
            style: text.caption.copyWith(height: 1.45),
          ),
          const SizedBox(height: 16),
          WideKey(
            label: 'Save a backup',
            icon: const Icon(Icons.save_alt_rounded, size: 26),
            onTap: () => _start(_save),
          ),
          const SizedBox(height: 12),
          WideKey(
            label: 'Restore a backup',
            icon: const Icon(Icons.settings_backup_restore_rounded, size: 26),
            violet: 0,
            onTap: () => _start(_restore),
          ),
          const SizedBox(height: 10),
          Semantics(
            liveRegion: _problem != null || lastBackup != null,
            child: Text(
              _problem ??
                  (lastBackup == null
                      ? 'No backup yet.'
                      : 'Last backup: ${_labelOf(lastBackup)}'),
              style: text.caption,
            ),
          ),
        ],
      ),
    );
  }
}
