import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// The one column that every screen is laid out in. It is centered on wide
// windows and keeps the same margins everywhere.
class PageColumn extends StatelessWidget {
  const PageColumn({
    super.key,
    required this.child,
    this.start = AppGrid.margin,
    this.end = AppGrid.margin,
  });

  final Widget child;

  // The margins. A control whose touch target is larger than the part you see
  // needs a smaller margin, so that the visible part still lines up.
  final double start;
  final double end;

  @override
  Widget build(BuildContext context) {
    return Align(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppGrid.columnWidth),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.only(left: start, right: end),
          child: child,
        ),
      ),
    );
  }
}

// A hairline from margin to margin.
class ColumnLine extends StatelessWidget {
  const ColumnLine({super.key});

  @override
  Widget build(BuildContext context) =>
      PageColumn(child: Container(height: 1, color: AppColors.line));
}
