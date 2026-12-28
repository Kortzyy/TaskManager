import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../screens/add_task_screen.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'expand_route.dart';
import 'surface.dart';
import 'task_actions.dart';

// The small buttons of a task: one that pins it, one that edits it, and one
// that deletes it.
class TaskButtons extends StatelessWidget {
  const TaskButtons({
    super.key,
    required this.task,
    this.canDelete = true,
    this.color,
  });

  static const buttonSize = Size(42, 44);
  static const _iconSize = 22.0;

  // The empty space on each side of an icon. A row that ends in one of these
  // buttons leaves it out of its margin, so that the icon is what lines up.
  static final inset = (buttonSize.width - _iconSize) / 2;

  static double widthFor(Task task) => buttonSize.width * (task.isDone ? 2 : 3);

  final Task task;
  final bool canDelete;
  final Color? color;

  void _togglePin(BuildContext context) {
    Haptics.press();
    context.read<TaskProvider>().setPinned(task.id, isPinned: !task.isPinned);
  }

  // The page grows out of the button, in the color of the card around it.
  void _edit(BuildContext button) {
    Haptics.press();
    final card = button.findAncestorWidgetOfExactType<Surface>();
    AddTaskScreen.edit(task).open(
      button,
      from: ExpandRoute.placeOf(button),
      radius: buttonSize.height / 2,
      fill: (card?.style ?? button.surfaces.panel).fill,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPinned = task.isPinned;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Pins are for what is still to be done.
        if (!task.isDone)
          _button(
            tooltip: isPinned ? 'Unpin "${task.title}"' : 'Pin "${task.title}"',
            color: isPinned ? context.colors.mark : null,
            // The pin stands up straight when it is stuck in.
            icon: AnimatedRotation(
              turns: isPinned ? 0 : 0.12,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              child: Icon(
                isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              ),
            ),
            onTap: _togglePin,
          ),
        _button(
          tooltip: 'Edit "${task.title}"',
          icon: const Icon(Icons.edit_outlined),
          onTap: _edit,
        ),
        if (canDelete)
          _button(
            tooltip: 'Delete "${task.title}"',
            icon: const Icon(Icons.delete_outline_rounded),
            onTap: (button) => deleteTask(button, task),
          ),
      ],
    );
  }

  Widget _button({
    required String tooltip,
    Color? color,
    required Widget icon,
    required void Function(BuildContext button) onTap,
  }) {
    return Builder(
      builder: (context) => IconButton(
        tooltip: tooltip,
        onPressed: () => onTap(context),
        color: color ?? this.color ?? context.colors.outline,
        iconSize: _iconSize,
        style: IconButton.styleFrom(
          fixedSize: buttonSize,
          minimumSize: buttonSize,
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: icon,
      ),
    );
  }
}
