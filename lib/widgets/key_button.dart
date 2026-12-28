import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'surface.dart';

// A button that behaves like the key of a keyboard: it goes down under your
// finger, clicks, and comes back up.
class KeyButton extends StatefulWidget {
  const KeyButton({
    super.key,
    required this.onTap,
    required this.child,
    this.style,
    this.radius = 18,
    this.selected,
    this.tooltip,
    this.semanticLabel,
    this.haptic = Haptics.press,
  });

  static const depth = 3.0;

  final VoidCallback onTap;
  final Widget child;
  final SurfaceStyle? style;
  final double radius;
  final bool? selected;

  // Says what the key does when it only shows an icon.
  final String? tooltip;

  // What a screen reader says instead of reading out the child.
  final String? semanticLabel;
  final VoidCallback haptic;

  @override
  State<KeyButton> createState() => _KeyButtonState();
}

class _KeyButtonState extends State<KeyButton>
    with SingleTickerProviderStateMixin {
  late final _down = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 60),
    reverseDuration: const Duration(milliseconds: 220),
  );

  @override
  void dispose() {
    _down.dispose();
    super.dispose();
  }

  // A quick tap is over before the key has moved, so the key always goes all
  // the way down before it comes back up.
  Future<void> _release() async {
    await _down.forward();
    if (mounted) await _down.reverse();
  }

  void _tap() {
    widget.haptic();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final tooltip = widget.tooltip;
    final face = AnimatedBuilder(
      animation: _down,
      builder: (context, child) {
        final down = Curves.easeOut.transform(_down.value);
        return Transform.translate(
          offset: Offset(0, KeyButton.depth * down),
          child: Transform.scale(
            scale: 1 - 0.02 * down,
            child: Surface(
              style: widget.style ?? context.surfaces.key,
              radius: widget.radius,
              depth: KeyButton.depth * (1 - down),
              child: child,
            ),
          ),
        );
      },
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: _tap,
          onHighlightChanged: (isDown) => isDown ? _down.forward() : _release(),
          borderRadius: BorderRadius.circular(widget.radius),
          child: widget.child,
        ),
      ),
    );

    return Semantics(
      container: true,
      button: true,
      selected: widget.selected,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: widget.semanticLabel == null ? null : _tap,
      child: tooltip == null ? face : Tooltip(message: tooltip, child: face),
    );
  }
}
