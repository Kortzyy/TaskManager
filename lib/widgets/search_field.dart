import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'surface.dart';

// A field to search the tasks. The cross at its end clears it.
class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.controller});

  final TextEditingController controller;

  void _clear() {
    Haptics.press();
    controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final style = context.text.title.copyWith(
      fontSize: 17,
      fontWeight: FontWeight.w500,
    );
    return Surface(
      style: context.surfaces.track,
      radius: 20,
      child: ValueListenableBuilder(
        valueListenable: controller,
        builder: (context, search, _) => TextField(
          controller: controller,
          autocorrect: false,
          textInputAction: TextInputAction.search,
          // The keyboard covers the results, so it closes when you touch them.
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          cursorColor: colors.mark,
          style: style,
          decoration: InputDecoration(
            hintText: 'Search tasks',
            hintStyle: style.copyWith(color: colors.textFaint),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            prefixIcon: Icon(Icons.search_rounded, color: colors.textMuted),
            suffixIcon: search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear the search',
                    onPressed: _clear,
                    color: colors.textMuted,
                    icon: const Icon(Icons.cancel_rounded),
                  ),
          ),
        ),
      ),
    );
  }
}
