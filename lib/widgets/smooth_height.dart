import 'package:flutter/material.dart';

// Animates changes in the height of its child, unless the device asks for less
// motion.
class SmoothHeight extends StatelessWidget {
  const SmoothHeight({super.key, required this.child});

  static const duration = Duration(milliseconds: 280);
  static const curve = Curves.easeOutCubic;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSize(
      duration: duration,
      curve: curve,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}
