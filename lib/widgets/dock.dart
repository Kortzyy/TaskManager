import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'dock_icons.dart';
import 'key_button.dart';
import 'page_column.dart';
import 'sliding_keys.dart';
import 'surface.dart';

// The navigation bar: four keys of the same size on one panel, which lines up
// with everything above it. Three open a tab, and the violet one adds a task.
class Dock extends StatelessWidget {
  const Dock({
    super.key,
    required this.index,
    required this.onSelected,
    required this.onAdd,
    required this.addKey,
    required this.today,
    required this.load,
  });

  static const labels = ['Today', 'Week', 'All'];

  static const _height = 76.0;
  static const _padding = 7.0;
  static const _gap = 6.0;
  static const _radius = 27.0;

  final int index;
  final ValueChanged<int> onSelected;
  final VoidCallback onAdd;

  // Finds the add key again, because the page for a new task grows out of it.
  final GlobalKey addKey;
  final DateTime today;
  final List<int> load;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context).bottom;
    final below = math.max(16.0, safe + 8);

    return CustomPaint(
      painter: const _Shade(),
      child: Padding(
        padding: EdgeInsets.only(top: 12, bottom: below),
        child: PageColumn(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.25,
            child: SizedBox(
              height: _height,
              child: Surface(
                style: SurfaceStyle.bar,
                radius: _radius,
                child: Material(
                  type: MaterialType.transparency,
                  child: Padding(
                    padding: const EdgeInsets.all(_padding),
                    child: Row(children: [_tabs(), _add()]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabs() {
    return Expanded(
      flex: 3,
      child: SlidingKeys(
        index: index,
        count: labels.length,
        radius: _radius - _padding,
        onSelected: onSelected,
        itemBuilder: (context, i, selected) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: DockIconView(
                icon: DockIcon.values[i],
                selected: selected,
                today: today,
                load: load,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              labels[i],
              maxLines: 1,
              style: AppText.label.copyWith(
                color: selected ? AppColors.text : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _add() {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(left: _gap),
        child: KeyButton(
          key: addKey,
          onTap: onAdd,
          style: SurfaceStyle.violetKey,
          radius: _radius - _padding,
          tooltip: 'Add task',
          child: const Center(child: Icon(Icons.add_rounded, size: 32)),
        ),
      ),
    );
  }
}

// Darkens the page behind the dock, so that what scrolls past never gets in
// the way of the labels.
class _Shade extends CustomPainter {
  const _Shade();

  static const _above = 40.0;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromLTRB(0, -_above, size.width, size.height);
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.background.withValues(alpha: 0),
            AppColors.background.withValues(alpha: 0.92),
            AppColors.background,
          ],
          stops: const [0, 0.55, 0.85],
        ).createShader(area),
    );
  }

  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_Shade oldDelegate) => false;
}
