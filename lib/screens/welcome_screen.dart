import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../widgets/app_logo.dart';
import '../widgets/backdrop.dart';
import '../widgets/cross_out.dart';
import '../widgets/key_button.dart';
import '../widgets/page_column.dart';
import '../widgets/strike_text.dart';
import '../widgets/surface.dart';
import 'today_screen.dart';

// The first page teaches the one gesture of the app. You cross out "Someday"
// with your finger, and "Today" lights up and flies to the top of the next
// page.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  static const routeName = '/welcome';

  // The page lies on top of the home screen, and fades away from it. Its words
  // go first, so that two pages of text never lie on top of each other.
  static Route<void> route() => PageRouteBuilder<void>(
    reverseTransitionDuration: const Duration(milliseconds: 620),
    pageBuilder: (_, _, _) => const WelcomeScreen(),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(
      opacity: animation.drive(
        CurveTween(curve: const Interval(0, 0.62, curve: Curves.easeOut)),
      ),
      child: child,
    ),
  );

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  static const _from = 'Someday';
  static const _to = 'Today';
  static const _rest = 0.2;
  static const _nudge = 0.36;

  // The marker comes in, and shows twice which way it wants to go.
  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5200),
  );
  late final _hint = TweenSequence([
    TweenSequenceItem(tween: ConstantTween(0.0), weight: 400),
    _glide(0, _nudge, 700),
    _glide(_nudge, _rest, 450),
    TweenSequenceItem(tween: ConstantTween(_rest), weight: 2300),
    _glide(_rest, _nudge, 500),
    _glide(_nudge, _rest, 450),
    TweenSequenceItem(tween: ConstantTween(_rest), weight: 400),
  ]).animate(_intro);

  static TweenSequenceItem<double> _glide(double a, double b, double ms) =>
      TweenSequenceItem(
        tween: Tween(
          begin: a,
          end: b,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: ms,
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

  void _start() {
    _intro.stop();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Backdrop(
        child: CrossOut(
          crossed: false,
          onCrossed: _start,
          hint: _hint,
          builder: (context, strike, crossOut) => CustomPaint(
            painter: _GlowPainter(strike.line),
            child: FadeTransition(
              opacity: ModalRoute.of(
                context,
              )!.animation!.drive(CurveTween(curve: const Interval(0.62, 1))),
              child: _content(strike, crossOut),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(Strike strike, VoidCallback crossOut) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            math.min(constraints.maxWidth, AppGrid.columnWidth) -
            AppGrid.margin * 2;
        // The words are as wide as the column, unless the window is too low.
        final size = math.min(
          _sizeToFill(width, _from),
          math.max(56.0, constraints.maxHeight * 0.2),
        );

        final padding =
            MediaQuery.paddingOf(context) +
            const EdgeInsets.symmetric(vertical: 24);

        return SingleChildScrollView(
          // When the page doesn't fit, start at the end, with the button.
          reverse: true,
          padding: padding,
          child: PageColumn(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: math.max(
                  0,
                  constraints.maxHeight - padding.vertical,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const AppLogo(size: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'ToDos',
                          style: AppText.heading.copyWith(fontSize: 24),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: _words(strike, size),
                  ),
                  SizedBox(
                    height: 64,
                    child: KeyButton(
                      onTap: crossOut,
                      style: SurfaceStyle.violetKey,
                      radius: 22,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 24),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Start today',
                                style: AppText.heading,
                              ),
                            ),
                            Icon(Icons.arrow_forward_rounded, size: 28),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _words(Strike strike, double size) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StrikeText(
          _from,
          strike: strike,
          style: AppText.display(size),
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          lead: AppGrid.margin,
          showMarker: true,
          gapColor: const Color(0xFF17172E),
        ),
        Hero(
          tag: TodayScreen.titleHero,
          flightShuttleBuilder: (_, _, _, _, _) => const _FlyingTitle(_to),
          child: Material(
            type: MaterialType.transparency,
            child: AnimatedBuilder(
              animation: strike.line,
              builder: (context, _) {
                final lit = Curves.easeInCubic.transform(strike.line.value);
                return Text(
                  _to,
                  textScaler: TextScaler.noScaling,
                  style: AppText.display(size).copyWith(
                    color: Colors.white.withValues(alpha: 0.17 + 0.83 * lit),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 28),
        Text(
          'Cross out someday,\nand start with today.',
          style: AppText.title.copyWith(
            height: 1.4,
            color: Colors.white.withValues(alpha: 0.78),
          ),
        ),
      ],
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
}

// The word on its way to the next page. It is scaled as a picture, so the
// letters keep their shape.
class _FlyingTitle extends StatelessWidget {
  const _FlyingTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.fitHeight,
    alignment: Alignment.centerLeft,
    child: Material(
      type: MaterialType.transparency,
      child: Text(
        text,
        textScaler: TextScaler.noScaling,
        style: AppText.display(96),
      ),
    ),
  );
}

// A violet light behind the words, which follows the marker and gets brighter
// on the way.
class _GlowPainter extends CustomPainter {
  _GlowPainter(this.line) : super(repaint: line);

  final Animation<double> line;

  @override
  void paint(Canvas canvas, Size size) {
    final column = math.min(size.width, AppGrid.columnWidth);
    final center = Offset(
      (size.width - column) / 2 + column * line.value,
      size.height * 0.46,
    );
    final radius = column * 0.85;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.2 + 0.2 * line.value),
            AppColors.primary.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(_GlowPainter oldDelegate) => line != oldDelegate.line;
}
