import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// The violet gradient with a soft glow around it that marks the one main
// button of a page, and the add button.
class GlowButton extends StatelessWidget {
  const GlowButton({
    super.key,
    required this.radius,
    required this.onTap,
    required this.child,
  });

  final double radius;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    return Semantics(
      container: true,
      button: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.4),
              blurRadius: 22,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: borderRadius,
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: borderRadius,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
