import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'key_button.dart';

// A key as wide as the card it is on, with words on the left and an icon on the
// right.
class WideKey extends StatelessWidget {
  const WideKey({
    super.key,
    required this.label,
    required this.icon,
    this.violet = 1,
    required this.onTap,
  });

  final String label;
  final Widget icon;

  // From 0 for a plain key to 1 for a violet one.
  final double violet;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(context.colors.text, AppColors.onPrimary, violet)!;
    return KeyButton(
      onTap: onTap,
      style: SurfaceStyle.lerp(
        context.surfaces.key,
        AppSurfaces.violetKey,
        violet,
      ),
      radius: 20,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 58),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 240),
            child: Row(
              key: ValueKey(label),
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: context.text.title.copyWith(color: color),
                  ),
                ),
                const SizedBox(width: 12),
                IconTheme.merge(
                  data: IconThemeData(color: color),
                  child: icon,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
