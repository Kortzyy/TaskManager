import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// A round checkbox with a full 48px touch target.
class TaskCheck extends StatelessWidget {
  const TaskCheck({
    super.key,
    required this.title,
    required this.isDone,
    required this.onTap,
    this.onSheet = false,
  });

  static const _size = 28.0;

  // The right margin for a row that ends in a check, so that the circle, and
  // not the empty space around it, lines up with the grid.
  static const rowEnd = AppGrid.margin - (AppGrid.touchTarget - _size) / 2;

  final String title;
  final bool isDone;
  final VoidCallback onTap;

  // True when the check sits on violet and has to be white to stand out.
  final bool onSheet;

  @override
  Widget build(BuildContext context) {
    final fill = onSheet ? Colors.white : AppColors.primary;
    return Semantics(
      label: 'Mark "$title" as done',
      checked: isDone,
      child: InkResponse(
        onTap: onTap,
        radius: AppGrid.touchTarget / 2,
        child: SizedBox.square(
          dimension: AppGrid.touchTarget,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              width: _size,
              height: _size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDone ? fill : fill.withValues(alpha: 0),
                border: Border.all(
                  color: isDone || onSheet
                      ? fill
                      : Colors.white.withValues(alpha: 0.45),
                  width: 2,
                ),
              ),
              child: isDone
                  ? Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: onSheet ? AppColors.primary : Colors.white,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
