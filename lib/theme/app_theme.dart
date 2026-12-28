import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_surfaces.dart';

export 'app_colors.dart';
export 'app_surfaces.dart';

// The look that is in use. While the app changes from dark to light, this is
// something in between.
extension AppLook on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  AppSurfaces get surfaces => Theme.of(this).extension<AppSurfaces>()!;
  AppText get text => AppText(colors);
}

// The alignment grid. Every screen is one column with the same margins, and so
// is the bar at the bottom.
abstract final class AppGrid {
  static const margin = 24.0;
  static const columnWidth = 560.0;
  static const touchTarget = 48.0;

  // The distance between the edge of a card and the text on it.
  static const cardPadding = 24.0;
}

// The text styles, in the colors of the theme.
class AppText {
  const AppText(this._colors);

  final AppColors _colors;

  static const family = 'Bricolage Grotesque';

  // Headlines. The letters of this cut are close together, so use it large.
  TextStyle display(double size, {double height = 1.04}) => TextStyle(
    fontFamily: 'Bricolage Grotesque Display',
    fontWeight: FontWeight.w700,
    fontSize: size,
    height: height,
    letterSpacing: size * -0.018,
    color: _colors.text,
  );

  TextStyle get heading => TextStyle(
    fontSize: 19,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: _colors.text,
  );

  TextStyle get title => TextStyle(
    fontSize: 18,
    height: 1.25,
    fontWeight: FontWeight.w600,
    color: _colors.text,
  );

  // A date or a value that stands out in violet.
  TextStyle get accent => TextStyle(
    fontSize: 17,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: _colors.accentText,
  );

  TextStyle get caption => TextStyle(
    fontSize: 15,
    height: 1.3,
    fontWeight: FontWeight.w500,
    color: _colors.textMuted,
  );

  // Under the icons of the bottom bar, and on the days of the week.
  TextStyle get label => TextStyle(
    fontSize: 13,
    height: 1.2,
    fontWeight: FontWeight.w600,
    color: _colors.textMuted,
  );
}

abstract final class AppTheme {
  static final dark = _build(Brightness.dark, AppColors.dark, AppSurfaces.dark);
  static final light = _build(
    Brightness.light,
    AppColors.light,
    AppSurfaces.light,
  );

  static ThemeData _build(
    Brightness brightness,
    AppColors colors,
    AppSurfaces surfaces,
  ) {
    final text = AppText(colors);

    return ThemeData(
      useMaterial3: true,
      fontFamily: AppText.family,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: AppColors.primary,
        onPrimary: AppColors.onPrimary,
        secondary: AppColors.primaryLight,
        onSecondary: Colors.black,
        surface: colors.card,
        onSurface: colors.text,
        error: colors.danger,
        onError: Colors.black,
        // Used by the date and time pickers.
        surfaceContainerHighest: colors.background,
        tertiaryContainer: AppColors.primary,
        onTertiaryContainer: AppColors.onPrimary,
        outline: colors.text.withValues(alpha: 0.3),
        outlineVariant: colors.text.withValues(alpha: 0.12),
      ),
      extensions: [colors, surfaces],
      scaffoldBackgroundColor: colors.background,
      iconTheme: IconThemeData(color: colors.text),
      // Keys move when they are pressed, so they need no ripple on top.
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      // Desktop and web make controls smaller by default. Keeping one size
      // keeps them on the grid everywhere.
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.message,
        actionTextColor: colors.accentText,
        contentTextStyle: text.title.copyWith(
          fontFamily: AppText.family,
          fontSize: 16,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      // How dark the page gets behind the date and time pickers.
      dialogTheme: const DialogThemeData(barrierColor: Colors.black54),
      tooltipTheme: TooltipThemeData(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: text.label.copyWith(color: colors.text),
        decoration: BoxDecoration(
          color: colors.message,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: colors.accentText),
      ),
    );
  }
}
