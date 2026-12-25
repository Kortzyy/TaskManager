import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// A round checkbox with a full 48px touch target.
class TaskCheck extends StatelessWidget {
  const TaskCheck({
    super.key,
    required this.title,
    required this.isDone,
    required this.onTap,
    this.onAccent = false,
  });

  final String title;
  final bool isDone;
  final VoidCallback onTap;

  // True when the check sits on a violet card and has to be white to stand out.
  final bool onAccent;

  @override
  Widget build(BuildContext context) {
    final fill = onAccent ? Colors.white : AppColors.primary;
    return Semantics(
      label: 'Mark "$title" as done',
      checked: isDone,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDone ? fill : Colors.transparent,
                border: Border.all(
                  color: isDone
                      ? fill
                      : Colors.white.withValues(alpha: onAccent ? 0.9 : 0.4),
                  width: 2,
                ),
              ),
              child: isDone
                  ? Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: onAccent ? AppColors.primary : Colors.white,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
