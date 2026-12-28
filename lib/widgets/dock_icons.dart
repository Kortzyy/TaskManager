import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

// The icons of the bottom bar show what is behind them: today's date, and how
// full the days of this week are.
enum DockIcon { today, week, all, more }

class DockIconView extends StatelessWidget {
  const DockIconView({
    super.key,
    required this.icon,
    required this.selected,
    required this.today,
    this.load = const [],
  });

  static const size = 26.0;

  final DockIcon icon;
  final bool selected;
  final DateTime today;

  // The number of tasks on each day of this week.
  final List<int> load;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: selected ? 1 : 0),
      duration: const Duration(milliseconds: 360),
      builder: (context, lit, _) => CustomPaint(
        size: const Size.square(size),
        painter: switch (icon) {
          DockIcon.today => _TodayPainter(colors, lit, today.day),
          DockIcon.week => _WeekPainter(colors, lit, selected, load),
          DockIcon.all => _AllPainter(colors, lit, selected),
          DockIcon.more => _MorePainter(colors, lit, selected),
        },
      ),
    );
  }
}

// What the painters of the icons have in common.
abstract class _IconPainter extends CustomPainter {
  const _IconPainter(this.colors, this.lit);

  final AppColors colors;

  // From 0 to 1 when the tab opens, and back when it closes.
  final double lit;

  Color get color => Color.lerp(colors.textMuted, colors.mark, lit)!;

  // The parts of an icon move one after the other. This is how far the part
  // with this number is, when each starts [delay] after the one before it.
  double partOf(int i, double delay) => (lit * 1.6 - i * delay).clamp(0.0, 1.0);

  @override
  bool shouldRepaint(_IconPainter oldDelegate) =>
      colors != oldDelegate.colors || lit != oldDelegate.lit;
}

// A calendar page with today's date on it. It fills up when it is selected.
class _TodayPainter extends _IconPainter {
  const _TodayPainter(super.colors, super.lit, this.day);

  final int day;

  @override
  void paint(Canvas canvas, Size size) {
    final page = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(2),
      const Radius.circular(7),
    );
    canvas
      ..drawRRect(
        page,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      )
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(Curves.easeOutBack.transform(lit))
      ..translate(-size.width / 2, -size.height / 2)
      ..drawRRect(page, Paint()..color = colors.mark)
      ..restore();

    final number = TextPainter(
      text: TextSpan(
        text: '$day',
        style: TextStyle(
          fontFamily: AppText.family,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
          height: 1,
          color: Color.lerp(colors.text, colors.background, lit),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // The numbers are 66% of the font size high, and stand on a baseline that
    // is 77.5% of the way down.
    const middle = 12.5 * (0.775 - 0.33);
    number
      ..paint(
        canvas,
        Offset((size.width - number.width) / 2, size.height / 2 - middle),
      )
      ..dispose();
  }

  @override
  bool shouldRepaint(_TodayPainter oldDelegate) =>
      super.shouldRepaint(oldDelegate) || day != oldDelegate.day;
}

// Seven bars, one for each day. More tasks make a higher bar.
class _WeekPainter extends _IconPainter {
  const _WeekPainter(super.colors, super.lit, this.selected, this.load);

  final bool selected;
  final List<int> load;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 2.8;
    const lowest = 6.0;
    final highest = size.height - 4;
    final step = (size.width - width) / (load.length - 1);
    for (final (i, tasks) in load.indexed) {
      // When the tab opens, the bars rise one after the other.
      final risen = selected
          ? Curves.easeOutBack.transform(partOf(i, 0.1))
          : 1.0;
      final height =
          math.min(highest, lowest + tasks * 4.0) * (0.45 + 0.55 * risen);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * step, size.height - 2 - height, width, height),
          const Radius.circular(width / 2),
        ),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_WeekPainter oldDelegate) =>
      super.shouldRepaint(oldDelegate) || load != oldDelegate.load;
}

// Three lines of a list, written from left to right.
class _AllPainter extends _IconPainter {
  const _AllPainter(super.colors, super.lit, this.selected);

  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    for (final (i, end) in const [23.0, 23.0, 15.0].indexed) {
      final written = selected ? Curves.easeOut.transform(partOf(i, 0.3)) : 1.0;
      final y = 6.0 + i * 7;
      canvas.drawLine(
        Offset(3, y),
        Offset(3 + (end - 3) * (0.2 + 0.8 * written), y),
        pen,
      );
    }
  }
}

// Three dots, which jump up one after the other.
class _MorePainter extends _IconPainter {
  const _MorePainter(super.colors, super.lit, this.selected);

  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final (i, x) in const [4.5, 13.0, 21.5].indexed) {
      final jump = selected ? math.sin(partOf(i, 0.3) * math.pi) : 0.0;
      canvas.drawCircle(Offset(x, size.height / 2 - 6 * jump), 2.6, paint);
    }
  }
}
