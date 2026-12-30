import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/reminders_provider.dart';
import '../providers/task_provider.dart';
import '../screens/notifications_screen.dart';
import '../theme/app_theme.dart';
import 'expand_route.dart';
import 'key_button.dart';

// The bell in the upper right of every tab. It rings when a reminder comes, and
// shows how many you have not seen yet. An exclamation mark says that the phone
// can block the reminders, and the page behind the bell helps with that.
class BellKey extends StatelessWidget {
  const BellKey({super.key});

  static const size = Size(50, AppGrid.touchTarget);
  static const radius = 17.0;

  @override
  Widget build(BuildContext context) {
    final fresh = context.watch<TaskProvider>().newReminders(DateTime.now());
    final areBlocked = context.watch<RemindersProvider>().areBlocked;
    final badge = switch (fresh) {
      > 9 => '9+',
      > 0 => '$fresh',
      _ => areBlocked ? '!' : null,
    };

    return SizedBox.fromSize(
      size: size,
      child: KeyButton(
        onTap: () => NotificationsScreen.open(
          context,
          from: ExpandRoute.placeOf(context),
        ),
        radius: radius,
        tooltip: 'Notifications',
        semanticLabel: [
          'Notifications',
          if (fresh > 0) '$fresh new',
          if (areBlocked) 'your phone can block them',
        ].join(', '),
        child: Stack(
          alignment: Alignment.center,
          children: [
            _Bell(fresh: fresh),
            if (badge != null)
              Positioned(top: 5, right: 5, child: _Badge(badge)),
          ],
        ),
      ),
    );
  }
}

class _Bell extends StatefulWidget {
  const _Bell({required this.fresh});

  final int fresh;

  @override
  State<_Bell> createState() => _BellState();
}

class _BellState extends State<_Bell> with SingleTickerProviderStateMixin {
  late final _ring = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didUpdateWidget(_Bell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.fresh <= oldWidget.fresh) return;
    if (!MediaQuery.disableAnimationsOf(context)) _ring.forward(from: 0);
  }

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(26),
    painter: _BellPainter(_ring, context.colors.text),
  );
}

class _BellPainter extends CustomPainter {
  _BellPainter(this.ring, this.color) : super(repaint: ring);

  final Animation<double> ring;
  final Color color;

  static final _body = Path()
    ..moveTo(4.6, 18.8)
    ..cubicTo(6.6, 16.9, 6.9, 14.6, 6.9, 11.4)
    ..cubicTo(6.9, 7.6, 9.5, 4.8, 13, 4.8)
    ..cubicTo(16.5, 4.8, 19.1, 7.6, 19.1, 11.4)
    ..cubicTo(19.1, 14.6, 19.4, 16.9, 21.4, 18.8)
    ..close();

  static final _clapper = Path()
    ..moveTo(10.6, 22)
    ..quadraticBezierTo(13, 23.9, 15.4, 22);

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // The bell swings to and fro, less and less, and the clapper comes after it.
    double swingAt(double time) =>
        math.sin(time * math.pi * 6) * (1 - time) * 0.32;

    void draw(Path path, double angle) => canvas
      ..save()
      ..translate(size.width / 2, 3)
      ..rotate(angle)
      ..translate(-size.width / 2, -3)
      ..drawPath(path, pen)
      ..restore();

    final time = ring.isAnimating ? ring.value : 1.0;
    draw(_body, swingAt(time));
    draw(_clapper, swingAt(math.max(0, time - 0.08)) * 1.3);
  }

  @override
  bool shouldRepaint(_BellPainter oldDelegate) => color != oldDelegate.color;
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        gradient: AppSurfaces.violetDay.fill,
        borderRadius: BorderRadius.circular(9),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        textScaler: TextScaler.noScaling,
        style: context.text.label.copyWith(
          fontSize: 11.5,
          height: 1,
          fontWeight: FontWeight.w700,
          color: AppColors.onPrimary,
        ),
      ),
    );
  }
}
