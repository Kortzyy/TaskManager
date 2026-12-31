import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'sliding_keys.dart';
import 'surface.dart';

// A few choices in a row, on a track with a key under the chosen one.
class KeyTrack extends StatelessWidget {
  const KeyTrack({
    super.key,
    required this.labels,
    this.counts,
    required this.index,
    required this.onSelected,
  });

  static const _radius = 20.0;
  static const _padding = 5.0;

  final List<String> labels;

  // How many tasks there are behind each choice.
  final List<int>? counts;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      child: Surface(
        style: context.surfaces.track,
        radius: _radius,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(_padding),
            child: MediaQuery.withClampedTextScaling(
              // With more than two choices, there is no room to grow.
              maxScaleFactor: labels.length > 2 ? 1 : 1.4,
              child: SlidingKeys(
                index: index,
                count: labels.length,
                radius: _radius - _padding,
                onSelected: onSelected,
                itemBuilder: (context, i, selected) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  // On a narrow phone, a long word gets a little smaller.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                      TextSpan(
                        text: labels[i],
                        children: [
                          if (counts case final counts?)
                            TextSpan(
                              text: '  ${counts[i]}',
                              style: TextStyle(
                                color: selected
                                    ? context.colors.accentText
                                    : null,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      style: context.text.title.copyWith(
                        fontSize: 17,
                        color: selected ? null : context.colors.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
