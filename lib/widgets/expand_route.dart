import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

// A page that grows out of the key that opens it, and shrinks back into it when
// it closes.
class ExpandRoute<T> extends PageRouteBuilder<T> {
  ExpandRoute({
    super.settings,
    required this.from,
    required this.radius,
    required this.fill,
    required Widget page,
  }) : super(
         transitionDuration: const Duration(milliseconds: 420),
         reverseTransitionDuration: const Duration(milliseconds: 340),
         pageBuilder: (_, _, _) => page,
       );

  // Where the key is on the screen, how round its corners are, and its color.
  final Rect from;
  final double radius;
  final Gradient fill;

  // Where a key is on the screen right now. While another page covers it, it can
  // be without a place. Then this is the middle of the screen.
  static Rect placeOf(BuildContext key) {
    final box = key.findRenderObject()! as RenderBox;
    if (box.hasSize) return box.localToGlobal(Offset.zero) & box.size;
    return MediaQuery.sizeOf(key).center(Offset.zero) & Size.zero;
  }

  // Whether the page on top is the one with this name.
  static bool isOnTop(NavigatorState navigator, String name) {
    var isOnTop = false;
    // This only looks at the page, and closes nothing.
    navigator.popUntil((route) {
      isOnTop = route.settings.name == name;
      return true;
    });
    return isOnTop;
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    return LayoutBuilder(
      builder: (context, constraints) => AnimatedBuilder(
        animation: animation,
        builder: (context, child) => _grow(
          constraints.biggest,
          context.colors.background,
          animation.value,
          child!,
        ),
        child: child,
      ),
    );
  }

  Widget _grow(Size screen, Color background, double time, Widget child) {
    final size = Curves.easeInOutCubicEmphasized.transform(time);
    final box = Rect.lerp(from, Offset.zero & screen, size)!;
    // The color of the key clears first, and then the page appears.
    final key = 1 - Curves.easeOut.transform((time / 0.4).clamp(0.0, 1.0));
    final page = Curves.easeIn.transform(((time - 0.2) / 0.4).clamp(0.0, 1.0));

    return Stack(
      children: [
        IgnorePointer(
          child: ColoredBox(
            color: background.withValues(alpha: 0.7 * size),
            child: const SizedBox.expand(),
          ),
        ),
        Positioned.fromRect(
          rect: box,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(lerpDouble(radius, 0, size)!),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: background),
                // The page keeps its full size, so its text never reflows.
                OverflowBox(
                  alignment: Alignment.topCenter,
                  minWidth: screen.width,
                  maxWidth: screen.width,
                  minHeight: screen.height,
                  maxHeight: screen.height,
                  child: Opacity(opacity: page, child: child),
                ),
                if (key > 0)
                  IgnorePointer(
                    child: Opacity(
                      opacity: key,
                      child: DecoratedBox(
                        decoration: BoxDecoration(gradient: fill),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
