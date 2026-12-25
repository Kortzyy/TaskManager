import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// The welcome artwork: a sphere of light points resting in a ring of ripples.
// It turns slowly, and stands still when the device asks for reduced motion.
class ParticleOrb extends StatefulWidget {
  const ParticleOrb({super.key});

  @override
  State<ParticleOrb> createState() => _ParticleOrbState();
}

class _ParticleOrbState extends State<ParticleOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 90),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _OrbPainter(_controller),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.turn) : super(repaint: turn);

  final Animation<double> turn;

  static const _levels = 8;
  static const _spherePoints = 900;
  static const _rings = 17;
  static const _pointsPerRing = 120;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width * 0.31, size.height * 0.38);
    final center = Offset(size.width / 2, size.height * 0.44);
    final angle = turn.value * 2 * math.pi;

    canvas.drawCircle(
      center,
      radius * 1.9,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.26),
            AppColors.primary.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 1.9)),
    );

    // Points are grouped by brightness so each group is a single draw call.
    final groups = List.generate(_levels, (_) => <double>[]);
    void add(double x, double y, double brightness) {
      final level = (brightness * _levels).floor().clamp(-1, _levels - 1);
      if (level < 0) return;
      groups[level]
        ..add(center.dx + x * radius)
        ..add(center.dy + y * radius);
    }

    void flush() {
      for (var level = 0; level < _levels; level++) {
        if (groups[level].isEmpty) continue;
        final strength = (level + 1) / _levels;
        canvas.drawRawPoints(
          PointMode.points,
          Float32List.fromList(groups[level]),
          Paint()
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 1.1 + strength * 1.3
            ..color = Color.lerp(
              AppColors.primary,
              const Color(0xFFD6D3FF),
              strength * strength,
            )!
                .withValues(alpha: strength),
        );
        groups[level].clear();
      }
    }

    // Ripples: flat rings seen from a low angle, dipping towards the sphere.
    for (var ring = 0; ring < _rings; ring++) {
      final t = ring / (_rings - 1);
      final r = 0.82 + t * 1.25;
      final dip = 0.96 - 0.52 * (1 - math.exp(-3.2 * t));
      for (var i = 0; i < _pointsPerRing; i++) {
        final a = 2 * math.pi * i / _pointsPerRing + angle + ring * 0.026;
        final depth = math.sin(a);
        final front = (depth + 1) / 2;
        add(
          math.cos(a) * r,
          dip + depth * r * 0.2,
          math.pow(1 - t, 1.3) * (0.3 + 0.7 * front) + 0.02,
        );
      }
    }
    flush();

    // The dark body hides the ripples behind it.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.2),
          colors: [
            AppColors.background,
            AppColors.background,
            AppColors.indigo,
          ],
          stops: [0, 0.75, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    // Sphere: evenly spread points, brightest along the rim and at the bottom.
    final golden = math.pi * (3 - math.sqrt(5));
    for (var i = 0; i < _spherePoints; i++) {
      final y = 1 - 2 * (i + 0.5) / _spherePoints;
      final r = math.sqrt(1 - y * y);
      final a = golden * i + angle;
      final z = math.sin(a) * r;
      final rim = math.pow(1 - z.abs(), 2.2).toDouble();
      add(math.cos(a) * r, y, rim * (0.4 + 0.6 * (y + 1) / 2) + 0.13);
    }
    // A dense rim makes the outline read as a glowing edge.
    for (var i = 0; i < 220; i++) {
      final a = 2 * math.pi * i / 220 + angle;
      final y = math.sin(a);
      add(math.cos(a), y, 0.3 + 0.68 * math.pow((y + 1) / 2, 1.5));
    }
    flush();
  }

  @override
  bool shouldRepaint(_OrbPainter oldDelegate) => false;
}
