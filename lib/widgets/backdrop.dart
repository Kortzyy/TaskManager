import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

// The background of every page, with a violet light in the top-left corner. It
// stays in place while the page scrolls over it.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        gradient: RadialGradient(
          center: const Alignment(-1.1, -1.1),
          radius: 1.1,
          colors: [colors.cornerGlow, colors.corner, colors.background],
          stops: const [0, 0.3, 1],
        ),
      ),
      // Taps are drawn on the nearest Material, which has to be above this box.
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}
