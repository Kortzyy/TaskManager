import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

// How a raised part of the page looks. Everything is lit from above: the top is
// a little lighter, the rim catches the light, and the shadow falls down.
class SurfaceStyle {
  const SurfaceStyle({
    required this.fill,
    this.rim = 0.13,
    this.rimColor = Colors.white,
    this.side,
    this.shadows = const [],
  });

  final Gradient fill;

  // How strong the rim is at the top.
  final double rim;
  final Color rimColor;

  // The side of a key, which shows below its face until it is pressed.
  final Color? side;
  final List<BoxShadow> shadows;

  static SurfaceStyle lerp(SurfaceStyle a, SurfaceStyle b, double t) =>
      SurfaceStyle(
        fill: Gradient.lerp(a.fill, b.fill, t)!,
        rim: lerpDouble(a.rim, b.rim, t)!,
        rimColor: Color.lerp(a.rimColor, b.rimColor, t)!,
        side: Color.lerp(a.side, b.side, t),
        shadows: BoxShadow.lerpList(a.shadows, b.shadows, t)!,
      );
}

// Every kind of surface in the app, for the dark and for the light mode. A
// widget gets the ones that are in use from `context.surfaces`.
class AppSurfaces extends ThemeExtension<AppSurfaces> {
  const AppSurfaces({
    required this.panel,
    required this.bar,
    required this.track,
    required this.key,
    required this.selectedKey,
    required this.front,
    required this.nextCard,
    required this.lastCard,
    required this.sheet,
  });

  final SurfaceStyle panel;
  final SurfaceStyle bar;

  // Something sunk into the page, for another part to slide in.
  final SurfaceStyle track;
  final SurfaceStyle key;
  final SurfaceStyle selectedKey;

  // The pile on the Today tab: the card at the front, the one right behind it,
  // and one so far back that hardly any light gets to it.
  final SurfaceStyle front;
  final SurfaceStyle nextCard;
  final SurfaceStyle lastCard;

  // The sheet with the tasks of a day on the Week tab.
  final SurfaceStyle sheet;

  static const violetKey = SurfaceStyle(
    fill: AppColors.keyGradient,
    rim: 0.45,
    side: Color(0xFF4840C4),
    shadows: [
      BoxShadow(color: Color(0x596C63FF), blurRadius: 24, offset: Offset(0, 9)),
    ],
  );

  // A violet key with small text on it, which needs a deeper violet to be easy
  // to read.
  static const violetDay = SurfaceStyle(
    fill: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [AppColors.primary, Color(0xFF6158F0)],
    ),
    rim: 0.45,
    side: Color(0xFF4840C4),
    shadows: [
      BoxShadow(color: Color(0x596C63FF), blurRadius: 24, offset: Offset(0, 9)),
    ],
  );

  // A card in the pile with this many cards in front of it.
  SurfaceStyle cardBehind(double cardsInFront) => cardsInFront <= 1
      ? SurfaceStyle.lerp(front, nextCard, cardsInFront)
      : SurfaceStyle.lerp(
          nextCard,
          lastCard,
          ((cardsInFront - 1) * 0.2).clamp(0.0, 0.8),
        );

  static LinearGradient _down(Color top, Color bottom) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [top, bottom],
  );

  static LinearGradient _plain(Color color) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [color, color],
  );

  static final dark = AppSurfaces(
    panel: SurfaceStyle(
      fill: _down(const Color(0xFF242440), const Color(0xFF1A1A2C)),
    ),
    bar: SurfaceStyle(
      fill: _down(const Color(0xFF292946), const Color(0xFF1C1C30)),
      rim: 0.2,
      shadows: const [
        BoxShadow(
          color: Color(0xB3000000),
          blurRadius: 32,
          offset: Offset(0, 14),
        ),
      ],
    ),
    track: SurfaceStyle(
      fill: _down(const Color(0xFF0A0A13), const Color(0xFF131322)),
      rim: 0.05,
    ),
    key: SurfaceStyle(
      fill: _down(const Color(0xFF292946), const Color(0xFF202037)),
      side: const Color(0xFF0A0A12),
    ),
    selectedKey: SurfaceStyle(
      fill: _down(const Color(0xFF40406A), const Color(0xFF30304F)),
      rim: 0.24,
      side: const Color(0xFF111120),
    ),
    front: const SurfaceStyle(
      fill: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF3B3786), Color(0xFF27255F), Color(0xFF1F1E47)],
        stops: [0, 0.5, 1],
      ),
      rim: 0.26,
      shadows: [
        BoxShadow(
          color: Color(0x8C000000),
          blurRadius: 24,
          offset: Offset(0, 12),
        ),
      ],
    ),
    nextCard: _darkCard(const Color(0xFF25253F)),
    lastCard: _darkCard(AppColors.dark.background),
    sheet: const SurfaceStyle(
      fill: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF423D94),
          Color(0xFF2B2965),
          Color(0xFF1E1D42),
          Color(0xFF16162A),
        ],
        stops: [0, 0.26, 0.55, 1],
      ),
      rim: 0.4,
      shadows: [
        BoxShadow(
          color: Color(0x40000000),
          blurRadius: 24,
          offset: Offset(0, -4),
        ),
      ],
    ),
  );

  static SurfaceStyle _darkCard(Color color) => SurfaceStyle(
    fill: _plain(color),
    rim: 0.1,
    shadows: const [
      BoxShadow(color: Color(0x73000000), blurRadius: 18, offset: Offset(0, 9)),
    ],
  );

  // On light pages nothing can catch even more light, so the rim is a thin
  // violet line there. The shadows are violet too.
  static const _lightRim = Color(0xFF3A3480);

  static final light = AppSurfaces(
    panel: SurfaceStyle(
      fill: _down(Colors.white, const Color(0xFFFBFAFF)),
      rim: 0.1,
      rimColor: _lightRim,
      shadows: const [
        BoxShadow(
          color: Color(0x143A3480),
          blurRadius: 20,
          offset: Offset(0, 8),
        ),
      ],
    ),
    bar: SurfaceStyle(
      fill: _down(Colors.white, const Color(0xFFF8F7FE)),
      rim: 0.12,
      rimColor: _lightRim,
      shadows: const [
        BoxShadow(
          color: Color(0x333A3480),
          blurRadius: 32,
          offset: Offset(0, 14),
        ),
      ],
    ),
    track: SurfaceStyle(
      fill: _down(const Color(0xFFDDDAEE), const Color(0xFFE8E6F4)),
      rim: 0.12,
      rimColor: _lightRim,
    ),
    key: SurfaceStyle(
      fill: _down(Colors.white, const Color(0xFFF5F4FD)),
      rim: 0.12,
      rimColor: _lightRim,
      side: const Color(0xFFCBC8E0),
    ),
    selectedKey: SurfaceStyle(
      fill: _down(const Color(0xFFF0EEFF), const Color(0xFFE0DCFF)),
      rim: 0.18,
      rimColor: _lightRim,
      side: const Color(0xFFBDB7F0),
    ),
    front: const SurfaceStyle(
      fill: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFD3CEFF), Color(0xFFE5E2FF), Color(0xFFF1EFFF)],
        stops: [0, 0.5, 1],
      ),
      rim: 0.18,
      rimColor: _lightRim,
      shadows: [
        BoxShadow(
          color: Color(0x333A3480),
          blurRadius: 24,
          spreadRadius: -7,
          offset: Offset(0, 15),
        ),
      ],
    ),
    nextCard: _lightCard(Colors.white),
    lastCard: _lightCard(const Color(0xFFDAD7EC)),
    sheet: const SurfaceStyle(
      fill: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFCAC5FF),
          Color(0xFFDEDBFF),
          Color(0xFFEFEDFF),
          Color(0xFFFAF9FF),
        ],
        stops: [0, 0.26, 0.55, 1],
      ),
      rim: 0.2,
      rimColor: _lightRim,
      shadows: [
        BoxShadow(
          color: Color(0x1F3A3480),
          blurRadius: 24,
          offset: Offset(0, -4),
        ),
      ],
    ),
  );

  // The shadow is narrower than the card, because the shadows of a whole pile
  // add up at its sides, and that shows on a light page.
  static SurfaceStyle _lightCard(Color color) => SurfaceStyle(
    fill: _plain(color),
    rim: 0.1,
    rimColor: _lightRim,
    shadows: const [
      BoxShadow(
        color: Color(0x2E3A3480),
        blurRadius: 18,
        spreadRadius: -7,
        offset: Offset(0, 13),
      ),
    ],
  );

  // There are only these two, so nothing ever replaces a single surface.
  @override
  AppSurfaces copyWith() => this;

  // Halfway between the two, while the app changes from one to the other.
  @override
  AppSurfaces lerp(AppSurfaces? other, double t) {
    if (other == null) return this;
    SurfaceStyle mix(SurfaceStyle Function(AppSurfaces surfaces) pick) =>
        SurfaceStyle.lerp(pick(this), pick(other), t);
    return AppSurfaces(
      panel: mix((it) => it.panel),
      bar: mix((it) => it.bar),
      track: mix((it) => it.track),
      key: mix((it) => it.key),
      selectedKey: mix((it) => it.selectedKey),
      front: mix((it) => it.front),
      nextCard: mix((it) => it.nextCard),
      lastCard: mix((it) => it.lastCard),
      sheet: mix((it) => it.sheet),
    );
  }
}
