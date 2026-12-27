import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

// The background of every page: near-black navy with an indigo light in the
// top-left corner. It stays in place while the page scrolls over it.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        gradient: RadialGradient(
          center: Alignment(-1.1, -1.1),
          radius: 1.1,
          colors: [AppColors.glow, AppColors.indigo, AppColors.background],
          stops: [0, 0.3, 1],
        ),
      ),
      // Taps are drawn on the nearest Material, which has to be above this box.
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}
