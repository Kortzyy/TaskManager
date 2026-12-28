import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'surface.dart';

// Sets a time in steps of a quarter of an hour, by pulling a scale past a
// needle like on an old radio. Every quarter ticks, and every hour clicks.
class TimeDial extends StatefulWidget {
  const TimeDial({
    super.key,
    required this.time,
    required this.restingTime,
    required this.onChanged,
  });

  // Null when the task has no time. The dial is dimmed then.
  final TimeOfDay? time;

  // Where the dial stands until you touch it.
  final TimeOfDay restingTime;
  final ValueChanged<TimeOfDay> onChanged;

  @override
  State<TimeDial> createState() => _TimeDialState();
}

class _TimeDialState extends State<TimeDial> {
  static const _stepWidth = 14.0;
  static const _minutesPerStep = 15;
  static const _lastStep = 24 * 60 ~/ _minutesPerStep - 1;

  late final _scroll = ScrollController(
    initialScrollOffset: _offsetOf(widget.time ?? widget.restingTime),
  );
  late int _step = (_scroll.initialScrollOffset / _stepWidth).round();

  // False while the dial turns by itself to a time that was set elsewhere.
  bool _isTurnedByHand = false;

  static double _offsetOf(TimeOfDay time) =>
      (time.hour * 60 + time.minute) / _minutesPerStep * _stepWidth;

  static TimeOfDay _timeAt(int step) => TimeOfDay(
    hour: step * _minutesPerStep ~/ 60,
    minute: step * _minutesPerStep % 60,
  );

  @override
  void didUpdateWidget(TimeDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    final time = widget.time;
    if (time == null || time == oldWidget.time || _isTurnedByHand) return;
    final offset = _offsetOf(time);
    _step = (offset / _stepWidth).round().clamp(0, _lastStep);
    if ((_scroll.offset - offset).abs() < 1) return;
    _scroll.animateTo(
      offset,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification scroll) {
    if (scroll is ScrollStartNotification) {
      _isTurnedByHand = scroll.dragDetails != null;
    } else if (scroll is ScrollUpdateNotification && _isTurnedByHand) {
      final step = (scroll.metrics.pixels / _stepWidth).round().clamp(
        0,
        _lastStep,
      );
      if (step != _step) _turnTo(step);
    } else if (scroll is ScrollEndNotification) {
      _isTurnedByHand = false;
    }
    return true;
  }

  void _turnTo(int step) {
    final isHour = step * _minutesPerStep % 60 == 0;
    isHour ? Haptics.press() : Haptics.tick();
    _step = step;
    widget.onChanged(_timeAt(step));
  }

  // For screen readers, which turn the dial one step at a time.
  VoidCallback? _stepBy(int steps) {
    final next = _step + steps;
    if (next < 0 || next > _lastStep) return null;
    return () => _turnTo(next);
  }

  @override
  Widget build(BuildContext context) {
    final track = context.surfaces.track;
    String label(int step) => _timeAt(step.clamp(0, _lastStep)).format(context);

    return Semantics(
      container: true,
      slider: true,
      label: 'Time',
      value: widget.time?.format(context) ?? 'Any time',
      increasedValue: label(_step + 1),
      decreasedValue: label(_step - 1),
      onIncrease: _stepBy(1),
      onDecrease: _stepBy(-1),
      excludeSemantics: true,
      child: SizedBox(
        height: 92,
        child: Surface(
          style: track,
          radius: 24,
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              children: [
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: widget.time == null ? 0 : 1),
                    duration: const Duration(milliseconds: 220),
                    builder: (context, lit, _) => CustomPaint(
                      painter: _ScalePainter(
                        colors: context.colors,
                        gap: Color.lerp(
                          track.fill.colors.first,
                          track.fill.colors.last,
                          0.65,
                        )!,
                        scroll: _scroll,
                        lit: lit,
                        hours24: MediaQuery.alwaysUse24HourFormatOf(context),
                        scaler: MediaQuery.textScalerOf(
                          context,
                        ).clamp(maxScaleFactor: 1.2),
                      ),
                    ),
                  ),
                ),
                _scrollArea(constraints.maxWidth),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Empty, because the painter draws the scale. This only takes the touches.
  Widget _scrollArea(double width) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: ScrollConfiguration(
        // Lets a mouse pull the dial too.
        behavior: ScrollConfiguration.of(context).copyWith(
          scrollbars: false,
          dragDevices: PointerDeviceKind.values.toSet(),
        ),
        child: GestureDetector(
          onTap: () {
            Haptics.press();
            widget.onChanged(_timeAt(_step));
          },
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            physics: const _SnapToStep(_stepWidth),
            child: SizedBox(
              width: width + _lastStep * _stepWidth,
              height: double.infinity,
            ),
          ),
        ),
      ),
    );
  }
}

// Lets the dial run on after a flick, but only stop on a step.
class _SnapToStep extends ScrollPhysics {
  const _SnapToStep(this.stepWidth, {super.parent});

  final double stepWidth;

  @override
  _SnapToStep applyTo(ScrollPhysics? ancestor) =>
      _SnapToStep(stepWidth, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final tolerance = toleranceFor(position);
    final coasting = FrictionSimulation(0.05, position.pixels, velocity);
    final target = ((coasting.finalX / stepWidth).round() * stepWidth).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      SpringDescription.withDampingRatio(mass: 1, stiffness: 90, ratio: 1.05),
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}

class _ScalePainter extends CustomPainter {
  _ScalePainter({
    required this.colors,
    required this.gap,
    required this.scroll,
    required this.lit,
    required this.hours24,
    required this.scaler,
  }) : super(repaint: scroll);

  final AppColors colors;

  // The color around the needle.
  final Color gap;
  final ScrollController scroll;

  // 1 when a time is set, and 0 when it isn't.
  final double lit;
  final bool hours24;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    const stepWidth = _TimeDialState._stepWidth;
    final offset = scroll.hasClients
        ? scroll.offset
        : scroll.initialScrollOffset;
    final center = size.width / 2;
    final bottom = size.height - 14;
    final strength = 0.45 + 0.55 * lit;
    final mark = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    final first = math.max(0, ((offset - center) / stepWidth).ceil());
    final last = math.min(
      _TimeDialState._lastStep,
      ((offset + center) / stepWidth).floor(),
    );
    for (var step = first; step <= last; step++) {
      final x = center + step * stepWidth - offset;
      final distance = (x - center).abs();
      // The scale curves away: it fades towards the sides, and the marks near
      // the needle stand up.
      final opacity = _opacityAt(distance / center) * strength;
      final lift = math.max(0.0, 1 - distance / 46);
      final isHour = step % 4 == 0;
      final height = (isHour ? 24.0 : 12.0) + 8 * lift;
      canvas.drawLine(
        Offset(x, bottom),
        Offset(x, bottom - height),
        mark
          ..color = colors.text.withValues(
            alpha: opacity * (isHour ? 0.85 : 0.5),
          ),
      );
      if (isHour) _paintHour(canvas, step ~/ 4, x, center, strength);
    }
    _paintNeedle(canvas, center, bottom);
  }

  // From 1 at the needle to nothing at the sides, where [distance] is 1.
  static double _opacityAt(double distance) =>
      math.pow(1 - distance.clamp(0.0, 1.0), 0.8).toDouble();

  void _paintHour(
    Canvas canvas,
    int hour,
    double x,
    double center,
    double strength,
  ) {
    final text = hours24
        ? '$hour:00'
        : '${(hour + 11) % 12 + 1} ${hour < 12 ? 'AM' : 'PM'}';
    // A label is gone before its outer end would reach the side.
    const halfLabel = 26.0;
    final opacity = _opacityAt((x - center).abs() / (center - halfLabel));
    if (opacity == 0) return;

    final label = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: AppText.family,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: colors.text.withValues(alpha: opacity * strength),
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    label
      ..paint(canvas, Offset(x - label.width / 2, 14))
      ..dispose();
  }

  void _paintNeedle(Canvas canvas, double x, double bottom) {
    final needle = RRect.fromLTRBR(
      x - 2.5,
      bottom - 40,
      x + 2.5,
      bottom + 4,
      const Radius.circular(2.5),
    );
    canvas
      ..drawRRect(
        needle.inflate(2),
        Paint()
          ..color = AppColors.primary.withValues(alpha: 0.9 * lit)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      )
      ..drawRRect(needle.inflate(3), Paint()..color = gap)
      ..drawRRect(
        needle,
        Paint()..color = Color.lerp(colors.outline, colors.mark, lit)!,
      );
  }

  @override
  bool shouldRepaint(_ScalePainter oldDelegate) =>
      colors != oldDelegate.colors ||
      lit != oldDelegate.lit ||
      scroll != oldDelegate.scroll ||
      hours24 != oldDelegate.hours24 ||
      scaler != oldDelegate.scaler;
}
