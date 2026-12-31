import 'dart:math' as math;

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
    this.canSelect,
    required this.index,
    required this.onSelected,
  });

  static const _radius = 20.0;
  static const _padding = 5.0;

  final List<String> labels;

  // How many tasks there are behind each choice.
  final List<int>? counts;

  // Without this, you can select all of them.
  final bool Function(int index)? canSelect;
  final int index;
  final ValueChanged<int> onSelected;

  TextSpan _words(BuildContext context, int i) => TextSpan(
    text: labels[i],
    children: [
      if (counts case final counts?)
        TextSpan(
          text: '  ${counts[i]}',
          style: TextStyle(
            color: i == index ? context.colors.accentText : null,
          ),
        ),
    ],
  );

  Color? _color(BuildContext context, int i) {
    if (i == index) return null;
    final color = context.colors.textMuted;
    final isEnabled = canSelect?.call(i) ?? true;
    return isEnabled ? color : color.withValues(alpha: 0.28);
  }

  // All choices have the same size. When the longest one doesn't fit, all of them
  // get a little smaller.
  TextStyle _style(BuildContext context, double room) {
    final style = context.text.title.copyWith(fontSize: 17);
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    );
    var widest = room;
    for (var i = 0; i < labels.length; i++) {
      painter
        ..text = TextSpan(
          style: DefaultTextStyle.of(context).style.merge(style),
          children: [_words(context, i)],
        )
        ..layout();
      widest = math.max(widest, painter.width);
    }
    painter.dispose();
    return style.copyWith(fontSize: 17 * room / widest);
  }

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
              child: LayoutBuilder(builder: _keys),
            ),
          ),
        ),
      ),
    );
  }

  Widget _keys(BuildContext context, BoxConstraints constraints) {
    const space = 4.0;
    final room = constraints.maxWidth / labels.length - space * 2;
    final style = _style(context, room);
    return SlidingKeys(
      index: index,
      count: labels.length,
      canSelect: canSelect,
      radius: _radius - _padding,
      onSelected: onSelected,
      itemBuilder: (context, i, _) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: space),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            _words(context, i),
            maxLines: 1,
            style: style.copyWith(color: _color(context, i)),
          ),
        ),
      ),
    );
  }
}
