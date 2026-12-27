import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'strike_text.dart';

// Lets you cross something out by dragging a finger across it. With an
// [onSwipedAway], you can also get rid of it by swiping to the left.
//
// The line follows the finger and ticks on its way. Halfway there is a click,
// and from then on you can let go: the line finishes by itself.
class CrossOut extends StatefulWidget {
  const CrossOut({
    super.key,
    required this.crossed,
    required this.onCrossed,
    this.onSwipedAway,
    this.hint,
    required this.builder,
  });

  final bool crossed;

  // Called when the line has reached the end of the text.
  final VoidCallback onCrossed;
  final VoidCallback? onSwipedAway;

  // Moves the line while nobody touches it, to show what to do.
  final Animation<double>? hint;

  // [crossOut] draws the line without a drag, for a button that does the same.
  final Widget Function(
    BuildContext context,
    Strike strike,
    VoidCallback crossOut,
  )
  builder;

  @override
  State<CrossOut> createState() => _CrossOutState();
}

enum _Drag { crossOut, swipeAway }

class _CrossOutState extends State<CrossOut> with TickerProviderStateMixin {
  static const _tickLength = 26.0;
  static const _enoughToCrossOut = 0.5;
  static const _enoughToSwipeAway = 0.35;
  static const _flingSpeed = 650.0;

  late final _line = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    value: widget.crossed ? 1 : widget.hint?.value ?? 0,
  );
  late final _held = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 140),
    reverseDuration: const Duration(milliseconds: 260),
  );
  late final AnimationController _slide;
  late final _strike = Strike(
    line: _line,
    held: _held,
    onExtent: (extent) => _extent = extent,
  );

  double _extent = 1;
  _Drag? _drag;
  int _ticks = 0;
  bool _isEnough = false;
  bool _isFinishing = false;

  // The rest of a drag doesn't count once it has finished the line.
  bool _isOver = false;

  @override
  void initState() {
    super.initState();
    _slide = AnimationController.unbounded(vsync: this);
    widget.hint?.addListener(_followHint);
  }

  @override
  void didUpdateWidget(CrossOut oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hint != oldWidget.hint) {
      oldWidget.hint?.removeListener(_followHint);
      widget.hint?.addListener(_followHint);
    }
    if (widget.crossed != oldWidget.crossed && !_isFinishing) {
      _line.animateTo(widget.crossed ? 1 : 0, curve: Curves.easeInOut);
    }
    // A deleted task that comes back slides in from where it went.
    if (_drag == null && _slide.value != 0 && !_slide.isAnimating) _slideBack();
  }

  @override
  void dispose() {
    widget.hint?.removeListener(_followHint);
    _line.dispose();
    _held.dispose();
    _slide.dispose();
    super.dispose();
  }

  void _followHint() {
    if (_drag == null && !_isFinishing && !_line.isAnimating) {
      _line.value = widget.hint!.value;
    }
  }

  void _start(DragStartDetails details) {
    _drag = null;
    _isOver = false;
    _isEnough = false;
    _ticks = (_line.value * _extent / _tickLength).floor();
  }

  void _update(DragUpdateDetails details) {
    final dx = details.delta.dx;
    if (_isOver || _isFinishing || dx == 0) return;
    // The first movement decides what the drag is for.
    if (_drag == null) {
      final drag = dx > 0 ? _Drag.crossOut : _Drag.swipeAway;
      if (drag == _Drag.crossOut && widget.crossed) return;
      if (drag == _Drag.swipeAway && widget.onSwipedAway == null) return;
      _drag = drag;
      if (drag == _Drag.crossOut) {
        _line.stop();
        _held.forward();
      }
    }
    switch (_drag!) {
      case _Drag.crossOut:
        _line.value += dx / _extent;
        final ticks = (_line.value * _extent / _tickLength).floor();
        _feel(_line.value >= _enoughToCrossOut, ticks: ticks);
        if (_line.value == 1) _finishLine();
      case _Drag.swipeAway:
        _slide.value = math.min(0, _slide.value + dx);
        _feel(-_slide.value >= context.size!.width * _enoughToSwipeAway);
    }
  }

  void _feel(bool isEnough, {int ticks = 0}) {
    if (isEnough && !_isEnough) {
      Haptics.press();
    } else if (isEnough != _isEnough || ticks != _ticks) {
      Haptics.tick();
    }
    _isEnough = isEnough;
    _ticks = ticks;
  }

  void _end(DragEndDetails details) {
    final drag = _drag;
    final speed = details.velocity.pixelsPerSecond.dx;
    _drag = null;
    switch (drag) {
      case _Drag.crossOut when _isEnough || speed > _flingSpeed:
        _finishLine();
      case _Drag.swipeAway when _isEnough || speed < -_flingSpeed:
        _swipeAway();
      case _:
        _cancel();
    }
  }

  void _cancel() {
    _drag = null;
    if (_isFinishing) return;
    _held.reverse();
    if (!widget.crossed) {
      _line.animateTo(widget.hint?.value ?? 0, curve: Curves.easeOutCubic);
    }
    if (_slide.value != 0) _slideBack();
  }

  Future<void> _finishLine() async {
    if (_isFinishing || widget.crossed) return;
    _isFinishing = true;
    _isOver = true;
    _drag = null;
    final onCrossed = widget.onCrossed;
    if (!MediaQuery.disableAnimationsOf(context)) {
      final timeLeft = _line.duration! * (1 - _line.value);
      _held.forward();
      _line.animateTo(1, duration: timeLeft, curve: Curves.easeInOut);
      // Waiting for the animation itself would take forever if you went to
      // another tab, because animations stop there.
      await Future<void>.delayed(timeLeft);
    }
    Haptics.success();
    onCrossed();
    if (!mounted) return;
    _line.value = 1;
    _held.reverse();
    _isFinishing = false;
  }

  Future<void> _swipeAway() async {
    final onSwipedAway = widget.onSwipedAway!;
    if (!MediaQuery.disableAnimationsOf(context)) {
      await _slide.animateTo(
        -context.size!.width,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    }
    onSwipedAway();
  }

  void _slideBack() => _slide.animateTo(
    0,
    duration: const Duration(milliseconds: 280),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    final content = widget.builder(context, _strike, _finishLine);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // A screen reader uses the buttons, which do the same.
      excludeFromSemantics: true,
      onHorizontalDragStart: _start,
      onHorizontalDragUpdate: _update,
      onHorizontalDragEnd: _end,
      onHorizontalDragCancel: _cancel,
      child: widget.onSwipedAway == null
          ? content
          : _SwipeAway(slide: _slide, child: content),
    );
  }
}

// Shows a bin behind the content as it slides to the left.
class _SwipeAway extends StatelessWidget {
  const _SwipeAway({required this.slide, required this.child});

  static const _binSpace = 72.0;

  final Animation<double> slide;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: slide,
      builder: (context, child) {
        final distance = -slide.value;
        final shown = (distance / _binSpace).clamp(0.0, 1.0);
        return Stack(
          children: [
            if (distance > 0)
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.only(right: AppGrid.cardPadding),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Opacity(
                      opacity: shown,
                      child: Transform.scale(
                        scale: 0.6 + 0.4 * shown,
                        child: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.danger,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Transform.translate(offset: Offset(slide.value, 0), child: child),
          ],
        );
      },
      child: child,
    );
  }
}
