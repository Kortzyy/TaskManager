import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'spring.dart';

// How far along something is, as a line that gets longer with words next to it.
class ProgressLine extends StatelessWidget {
  const ProgressLine({super.key, required this.part, required this.label});

  // From 0 to 1.
  final double part;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Spring(
            value: part,
            bounce: 0,
            duration: const Duration(milliseconds: 600),
            builder: (context, part) => CustomPaint(
              size: const Size.fromHeight(6),
              painter: _LinePainter(part.clamp(0.0, 1.0), context.colors),
            ),
          ),
        ),
        const SizedBox(width: 20),
        Text(
          label,
          style: context.text.caption.copyWith(
            // Every digit is as wide as the others, so the line keeps its end
            // while they change.
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.part, this.colors);

  final double part;
  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    final track = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(track, radius),
      Paint()..color = colors.text.withValues(alpha: 0.12),
    );
    if (part == 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & Size(size.width * part, size.height),
        radius,
      ),
      Paint()
        ..shader = LinearGradient(
          colors: [AppColors.primary, colors.mark],
        ).createShader(track),
    );
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) =>
      part != oldDelegate.part || colors != oldDelegate.colors;
}
