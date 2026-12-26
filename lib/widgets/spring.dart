import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

// Moves a number to its new value the way a spring would. When the value
// changes halfway, the spring carries on from where it is, so quick taps never
// make anything jump.
class Spring extends StatefulWidget {
  const Spring({
    super.key,
    required this.value,
    this.from,
    this.duration = const Duration(milliseconds: 420),
    this.bounce = 0.16,
    required this.builder,
  });

  final double value;

  // Where to start the first time. Without it, the spring starts at rest.
  final double? from;
  final Duration duration;
  final double bounce;
  final Widget Function(BuildContext context, double value) builder;

  @override
  State<Spring> createState() => _SpringState();
}

class _SpringState extends State<Spring> with SingleTickerProviderStateMixin {
  late final _position = AnimationController.unbounded(
    vsync: this,
    value: widget.from ?? widget.value,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_position.value != widget.value && !_position.isAnimating) _move();
  }

  @override
  void didUpdateWidget(Spring oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _move();
  }

  void _move() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _position.value = widget.value;
      return;
    }
    _position.animateWith(
      SpringSimulation(
        SpringDescription.withDurationAndBounce(
          duration: widget.duration,
          bounce: widget.bounce,
        ),
        _position.value,
        widget.value,
        _position.velocity,
        snapToEnd: true,
      ),
    );
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _position,
    builder: (context, _) => widget.builder(context, _position.value),
  );
}
