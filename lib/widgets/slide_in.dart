import 'package:material_ui/material_ui.dart';

// Lets its child come in a little from the side when [page] changes: from the
// right when you go forward, and from the left when you go back.
class SlideIn extends StatefulWidget {
  const SlideIn({super.key, required this.page, required this.child});

  // A number or a date.
  final Comparable<Object?> page;
  final Widget child;

  @override
  State<SlideIn> createState() => _SlideInState();
}

class _SlideInState extends State<SlideIn> with SingleTickerProviderStateMixin {
  static const _distance = 28.0;

  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  int _direction = 0;

  @override
  void didUpdateWidget(SlideIn oldWidget) {
    super.didUpdateWidget(oldWidget);
    final direction = widget.page.compareTo(oldWidget.page);
    if (direction == 0 || MediaQuery.disableAnimationsOf(context)) return;
    _direction = direction;
    _move.forward(from: 0);
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _move,
      builder: (context, child) {
        final arrived = Curves.easeOutCubic.transform(_move.value);
        return Transform.translate(
          offset: Offset(_direction * _distance * (1 - arrived), 0),
          child: Opacity(opacity: arrived, child: child),
        );
      },
      child: widget.child,
    );
  }
}
