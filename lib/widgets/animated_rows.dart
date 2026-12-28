import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

// A column that opens up for a new row, and closes over a row that is gone. A
// row that moves does both.
class AnimatedRows extends StatefulWidget {
  const AnimatedRows({super.key, required this.rows});

  // Every row needs a key of its own.
  final List<Widget> rows;

  @override
  State<AnimatedRows> createState() => _AnimatedRowsState();
}

class _AnimatedRowsState extends State<AnimatedRows>
    with TickerProviderStateMixin {
  late List<_Row> _rows = [for (final row in widget.rows) _add(row, isOpen: 1)];

  _Row _add(Widget child, {required double isOpen}) => _Row(
    child,
    AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      reverseDuration: const Duration(milliseconds: 240),
      value: isOpen,
    ),
  );

  @override
  void didUpdateWidget(AnimatedRows oldWidget) {
    super.didUpdateWidget(oldWidget);
    // On a tab that is hidden, rows come and go at once.
    final isVisible = TickerMode.valuesOf(context).enabled;
    // A row that is still closing opens again if it comes back.
    final before = {
      for (final row in _rows)
        if (row.isClosing) row.key: row,
      for (final row in _rows)
        if (!row.isClosing) row.key: row,
    };
    final keys = {for (final row in widget.rows) row.key};
    if (isVisible) {
      before.remove(
        _movedRow(
          from: [
            for (final row in _rows)
              if (before[row.key] == row && keys.contains(row.key)) row.key,
          ],
          to: keys.where(before.containsKey).toList(),
        ),
      );
    }

    // A closing row stays below the row that it came after.
    final closing = <Key?, List<_Row>>{};
    Key? above;
    for (final row in _rows) {
      if (before[row.key] == row && keys.contains(row.key)) {
        above = row.key;
      } else if (isVisible) {
        (closing[above] ??= []).add(row);
        _close(row);
      } else {
        row.open.dispose();
      }
    }

    _rows = [...?closing[null]];
    for (final child in widget.rows) {
      final row = before[child.key] ?? _add(child, isOpen: isVisible ? 0 : 1);
      row
        ..child = child
        ..isClosing = false
        ..open.forward();
      _rows
        ..add(row)
        ..addAll(closing[child.key] ?? const []);
    }
  }

  // The row that has a new place while all others stay in the same order.
  static Key? _movedRow({required List<Key?> from, required List<Key?> to}) {
    for (final (i, key) in to.indexed) {
      final old = from[i];
      if (key == old) continue;
      // Either this row came up, or the one that was here went down.
      return [key, old].where((moved) {
        return listEquals([...from]..remove(moved), [...to]..remove(moved));
      }).firstOrNull;
    }
    return null;
  }

  void _close(_Row row) {
    if (row.isClosing) return;
    row.isClosing = true;
    row.open.reverse().whenComplete(() {
      if (!mounted || !row.isClosing) return;
      setState(() => _rows.remove(row));
      row.open.dispose();
    });
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.open.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in _rows)
          AnimatedBuilder(
            // A row that moves is here twice for a moment.
            key: ObjectKey(row),
            animation: row.open,
            builder: (context, child) => ClipRect(
              clipBehavior: row.open.isCompleted ? Clip.none : Clip.hardEdge,
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: Curves.easeInOut.transform(row.open.value),
                child: Opacity(opacity: row.open.value, child: child),
              ),
            ),
            child: IgnorePointer(
              ignoring: row.isClosing,
              child: ExcludeSemantics(
                excluding: row.isClosing,
                child: row.child,
              ),
            ),
          ),
      ],
    );
  }
}

class _Row {
  _Row(this.child, this.open);

  Widget child;
  final AnimationController open;
  bool isClosing = false;

  Key? get key => child.key;
}
