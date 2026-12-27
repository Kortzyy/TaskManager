import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

// How a raised part of the page looks. Everything is lit from above: the top is
// a little lighter, the rim catches the light, and the shadow falls down.
class SurfaceStyle {
  const SurfaceStyle({
    required this.fill,
    this.rim = 0.13,
    this.side,
    this.shadows = const [],
  });

  final Gradient fill;

  // How bright the rim is at the top.
  final double rim;

  // The side of a key, which shows below its face until it is pressed.
  final Color? side;
  final List<BoxShadow> shadows;

  static const panel = SurfaceStyle(
    fill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF242440), Color(0xFF1A1A2C)],
    ),
  );

  static const bar = SurfaceStyle(
    fill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF292946), Color(0xFF1C1C30)],
    ),
    rim: 0.2,
    shadows: [
      BoxShadow(
        color: Color(0xB3000000),
        blurRadius: 32,
        offset: Offset(0, 14),
      ),
    ],
  );

  // Something sunk into the page, for another part to slide in.
  static const track = SurfaceStyle(
    fill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF0A0A13), Color(0xFF131322)],
    ),
    rim: 0.05,
  );

  static const key = SurfaceStyle(
    fill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF292946), Color(0xFF202037)],
    ),
    side: Color(0xFF0A0A12),
  );

  static const selectedKey = SurfaceStyle(
    fill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF40406A), Color(0xFF30304F)],
    ),
    rim: 0.24,
    side: Color(0xFF111120),
  );

  static const violetKey = SurfaceStyle(
    fill: AppColors.keyGradient,
    rim: 0.45,
    side: Color(0xFF4840C4),
    shadows: [
      BoxShadow(color: Color(0x596C63FF), blurRadius: 24, offset: Offset(0, 9)),
    ],
  );

  // A violet key with small text on it, which needs a deeper violet to be easy
  // to read.
  static const violetDay = SurfaceStyle(
    fill: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [AppColors.primary, Color(0xFF6158F0)],
    ),
    rim: 0.45,
    side: Color(0xFF4840C4),
    shadows: [
      BoxShadow(color: Color(0x596C63FF), blurRadius: 24, offset: Offset(0, 9)),
    ],
  );

  // The card at the front of the pile on the Today tab.
  static const front = SurfaceStyle(
    fill: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF3B3786), Color(0xFF27255F), Color(0xFF1F1E47)],
      stops: [0, 0.5, 1],
    ),
    rim: 0.26,
    shadows: [
      BoxShadow(
        color: Color(0x8C000000),
        blurRadius: 24,
        offset: Offset(0, 12),
      ),
    ],
  );

  // A card further back in the pile, where less light gets to.
  static SurfaceStyle behind(int cardsInFront) {
    final color = Color.lerp(
      const Color(0xFF25253F),
      AppColors.background,
      ((cardsInFront - 1) * 0.2).clamp(0.0, 0.8),
    )!;
    return SurfaceStyle(
      fill: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [color, color],
      ),
      rim: 0.1,
      shadows: const [
        BoxShadow(
          color: Color(0x73000000),
          blurRadius: 18,
          offset: Offset(0, 9),
        ),
      ],
    );
  }

  static SurfaceStyle lerp(SurfaceStyle a, SurfaceStyle b, double t) =>
      SurfaceStyle(
        fill: Gradient.lerp(a.fill, b.fill, t)!,
        rim: lerpDouble(a.rim, b.rim, t)!,
        side: Color.lerp(a.side, b.side, t),
        shadows: BoxShadow.lerpList(a.shadows, b.shadows, t)!,
      );
}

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
      canvas.drawRRect(face.shift(shadow.offset), shadow.toPaint());
    }
    final side = style.side;
    if (side != null && depth > 0) {
      canvas.drawRRect(face.shift(Offset(0, depth)), Paint()..color = side);
    }
    canvas.drawRRect(face, Paint()..shader = style.fill.createShader(box));
    canvas.drawRRect(face.deflate(0.5), rimPaint(box, style.rim));
  }

  @override
  bool shouldRepaint(_SurfacePainter oldDelegate) =>
      style != oldDelegate.style ||
      radius != oldDelegate.radius ||
      depth != oldDelegate.depth;
}

// The light on the rim of a surface: bright at the top, and gone halfway down.
Paint rimPaint(Rect box, double strength) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1
  ..shader = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.white.withValues(alpha: strength),
      Colors.white.withValues(alpha: strength * 0.25),
    ],
  ).createShader(box);
