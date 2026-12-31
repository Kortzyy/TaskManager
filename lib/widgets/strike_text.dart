import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

// The line through a piece of text, as it is at this moment.
class Strike {
  const Strike({required this.line, required this.held, this.onExtent});

  // A line that runs all the way through, and one that has not started, for text
  // that nobody can cross out by hand.
  static const done = Strike(
    line: kAlwaysCompleteAnimation,
    held: kAlwaysDismissedAnimation,
  );
  static const none = Strike(
    line: kAlwaysDismissedAnimation,
    held: kAlwaysDismissedAnimation,
  );

  // How far the line has come, from 0 to 1.
  final Animation<double> line;

  // 1 while the marker is being pulled along, and 0 when it is at rest.
  final Animation<double> held;

  // Reports how many pixels long the whole line is.
  final ValueChanged<double>? onExtent;
}

// Text that can be crossed out. The marker pulls a violet line through every
// row at once, and what is behind the marker fades.
class StrikeText extends StatelessWidget {
  const StrikeText(
    this.text, {
    super.key,
    required this.strike,
    required this.style,
    this.maxLines,
    this.textScaler,
    this.lead = 0,
    this.showMarker = false,
    this.gapColor,
  });

  final String text;
  final Strike strike;
  final TextStyle style;

  // Without it, the text takes as many lines as it needs.
  final int? maxLines;
  final TextScaler? textScaler;

  // How far in front of the text the line starts.
  final double lead;

  // Keeps the marker in view when nobody holds it.
  final bool showMarker;

  // The color behind the text, if that is not a card. It leaves a gap between
  // marker and letters.
  final Color? gapColor;

  @override
  Widget build(BuildContext context) => _StrikeLine(
    strike: strike,
    lead: lead,
    showMarker: showMarker,
    gapColor: gapColor ?? context.colors.card,
    colors: context.colors,
    child: Text(
      text,
      style: style,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      textScaler: textScaler,
    ),
  );
}

class _StrikeLine extends SingleChildRenderObjectWidget {
  const _StrikeLine({
    required this.strike,
    required this.lead,
    required this.showMarker,
    required this.gapColor,
    required this.colors,
    required Text super.child,
  });

  final Strike strike;
  final double lead;
  final bool showMarker;
  final Color gapColor;
  final AppColors colors;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderStrikeLine(strike, lead, showMarker, gapColor, colors);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderStrikeLine).update(
      strike,
      lead,
      showMarker,
      gapColor,
      colors,
    );
  }
}

class _RenderStrikeLine extends RenderProxyBox {
  _RenderStrikeLine(
    this._strike,
    this._lead,
    this._showMarker,
    this._gapColor,
    this._colors,
  );

  Strike _strike;
  double _lead;
  bool _showMarker;
  Color _gapColor;
  AppColors _colors;

  // One box per row of text, without the rows that are left blank, and where
  // the letters stand in the first one.
  List<Rect> _rows = const [];
  double _baseline = 0;
  double _fontSize = 0;
  double _extent = 0;

  void update(
    Strike strike,
    double lead,
    bool showMarker,
    Color gapColor,
    AppColors colors,
  ) {
    if (attached) _stopListening();
    _strike = strike;
    if (attached) _listen();
    if (lead != _lead) markNeedsLayout();
    _lead = lead;
    _showMarker = showMarker;
    _gapColor = gapColor;
    _colors = colors;
    _strike.onExtent?.call(_extent);
    markNeedsPaint();
  }

  void _listen() {
    _strike.line.addListener(markNeedsPaint);
    _strike.held.addListener(markNeedsPaint);
  }

  void _stopListening() {
    _strike.line.removeListener(markNeedsPaint);
    _strike.held.removeListener(markNeedsPaint);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _listen();
  }

  @override
  void detach() {
    _stopListening();
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    final paragraph = child;
    if (paragraph is! RenderParagraph) return;

    final rows = <Rect>[];
    final everything = TextSelection(
      baseOffset: 0,
      extentOffset: paragraph.text.toPlainText().length,
    );
    for (final box in paragraph.getBoxesForSelection(everything)) {
      final rect = box.toRect();
      if (rect.isEmpty) continue;
      if (rows.isNotEmpty && (rows.last.top - rect.top).abs() < 1) {
        rows.last = rows.last.expandToInclude(rect);
      } else {
        rows.add(rect);
      }
    }
    _rows = rows;
    _fontSize = paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
    _baseline = paragraph.getDistanceToBaseline(TextBaseline.alphabetic) ?? 0;
    final width = rows.fold(0.0, (widest, row) => math.max(widest, row.right));
    _extent = math.max(1, _lead + width + _overshoot);
    _strike.onExtent?.call(_extent);
  }

  // The line runs a little past the last letter, as a pen would.
  double get _overshoot => _fontSize * 0.14;

  // The height of the line in a row: through the middle of the small letters.
  double _middleOf(Rect row) =>
      _baseline + row.top - _rows.first.top - _fontSize * 0.27;

  @override
  void paint(PaintingContext context, Offset offset) {
    final line = _strike.line.value;
    final x = line * _extent - _lead;
    _paintText(context, offset, x);
    if (_rows.isEmpty) return;

    final canvas = context.canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    if (line > 0) _paintLines(canvas, x);
    final opacity = _showMarker ? 1.0 : _strike.held.value;
    if (opacity > 0) _paintMarker(canvas, x, opacity);
    canvas.restore();
  }

  // What the line has passed is faded, and the rest is still bright.
  void _paintText(PaintingContext context, Offset offset, double x) {
    final canvas = context.canvas;
    final area = (offset & size).inflate(_fontSize);
    final split = (offset.dx + x).clamp(area.left, area.right);
    if (x <= 0) {
      super.paint(context, offset);
      return;
    }

    if (_strike.line.value < 1) {
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(split, area.top, area.right, area.bottom));
      super.paint(context, offset);
      canvas.restore();
    }
    final passed = _strike.line.value < 1
        ? Rect.fromLTRB(area.left, area.top, split, area.bottom)
        : area;
    canvas
      ..save()
      ..clipRect(passed)
      ..saveLayer(passed, Paint()..color = const Color(0x73FFFFFF));
    super.paint(context, offset);
    canvas
      ..restore()
      ..restore();
  }

  void _paintLines(Canvas canvas, double x) {
    final thickness = math.max(1.8, _fontSize * 0.09);
    for (final row in _rows) {
      final end = math.min(x, row.right + _overshoot);
      if (end <= -_lead) continue;
      final y = _middleOf(row);
      final line = Rect.fromLTRB(
        -_lead,
        y - thickness / 2,
        end,
        y + thickness / 2,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          line,
          topRight: Radius.circular(thickness),
          bottomRight: Radius.circular(thickness),
        ),
        Paint()
          ..shader = LinearGradient(
            colors: [AppColors.primary, _colors.mark],
          ).createShader(Rect.fromLTRB(-_lead, 0, _extent - _lead, 1)),
      );
    }
  }

  // The marker is as high as one row, and stretches over all of them when it
  // is pulled along.
  void _paintMarker(Canvas canvas, double x, double opacity) {
    final held = _strike.held.value;
    final halfHeight = _fontSize * (0.44 + 0.05 * held);
    final first = _middleOf(_rows.first) - _fontSize * 0.04;
    final last = _middleOf(_rows.last) - _fontSize * 0.04;
    final width = math.max(4.0, _fontSize * 0.1);
    final marker = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        x - width / 2,
        first - halfHeight,
        x + width / 2,
        lerpDouble(first, last, held)! + halfHeight,
      ),
      Radius.circular(width / 2),
    );

    final glow = 10 + 8 * held;
    canvas.drawRRect(
      marker.inflate(2 + 3 * held),
      Paint()
        ..color = _colors.mark.withValues(alpha: 0.6 * opacity)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, glow / 2),
    );
    // Between the letters the marker needs a gap, to stand out from them.
    final gap = math.max(held, math.min(1.0, _strike.line.value * 8));
    if (gap > 0) {
      canvas.drawRRect(
        marker.inflate(math.min(5, _fontSize * 0.12) * gap),
        Paint()..color = _gapColor.withValues(alpha: opacity),
      );
    }
    canvas.drawRRect(
      marker,
      Paint()
        ..color = Color.lerp(
          _colors.mark,
          _colors.text,
          held,
        )!.withValues(alpha: opacity),
    );
  }
}
