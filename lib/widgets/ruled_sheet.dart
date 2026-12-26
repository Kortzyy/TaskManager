import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'glow_button.dart';
import 'page_column.dart';

// The sheet of ruled paper that the welcome page, the next task, and a new task
// are all written on.
//
// [pitch] is the distance between two rules. Every child is a whole number of
// rows high, which is what keeps all of the text standing on the rules.
class RuledSheet extends StatelessWidget {
  const RuledSheet({
    super.key,
    required this.pitch,
    required this.children,
    this.top = 0,
  });

  final double pitch;
  final List<Widget> children;

  // Empty space above the first row.
  final double top;

  // Within a line of text, the font's baseline is 77.5% of the way down.
  static const _baseline = 0.775;

  // How far down a row its rule is drawn: just below the text.
  static double ruleIn(double pitch) => pitch * _baseline + 8;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _RulesPainter(pitch: pitch, first: top + ruleIn(pitch)),
      child: Padding(
        padding: EdgeInsets.only(top: top),
        child: PageColumn(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

class _RulesPainter extends CustomPainter {
  const _RulesPainter({required this.pitch, required this.first});

  final double pitch;
  final double first;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = Offset.zero & size;
    final tint = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [AppColors.sheetTop, AppColors.sheetBottom],
    );
    canvas.drawRect(sheet, Paint()..shader = tint.createShader(sheet));

    // The last rule is the bottom edge of the sheet.
    final rule = Paint()..color = AppColors.rule;
    for (var y = first % pitch; y < size.height + 0.5; y += pitch) {
      final top = math.min(y, size.height - 1);
      canvas.drawRect(Rect.fromLTWH(0, top, size.width, 1), rule);
    }
  }

  @override
  bool shouldRepaint(_RulesPainter oldDelegate) =>
      pitch != oldDelegate.pitch || first != oldDelegate.first;
}

// A scrolling page that starts with a [RuledSheet]. The tint of the sheet
// continues behind the status bar.
class SheetPage extends StatelessWidget {
  const SheetPage({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return Column(
      children: [
        Container(height: safe.top, color: AppColors.sheetTop),
        Expanded(
          child: ListView(
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.only(bottom: 24 + safe.bottom),
            children: children,
          ),
        ),
      ],
    );
  }
}

// A line of text standing on a rule. Large text can take more than one row.
class SheetRow extends StatelessWidget {
  const SheetRow({
    super.key,
    required this.pitch,
    this.rows = 1,
    required this.child,
  });

  final double pitch;
  final int rows;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: pitch * rows,
      child: Baseline(
        baseline: pitch * (rows - 1 + RuledSheet._baseline),
        baselineType: TextBaseline.alphabetic,
        child: child,
      ),
    );
  }
}

// The sheet's one button. It takes up the last two rows: a rule runs behind its
// middle, and the sheet ends on the next rule.
class SheetButton extends StatelessWidget {
  const SheetButton({
    super.key,
    required this.pitch,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final double pitch;
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final aboveButton = RuledSheet.ruleIn(pitch) - pitch / 2;
    return Padding(
      padding: EdgeInsets.only(top: aboveButton, bottom: pitch / 2),
      child: SizedBox(
        height: pitch,
        child: GlowButton(
          radius: 16,
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(child: Text(label, style: AppText.heading)),
                Icon(icon, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
