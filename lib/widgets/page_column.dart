import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

// The one column that every screen is laid out in. It is centered on wide
// windows and keeps the same margins everywhere.
class PageColumn extends StatelessWidget {
  const PageColumn({
    super.key,
    required this.child,
    this.margin = AppGrid.margin,
  });

  final Widget child;
  final double margin;

  // The space on either side of the column, for a part of a page that has to
  // leave it free by itself.
  static double sideOf(BuildContext context) =>
      sideFor(MediaQuery.sizeOf(context).width);

  // How much room there is between its margins.
  static double widthOf(BuildContext context) =>
      MediaQuery.sizeOf(context).width - 2 * sideOf(context);

  static double sideFor(double screenWidth) =>
      math.max(0, (screenWidth - AppGrid.columnWidth) / 2) + AppGrid.margin;

  @override
  Widget build(BuildContext context) {
    return Align(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppGrid.columnWidth),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: margin),
          child: child,
        ),
      ),
    );
  }
}

// The title of a tab, at the same height on every one of them, with room for
// something on either side of it.
class PageTitle extends StatelessWidget {
  const PageTitle(
    this.text, {
    super.key,
    this.heroTag,
    this.leading,
    this.trailing,
  });

  static const size = 46.0;
  static const height = 56.0;

  // The space above it, below the status bar of the phone.
  static const top = 20.0;

  final String text;
  final Object? heroTag;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final title = Text(text, maxLines: 1, style: context.text.display(size));
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: height),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 12)],
                  Semantics(
                    header: true,
                    child: heroTag == null
                        ? title
                        : Hero(
                            tag: heroTag!,
                            child: Material(
                              type: MaterialType.transparency,
                              child: title,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ],
      ),
    );
  }
}
