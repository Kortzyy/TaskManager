import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'strike_text.dart';

// A round checkbox with a full 48px touch target.
class TaskCheck extends StatelessWidget {
  const TaskCheck({
    super.key,
    required this.title,
    required this.isDone,
    required this.strike,
    required this.onTap,
    this.size = CheckCircle.large,
  });

  // The empty space on each side of the circle. A row that ends in a check
  // leaves it out of its margin, so that the circle is what lines up.
  static const inset = (AppGrid.touchTarget - CheckCircle.large) / 2;

  final String title;
  final bool isDone;
  final Strike strike;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Mark "$title" as done',
      checked: isDone,
      child: InkResponse(
        onTap: onTap,
        radius: AppGrid.touchTarget / 2,
        child: SizedBox.square(
          dimension: AppGrid.touchTarget,
          child: Center(child: CheckCircle(strike, size: size)),
        ),
      ),
    );
  }
}

// The circle by itself. Its ring closes along with the line through the words.
class CheckCircle extends StatelessWidget {
  const CheckCircle(this.strike, {super.key, required this.size});

  // For a task, and for a step of one.
  static const large = 28.0;
  static const small = 22.0;

  final Strike strike;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _CheckPainter(strike.line, context.colors),
  );
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.line, this.colors) : super(repaint: line);

  final Animation<double> line;
  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final ring = box.deflate(1);
    final center = box.center;
    final progress = line.value;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    canvas.drawOval(ring, stroke..color = colors.outline);
    if (progress == 0) return;
    canvas.drawArc(
      ring,
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      stroke..color = colors.mark,
    );

    // Near the end the circle fills up and gets its check mark.
    final filled = ((progress - 0.7) / 0.3).clamp(0.0, 1.0);
    if (filled == 0) return;
    canvas.drawCircle(
      center,
      size.width / 2 * Curves.easeOut.transform(filled),
      Paint()..color = AppColors.primary,
    );
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(filled * size.width / CheckCircle.large)
      ..drawPath(
        Path()
          ..moveTo(-5.5, 0.5)
          ..lineTo(-1.7, 4.3)
          ..lineTo(5.7, -3.9),
        stroke
          ..color = AppColors.onPrimary
          ..strokeWidth = 2.6
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) =>
      line != oldDelegate.line || colors != oldDelegate.colors;
}
