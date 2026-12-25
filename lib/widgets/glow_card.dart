import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// A dark rounded card with a soft violet light coming from one side.
class GlowCard extends StatelessWidget {
  const GlowCard({
    super.key,
    required this.child,
    this.glowCenter = Alignment.topCenter,
    this.glowStrength = 0.38,
    this.glowRadius = 1.15,
    this.padding = const EdgeInsets.all(18),
    this.radius = 22,
    this.onTap,
  });

  final Widget child;
  final Alignment glowCenter;
  final double glowStrength;

  // Relative to the card's shorter side.
  final double glowRadius;
  final EdgeInsets padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: borderRadius,
          border: Border.all(color: AppColors.border),
          gradient: RadialGradient(
            center: glowCenter,
            radius: glowRadius,
            colors: [
              Color.lerp(AppColors.card, AppColors.primary, glowStrength)!,
              AppColors.card,
            ],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
