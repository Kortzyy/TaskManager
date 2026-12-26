import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/backdrop.dart';
import '../widgets/cross_out_text.dart';
import '../widgets/ruled_sheet.dart';

// The first page is a to-do list itself. It crosses out the habits that don't
// work, and then writes down the one that does.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  static const routeName = '/welcome';

  // The page lies on top of the home screen and is pulled up like a sheet.
  static Route<void> route() => PageRouteBuilder<void>(
        reverseTransitionDuration: const Duration(milliseconds: 520),
        pageBuilder: (_, _, _) => const WelcomeScreen(),
        transitionsBuilder: (context, animation, _, child) {
          if (MediaQuery.disableAnimationsOf(context)) {
            return FadeTransition(opacity: animation, child: child);
          }
          return SlideTransition(
            position: animation.drive(
              Tween(begin: const Offset(0, -1), end: Offset.zero)
                  .chain(CurveTween(curve: Curves.easeInOutCubic)),
            ),
            child: child,
          );
        },
      );

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  static const _habits = ['Remember it all', 'Worry about it', 'Put it off'];
  static const _answer = ['Write it', 'down'];
  static const _afterwards = 'Then cross it out';

  // Name, habits, two double-height rows for the answer, the last line, and
  // two rows for the button.
  static const _usedRows = 11;

  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
    } else if (_intro.isDismissed) {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  // How far one part of the intro has come, from 0 to 1.
  double _part(int startMs, int lengthMs) {
    final ms = _intro.value * _intro.duration!.inMilliseconds;
    return ((ms - startMs) / lengthMs).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return Scaffold(
      body: Backdrop(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final column =
                math.min(constraints.maxWidth, AppGrid.columnWidth) -
                    AppGrid.margin * 2;
            final height = constraints.maxHeight - safe.vertical;

            // The answer is as wide as the column, unless the window is too short.
            final pitch = math.min(
              _sizeToFill(column, _answer.first) * 0.48,
              math.max(AppGrid.touchTarget, height / _usedRows),
            );
            final answerSize = pitch / 0.48;
            final rows = math.max(_usedRows, height ~/ pitch);
            // The sheet ends on a rule, at the bottom of the window.
            final spare = math.max(
              0.0,
              height - (rows - 1) * pitch - RuledSheet.ruleIn(pitch),
            );

            return SingleChildScrollView(
              // When the page doesn't fit, start at the end, with the button.
              reverse: true,
              child: AnimatedBuilder(
                animation: _intro,
                builder: (context, _) => RuledSheet(
                  pitch: pitch,
                  top: safe.top + spare,
                  children: [
                    SheetRow(
                      pitch: pitch,
                      child: const Text('Task Manager', style: AppText.heading),
                    ),
                    SizedBox(height: (rows - _usedRows) * pitch),
                    Semantics(
                      container: true,
                      label: 'Write it down, then cross it out.',
                      excludeSemantics: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, habit) in _habits.indexed)
                            _habit(habit, pitch, _part(400 + i * 360, 340)),
                          _answerLines(pitch, answerSize),
                          SheetRow(
                            pitch: pitch,
                            child: Opacity(
                              opacity: _part(2850, 350),
                              child: Text(
                                _afterwards,
                                textScaler: TextScaler.noScaling,
                                style: AppText.display(pitch * 0.64, height: 1),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SheetButton(
                      pitch: pitch,
                      label: 'Start my list',
                      icon: Icons.edit_rounded,
                      onPressed: () => Navigator.pop(context),
                    ),
                    SizedBox(height: safe.bottom),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // The font size at which [text] is exactly [width] wide.
  static double _sizeToFill(double width, String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: AppText.display(100)),
      textDirection: TextDirection.ltr,
    )..layout();
    final size = 100 * width / painter.width;
    painter.dispose();
    return size;
  }

  Widget _habit(String text, double pitch, double progress) {
    return SheetRow(
      pitch: pitch,
      child: CrossOutLine(
        progress: progress,
        child: Text(
          text,
          textScaler: TextScaler.noScaling,
          style: AppText.display(pitch * 0.64, height: 1).copyWith(
            color: Color.lerp(AppColors.text, AppColors.textDone, progress),
          ),
        ),
      ),
    );
  }

  // The answer is typed letter by letter, with a cursor that blinks for a
  // moment and then stays.
  Widget _answerLines(double pitch, double size) {
    final letters = _answer.join().length;
    final typed = (_part(1700, 1000) * letters).round();
    final blink = _part(2700, 2900) * 5;
    final showCursor = blink == 5 || blink % 1 < 0.6;

    var before = 0;
    final lines = <Widget>[];
    for (final (i, line) in _answer.indexed) {
      final visible = (typed - before).clamp(0, line.length);
      final isLast = i == _answer.length - 1;
      final hasCursor =
          typed >= before && (isLast || typed < before + line.length);
      lines.add(
        SheetRow(
          pitch: pitch,
          rows: 2,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.substring(0, visible),
                softWrap: false,
                textScaler: TextScaler.noScaling,
                style: AppText.display(size, height: 1),
              ),
              if (hasCursor && showCursor)
                Container(
                  width: size * 0.07,
                  height: size * 0.84,
                  margin: EdgeInsets.only(
                    left: visible == 0 ? 0 : size * 0.06,
                    top: size * 0.04,
                  ),
                  color: AppColors.primaryLight,
                ),
            ],
          ),
        ),
      );
      before += line.length;
    }
    return Column(children: lines);
  }
}
