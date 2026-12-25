import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// The page background: near-black with an indigo light in the top-left corner.
// Content is centered and kept to a readable width on tablets and desktops.
class ScreenBackdrop extends StatelessWidget {
  const ScreenBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        gradient: RadialGradient(
          center: Alignment(-1.1, -1.1),
          radius: 1.1,
          colors: [Color(0xFF2B2860), AppColors.indigo, AppColors.background],
          stops: [0, 0.3, 1],
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: child,
        ),
      ),
    );
  }
}
