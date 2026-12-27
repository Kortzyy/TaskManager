import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

// A page that grows out of the key that opens it, and shrinks back into it when
// it closes.
class ExpandRoute<T> extends PageRouteBuilder<T> {
  ExpandRoute({required this.from, required this.radius, required Widget page})
    : super(
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 340),
        pageBuilder: (_, _, _) => page,
      );

  // Where the key is on the screen, and how round its corners are.
  final Rect from;
  final double radius;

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
        builder: (context, child) =>
            _grow(constraints.biggest, animation.value, child!),
        child: child,
      ),
    );
  }

  Widget _grow(Size screen, double time, Widget child) {
    final size = Curves.easeInOutCubicEmphasized.transform(time);
    final box = Rect.lerp(from, Offset.zero & screen, size)!;
    // The violet of the key clears first, and then the page appears.
    final violet = 1 - Curves.easeOut.transform((time / 0.4).clamp(0.0, 1.0));
    final page = Curves.easeIn.transform(((time - 0.2) / 0.4).clamp(0.0, 1.0));

    return Stack(
      children: [
        IgnorePointer(
          child: ColoredBox(
            color: AppColors.background.withValues(alpha: 0.7 * size),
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
                const ColoredBox(color: AppColors.background),
                // The page keeps its full size, so its text never reflows.
                OverflowBox(
                  alignment: Alignment.topCenter,
                  minWidth: screen.width,
                  maxWidth: screen.width,
                  minHeight: screen.height,
                  maxHeight: screen.height,
                  child: Opacity(opacity: page, child: child),
                ),
                if (violet > 0)
                  IgnorePointer(
                    child: Opacity(
                      opacity: violet,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: AppColors.keyGradient,
                        ),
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
