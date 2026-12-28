import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

// Paints a [SurfaceStyle] behind its child.
class Surface extends StatelessWidget {
  const Surface({
    super.key,
    required this.style,
    required this.radius,
    this.depth = 0,
    this.child,
  });

  final SurfaceStyle style;
  final double radius;

  // How far the surface stands out. The side is drawn below the box, so the
  // face keeps its place on the grid.
  final double depth;
  final Widget? child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _SurfacePainter(style, radius, depth), child: child);
}

class _SurfacePainter extends CustomPainter {
  const _SurfacePainter(this.style, this.radius, this.depth);

  final SurfaceStyle style;
  final double radius;
  final double depth;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final face = RRect.fromRectAndRadius(box, Radius.circular(radius));

    for (final shadow in style.shadows) {
      canvas.drawRRect(
        face.shift(shadow.offset).inflate(shadow.spreadRadius),
        shadow.toPaint(),
      );
    }
    final side = style.side;
    if (side != null && depth > 0) {
      canvas.drawRRect(face.shift(Offset(0, depth)), Paint()..color = side);
    }
    canvas.drawRRect(face, Paint()..shader = style.fill.createShader(box));
    canvas.drawRRect(face.deflate(0.5), rimPaint(box, style));
  }

  @override
  bool shouldRepaint(_SurfacePainter oldDelegate) =>
      style != oldDelegate.style ||
      radius != oldDelegate.radius ||
      depth != oldDelegate.depth;
}

// The light on the rim of a surface: bright at the top, and gone halfway down.
Paint rimPaint(Rect box, SurfaceStyle style) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1
  ..shader = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      style.rimColor.withValues(alpha: style.rim),
      style.rimColor.withValues(alpha: style.rim * 0.25),
    ],
  ).createShader(box);
