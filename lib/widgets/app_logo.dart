import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

// The logo: a line that comes in from the edge and becomes a tick. The app
// icons are pictures of the same drawing.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _LogoPainter());
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  // The logo is drawn on a square with this side, and scaled to size.
  static const _side = 1024.0;
  static const _square = Rect.fromLTWH(0, 0, _side, _side);

  static final _line = Path()
    ..moveTo(-90, 494)
    ..lineTo(208, 494)
    ..arcToPoint(
      const Offset(305.87, 544.57),
      radius: const Radius.circular(120),
    )
    ..lineTo(400.37, 677.78)
    ..arcToPoint(
      const Offset(474.05, 679.59),
      radius: const Radius.circular(46),
      clockwise: false,
    )
    ..lineTo(796, 270);

  static final _navy = Paint()
    ..shader = ui.Gradient.linear(
      Offset.zero,
      const Offset(921.6, _side),
      const [Color(0xFF2F2B6C), Color(0xFF1C1B44), Color(0xFF0F0F1A)],
      const [0, 0.42, 1],
    );

  static final _violet = _stroke(128)
    ..strokeCap = StrokeCap.round
    ..shader = ui.Gradient.linear(
      const Offset(0, 620),
      const Offset(840, 250),
      const [Color(0xFF5A50F2), Color(0xFF7D75FF), Color(0xFFC4C1FF)],
      const [0, 0.5, 1],
    );

  static final _glow = _stroke(128)
    ..strokeCap = StrokeCap.round
    ..color = const Color(0xBF6C63FF)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30);

  static Paint _stroke(double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / _side;
    final shape = RSuperellipse.fromRectAndRadius(
      _square,
      const Radius.circular(300),
    );
    // Lit from above, like every other raised part of the page. The clip cuts
    // off the outer half of the stroke, which leaves a rim of one pixel.
    final rim = _stroke(2 / scale)
      ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, _side), const [
        Color(0x47FFFFFF),
        Color(0x1AFFFFFF),
      ]);

    canvas
      ..save()
      ..scale(scale)
      ..clipRSuperellipse(shape)
      ..drawRect(_square, _navy)
      ..drawRSuperellipse(shape, rim)
      ..drawPath(_line, _glow)
      ..drawPath(_line, _violet)
      ..restore();
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}
