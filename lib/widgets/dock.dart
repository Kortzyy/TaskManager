import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'dock_icons.dart';
import 'page_column.dart';
import 'sliding_keys.dart';
import 'surface.dart';

// The navigation bar: four tabs of the same size on one panel, which lines up
// with everything above it.
class Dock extends StatelessWidget {
  const Dock({
    super.key,
    required this.index,
    required this.onSelected,
    required this.today,
    required this.load,
  });

  static const labels = ['Today', 'Week', 'All', 'More'];

  static const height = 76.0;

  // The space between the top of the dock and the page above it.
  static const marginTop = 12.0;

  static const _padding = 7.0;
  static const _radius = 27.0;

  final int index;
  final ValueChanged<int> onSelected;
  final DateTime today;
  final List<int> load;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context).bottom;
    final below = math.max(16.0, safe + 8);

    return CustomPaint(
      painter: _Shade(context.colors.background),
      child: Padding(
        padding: EdgeInsets.only(top: marginTop, bottom: below),
        child: PageColumn(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.25,
            child: SizedBox(
              height: height,
              child: Surface(
                style: context.surfaces.bar,
                radius: _radius,
                child: Material(
                  type: MaterialType.transparency,
                  child: Padding(
                    padding: const EdgeInsets.all(_padding),
                    child: _tabs(),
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
    return SlidingKeys(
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
            style: context.text.label.copyWith(
              color: selected ? context.colors.text : null,
            ),
          ),
        ],
      ),
    );
  }
}

// Fades the page out behind the dock, so that what scrolls past never gets in
// the way of the labels.
class _Shade extends CustomPainter {
  const _Shade(this.color);

  static const _above = 40.0;

  final Color color;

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
            color.withValues(alpha: 0),
            color.withValues(alpha: 0.92),
            color,
          ],
          stops: const [0, 0.55, 0.85],
        ).createShader(area),
    );
  }

  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_Shade oldDelegate) => color != oldDelegate.color;
}
