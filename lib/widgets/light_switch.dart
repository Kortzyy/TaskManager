import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'spring.dart';
import 'surface.dart';

// A switch between the dark and the light mode. A round key slides from one
// side to the other, and the moon on it turns into a sun.
class LightSwitch extends StatelessWidget {
  const LightSwitch({super.key, required this.isLight});

  static const _size = Size(68, 40);
  static const _padding = 5.0;

  final bool isLight;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final knob = _size.height - _padding * 2;

    return SizedBox.fromSize(
      size: _size,
      child: Spring(
        value: isLight ? 1 : 0,
        builder: (context, on) => Surface(
          style: SurfaceStyle.lerp(
            surfaces.track,
            AppSurfaces.violetDay,
            on.clamp(0.0, 1.0),
          ),
          radius: _size.height / 2,
          child: Padding(
            padding: const EdgeInsets.all(_padding),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Transform.translate(
                offset: Offset((_size.width - _padding * 2 - knob) * on, 0),
                child: SizedBox.square(
                  dimension: knob,
                  child: Surface(
                    style: surfaces.selectedKey,
                    radius: knob / 2,
                    child: CustomPaint(
                      painter: _SkyPainter(
                        on.clamp(0.0, 1.0),
                        context.colors.accentText,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// The moon at 0, and the sun at 1.
class _SkyPainter extends CustomPainter {
  const _SkyPainter(this.day, this.color);

  final double day;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..rotate((1 - day) * -0.6);

    // The disc loses its bite and gets smaller, and then the rays come out.
    final disc = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: 8 - 3.6 * day));
    final bite = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(4.2 + 9 * day, -3.4 - 9 * day),
          radius: 6.6,
        ),
      );
    canvas.drawPath(Path.combine(PathOperation.difference, disc, bite), paint);
    final rays = ((day - 0.5) / 0.5).clamp(0.0, 1.0);
    if (rays == 0) return;
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(direction * 7.6, direction * (7.6 + 2.4 * rays), paint);
    }
  }

  @override
  bool shouldRepaint(_SkyPainter oldDelegate) =>
      day != oldDelegate.day || color != oldDelegate.color;
}
