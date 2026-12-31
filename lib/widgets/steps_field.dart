import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'animated_rows.dart';
import 'strike_text.dart';
import 'surface.dart';
import 'task_check.dart';

// What a StepsField holds, just like a TextEditingController does for a
// TextField.
class StepsController extends ChangeNotifier {
  StepsController(List<TaskStep> steps) {
    for (final step in steps) {
      _lines.add(_newLine(step.text, isDone: step.isDone));
    }
  }

  final List<_Line> _lines = [];

  // These still show for a moment, while they close.
  final List<_Line> _removed = [];

  // Everything that has words in it.
  List<TaskStep> get steps => [
    for (final line in _lines)
      if (line.words.text.trim() case final text when text.isNotEmpty)
        (text: text, isDone: line.isDone),
  ];

  _Line _newLine(String text, {bool isDone = false}) =>
      _Line(text, isDone: isDone)..words.addListener(notifyListeners);

  // Goes on in a new line at the end, or in the last one if that is still empty.
  void _add() {
    if (_lines.isEmpty || _lines.last.words.text.isNotEmpty) {
      _lines.add(_newLine(''));
      notifyListeners();
    }
    _lines.last.focus.requestFocus();
  }

  void _toggle(_Line line) {
    line.isDone = !line.isDone;
    notifyListeners();
  }

  void _remove(_Line line) {
    line.focus.unfocus();
    _lines.remove(line);
    _removed.add(line);
    notifyListeners();
  }

  // Enter goes on in a new line, and when you paste several lines, each of them
  // becomes a step. Enter in an empty line ends the list there.
  TextEditingValue _keepOneLine(_Line line, TextEditingValue typed) {
    final [first, ...others] = typed.text.split('\n');
    if (others.isEmpty) return typed;
    if (typed.text.trim().isEmpty) {
      _remove(line);
      return TextEditingValue.empty;
    }
    final texts = others.where((text) => text.trim().isNotEmpty).toList();
    if (texts.isEmpty) texts.add('');
    final added = [for (final text in texts) _newLine(text)];
    // Enter in front of the words moves them down, along with their check mark.
    if (first.trim().isEmpty) {
      added.first.isDone = line.isDone;
      line.isDone = false;
    }
    _lines.insertAll(_lines.indexOf(line) + 1, added);
    notifyListeners();

    // The cursor stays between the same letters.
    final cursor =
        typed.selection.extentOffset - typed.text.lastIndexOf('\n') - 1;
    added.last
      ..words.selection = TextSelection.collapsed(
        offset: others.last == texts.last && cursor >= 0
            ? cursor
            : texts.last.length,
      )
      ..focus.requestFocus();
    return TextEditingValue(
      text: first,
      selection: TextSelection.collapsed(offset: first.length),
    );
  }

  @override
  void dispose() {
    for (final line in [..._lines, ..._removed]) {
      line.dispose();
    }
    super.dispose();
  }
}

class _Line {
  _Line(String text, {required this.isDone})
    : words = TextEditingController(text: text);

  final TextEditingController words;
  final focus = FocusNode();
  bool isDone;

  void dispose() {
    words.dispose();
    focus.dispose();
  }
}

// The checklist on the page of a task. Every step is a line of its own.
class StepsField extends StatelessWidget {
  const StepsField({super.key, required this.controller, required this.style});

  // Above and below the words of a step.
  static const _space = 12.0;

  final StepsController controller;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Surface(
      style: context.surfaces.track,
      radius: 20,
      child: Material(
        type: MaterialType.transparency,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedRows(
                rows: [
                  for (final line in controller._lines)
                    KeyedSubtree(
                      key: ObjectKey(line),
                      child: _step(context, line),
                    ),
                ],
              ),
              _addKey(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _step(BuildContext context, _Line line) {
    final colors = context.colors;
    final text = line.words.text;
    // The buttons are in the middle of the first line.
    final height = math.max(
      AppGrid.touchTarget,
      MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height! +
          _space * 2,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: height,
          child: Center(
            child: TaskCheck(
              title: text.isEmpty ? 'this step' : text,
              isDone: line.isDone,
              strike: line.isDone ? Strike.done : Strike.none,
              size: CheckCircle.small,
              onTap: () {
                Haptics.tick();
                controller._toggle(line);
              },
            ),
          ),
        ),
        Expanded(
          child: TextField(
            controller: line.words,
            focusNode: line.focus,
            maxLines: null,
            textCapitalization: TextCapitalization.sentences,
            // This gives the keyboard an Enter key.
            textInputAction: TextInputAction.newline,
            inputFormatters: [
              TextInputFormatter.withFunction(
                (_, typed) => controller._keepOneLine(line, typed),
              ),
            ],
            cursorColor: colors.mark,
            style: line.isDone
                ? style.copyWith(
                    color: colors.textFaint,
                    decoration: TextDecoration.lineThrough,
                    decorationColor: colors.mark,
                    decorationThickness: 2,
                  )
                : style,
            decoration: InputDecoration(
              hintText: 'Step',
              hintStyle: style.copyWith(color: colors.textFaint),
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: _space),
            ),
          ),
        ),
        SizedBox(
          height: height,
          child: Center(
            child: IconButton(
              tooltip: text.isEmpty ? 'Remove this step' : 'Remove "$text"',
              onPressed: () {
                Haptics.press();
                controller._remove(line);
              },
              color: colors.outline,
              iconSize: 20,
              icon: const Icon(Icons.close_rounded),
            ),
          ),
        ),
      ],
    );
  }

  Widget _addKey(BuildContext context) {
    final color = context.colors.textMuted;
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: () {
          Haptics.press();
          controller._add();
        },
        borderRadius: BorderRadius.circular(20),
        child: Row(
          children: [
            SizedBox.square(
              dimension: AppGrid.touchTarget,
              child: Icon(Icons.add_rounded, size: 24, color: color),
            ),
            Expanded(
              child: Text(
                controller._lines.isEmpty ? 'Add a checklist' : 'Add a step',
                style: style.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
