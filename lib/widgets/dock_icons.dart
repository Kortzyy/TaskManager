import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

// The icons of the bottom bar show what is behind them: today's date, and how
// full the days of this week are.
enum DockIcon { today, week, all }

class DockIconView extends StatelessWidget {
  const DockIconView({
    super.key,
    required this.icon,
    required this.selected,
    required this.today,
    required this.load,
  });

  static const size = 26.0;

  final DockIcon icon;
  final bool selected;
  final DateTime today;

  // The number of tasks on each day of this week.
  final List<int> load;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: selected ? 1 : 0),
      duration: const Duration(milliseconds: 360),
      builder: (context, lit, _) => CustomPaint(
        size: const Size.square(size),
        painter: switch (icon) {
          DockIcon.today => _TodayPainter(lit, today.day),
          DockIcon.week => _WeekPainter(lit, selected, load),
          DockIcon.all => _AllPainter(lit, selected),
        },
      ),
    );
  }
}

Color _colorAt(double lit) =>
    Color.lerp(AppColors.textMuted, AppColors.primaryLight, lit)!;

// A calendar page with today's date on it. It fills up when it is selected.
class _TodayPainter extends CustomPainter {
  const _TodayPainter(this.lit, this.day);

  final double lit;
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
          ..color = _colorAt(lit)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      )
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(Curves.easeOutBack.transform(lit))
      ..translate(-size.width / 2, -size.height / 2)
      ..drawRRect(page, Paint()..color = AppColors.primaryLight)
      ..restore();

    final number = TextPainter(
      text: TextSpan(
        text: '$day',
        style: TextStyle(
          fontFamily: AppText.family,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
          height: 1,
          color: Color.lerp(AppColors.text, AppColors.background, lit),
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
      lit != oldDelegate.lit || day != oldDelegate.day;
}

// Seven bars, one for each day. More tasks make a higher bar.
class _WeekPainter extends CustomPainter {
  const _WeekPainter(this.lit, this.selected, this.load);

  final double lit;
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
          ? Curves.easeOutBack.transform(
              ((lit * 1.6 - i * 0.1) / 1).clamp(0.0, 1.0),
            )
          : 1.0;
      final height =
          math.min(highest, lowest + tasks * 4.0) * (0.45 + 0.55 * risen);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * step, size.height - 2 - height, width, height),
          const Radius.circular(width / 2),
        ),
        Paint()..color = _colorAt(lit),
      );
    }
  }

  @override
  bool shouldRepaint(_WeekPainter oldDelegate) =>
      lit != oldDelegate.lit || load != oldDelegate.load;
}

// Three lines of a list, written from left to right.
class _AllPainter extends CustomPainter {
  const _AllPainter(this.lit, this.selected);

  final double lit;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = _colorAt(lit)
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    for (final (i, end) in const [23.0, 23.0, 15.0].indexed) {
      final written = selected
          ? Curves.easeOut.transform(
              ((lit * 1.6 - i * 0.3) / 1).clamp(0.0, 1.0),
            )
          : 1.0;
      final y = 6.0 + i * 7;
      canvas.drawLine(
        Offset(3, y),
        Offset(3 + (end - 3) * (0.2 + 0.8 * written), y),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_AllPainter oldDelegate) => lit != oldDelegate.lit;
}
