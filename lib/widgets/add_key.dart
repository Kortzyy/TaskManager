import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'dock.dart';
import 'key_button.dart';
import 'page_column.dart';
import 'surface.dart';

// The key that adds a task. It floats above the dock on every tab.
class AddKey extends StatelessWidget {
  const AddKey({super.key, required this.onTap});

  static const radius = 24.0;
  static const _size = 68.0;
  static const _gap = 16.0;

  final VoidCallback onTap;

  // A wide screen has free space beside the page. The key goes there, next to
  // the dock, so that it covers nothing.
  static bool fitsBeside(double screenWidth, EdgeInsets safe) =>
      PageColumn.sideFor(screenWidth) - safe.right >= _size + 2 * _gap;

  // How much the key covers at the end of a page. The pages leave this free, so
  // that no task stays hidden behind the key.
  static double coverOn(MediaQueryData media) =>
      fitsBeside(media.size.width, media.padding) ? 0 : _size + _gap;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: _size,
      // The name shows above the key, because a finger covers what is below it.
      child: TooltipTheme(
        data: TooltipTheme.of(
          context,
        ).copyWith(preferBelow: false, verticalOffset: _size / 2 + 8),
        child: KeyButton(
          onTap: onTap,
          style: SurfaceStyle.violetKey,
          radius: radius,
          tooltip: 'Add task',
          child: const Icon(Icons.add_rounded, size: 34),
        ),
      ),
    );
  }
}

// Puts the key right above the dock, where the content of the cards ends. That
// way it lines up with the checks.
class AddKeyLocation extends FloatingActionButtonLocation {
  const AddKeyLocation();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffold) {
    final width = scaffold.scaffoldSize.width;
    final side = PageColumn.sideFor(width);
    if (AddKey.fitsBeside(width, scaffold.minInsets)) {
      return Offset(
        width - side + AddKey._gap,
        scaffold.contentBottom +
            Dock.marginTop +
            (Dock.height - AddKey._size) / 2,
      );
    }
    return Offset(
      width - side - AppGrid.cardPadding - AddKey._size,
      scaffold.contentBottom - AddKey._gap - AddKey._size,
    );
  }
}
