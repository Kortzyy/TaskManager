import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'key_button.dart';
import 'spring.dart';
import 'surface.dart';

// A row of equal choices with one key that slides under the chosen one. Tap a
// choice, or hold on to the key and slide it across.
class SlidingKeys extends StatefulWidget {
  const SlidingKeys({
    super.key,
    required this.index,
    required this.count,
    this.canSelect,
    required this.radius,
    required this.onSelected,
    required this.itemBuilder,
  });

  final int index;
  final int count;

  // Without this, you can select all of them.
  final bool Function(int index)? canSelect;
  final double radius;
  final ValueChanged<int> onSelected;
  final Widget Function(BuildContext context, int index, bool selected)
  itemBuilder;

  @override
  State<SlidingKeys> createState() => _SlidingKeysState();
}

class _SlidingKeysState extends State<SlidingKeys> {
  // Where the finger is, while it slides the key.
  double? _finger;

  bool _canSelect(int index) => widget.canSelect?.call(index) ?? true;

  void _select(int index) {
    if (index == widget.index || !_canSelect(index)) return;
    Haptics.tick();
    widget.onSelected(index);
  }

  void _slide(double x, double slot) {
    setState(() => _finger = x);
    _select((x / slot).floor().clamp(0, widget.count - 1));
  }

  void _letGo() => setState(() => _finger = null);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final slot = constraints.maxWidth / widget.count;
        final last = slot * (widget.count - 1);
        final finger = _finger;
        final left = finger == null
            ? widget.index * slot
            : (finger - slot / 2).clamp(0.0, last);

        return GestureDetector(
          onHorizontalDragStart: (drag) => _slide(drag.localPosition.dx, slot),
          onHorizontalDragUpdate: (drag) => _slide(drag.localPosition.dx, slot),
          onHorizontalDragEnd: (_) => _letGo(),
          onHorizontalDragCancel: _letGo,
          child: Stack(
            children: [
              Positioned.fill(
                child: Spring(
                  value: left,
                  builder: (context, left) => Align(
                    alignment: Alignment.centerLeft,
                    child: Transform.translate(
                      offset: Offset(left, 0),
                      child: SizedBox(
                        width: slot,
                        height: double.infinity,
                        child: Surface(
                          style: context.surfaces.selectedKey,
                          radius: widget.radius,
                          depth: KeyButton.depth,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < widget.count; i++)
                    Expanded(child: _item(context, i)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _item(BuildContext context, int index) {
    final selected = index == widget.index;
    final isEnabled = selected || _canSelect(index);
    return Semantics(
      container: true,
      button: true,
      enabled: isEnabled,
      selected: selected,
      child: InkWell(
        onTap: isEnabled ? () => _select(index) : null,
        borderRadius: BorderRadius.circular(widget.radius),
        child: Center(child: widget.itemBuilder(context, index, selected)),
      ),
    );
  }
}
