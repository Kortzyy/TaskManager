import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

// Text that gets crossed out by hand: when [crossedOut] turns true, a line is
// drawn through it from left to right.
class CrossOutText extends StatelessWidget {
  const CrossOutText(
    this.text, {
    super.key,
    required this.crossedOut,
    required this.style,
    required this.crossedOutColor,
    required this.lineColor,
    this.maxLines = 2,
  });

  static const duration = Duration(milliseconds: 340);

  final String text;
  final bool crossedOut;
  final TextStyle style;
  final Color crossedOutColor;
  final Color lineColor;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: crossedOut ? 1 : 0),
      duration:
          MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration,
      curve: Curves.easeInOut,
      builder: (context, progress, _) => CrossOutLine(
        progress: progress,
        color: lineColor,
        child: Text(
          text,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(
            color: Color.lerp(style.color, crossedOutColor, progress),
          ),
        ),
      ),
    );
  }
}

// Draws a line through every row of the [Text] below it. As [progress] goes
// from 0 to 1, the line runs through one row after the other.
class CrossOutLine extends SingleChildRenderObjectWidget {
  const CrossOutLine({
    super.key,
    required this.progress,
    required this.color,
    required Text super.child,
  });

  final double progress;
  final Color color;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCrossOutLine(progress, color);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderCrossOutLine)
      ..progress = progress
      ..color = color;
  }
}

class _RenderCrossOutLine extends RenderProxyBox {
  _RenderCrossOutLine(this._progress, this._color);

  double _progress;
  set progress(double value) {
    if (value == _progress) return;
    _progress = value;
    markNeedsPaint();
  }

  Color _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final paragraph = child;
    if (_progress == 0 || paragraph is! RenderParagraph) return;

    // One box per row of text.
    final rows = <Rect>[];
    final selection = TextSelection(
      baseOffset: 0,
      extentOffset: paragraph.text.toPlainText().length,
    );
    for (final box in paragraph.getBoxesForSelection(selection)) {
      final rect = box.toRect();
      if (rows.isNotEmpty && (rows.last.top - rect.top).abs() < 1) {
        rows.last = rows.last.expandToInclude(rect);
      } else {
        rows.add(rect);
      }
    }
    if (rows.isEmpty) return;

    final fontSize =
        paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
    final baseline =
        paragraph.getDistanceToBaseline(TextBaseline.alphabetic) ?? 0;
    final paint = Paint()..color = _color;
    final thickness = math.max(1.5, fontSize * 0.085);

    // The line starts on the text's own edge, to keep the left margin straight,
    // and runs a little past its end, as a pen would.
    final overshoot = fontSize * 0.12;
    var left = _progress *
        rows.fold(0.0, (sum, row) => sum + row.width + overshoot);
    for (final row in rows) {
      final width = math.min(left, row.width + overshoot);
      if (width <= 0) break;
      final y = baseline + row.top - rows.first.top - fontSize * 0.26;
      context.canvas.drawRect(
        Rect.fromLTWH(row.left, y - thickness / 2, width, thickness)
            .shift(offset),
        paint,
      );
      left -= width;
    }
  }
}
