import 'package:material_ui/material_ui.dart';

// The app's original palette, kept in one place so every screen shares it.
abstract final class AppColors {
  static const background = Color(0xFF0F0F1A);
  static const card = Color(0xFF1E1E32);
  static const indigo = Color(0xFF1A1A3E);
  static const glow = Color(0xFF2B2860);
  static const primary = Color(0xFF6C63FF);
  static const primaryLight = Color(0xFF8B85FF);
  static const danger = Color(0xFFFF6B6B);

  // Violet and red for small text. The colors above are too dark for that on
  // the lighter surfaces.
  static const accentText = Color(0xFFABA6FF);
  static const dangerText = Color(0xFFFF8A8A);

  static const text = Colors.white;
  static final textMuted = Colors.white.withValues(alpha: 0.66);
  static final outline = Colors.white.withValues(alpha: 0.46);
  static final line = Colors.white.withValues(alpha: 0.09);

  static const keyGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryLight, primary],
  );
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

abstract final class AppText {
  static const family = 'Bricolage Grotesque';

  // Headlines. The letters of this cut are close together, so use it large.
  static TextStyle display(double size, {double height = 1.04}) => TextStyle(
    fontFamily: 'Bricolage Grotesque Display',
    fontWeight: FontWeight.w700,
    fontSize: size,
    height: height,
    letterSpacing: size * -0.018,
    color: AppColors.text,
  );

  static const heading = TextStyle(
    fontSize: 19,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
  );

  static const title = TextStyle(
    fontSize: 18,
    height: 1.25,
    fontWeight: FontWeight.w600,
    color: AppColors.text,
  );

  // A date or a value that stands out in violet.
  static const accent = TextStyle(
    fontSize: 17,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: AppColors.accentText,
  );

  static final caption = TextStyle(
    fontSize: 15,
    height: 1.3,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
  );

  // Under the icons of the bottom bar, and on the days of the week.
  static final label = TextStyle(
    fontSize: 13,
    height: 1.2,
    fontWeight: FontWeight.w600,
    color: AppColors.textMuted,
  );
}

abstract final class AppTheme {
  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.primaryLight,
      surface: AppColors.card,
      onSurface: AppColors.text,
      error: AppColors.danger,
      // Used by the date and time pickers.
      surfaceContainerHighest: AppColors.background,
      tertiaryContainer: AppColors.primary,
      onTertiaryContainer: Colors.white,
      outline: Color(0x4DFFFFFF),
      outlineVariant: Color(0x1FFFFFFF),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: AppText.family,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      // Keys move when they are pressed, so they need no ripple on top.
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      // Desktop and web make controls smaller by default. Keeping one size
      // keeps them on the grid everywhere.
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF34345A),
        actionTextColor: AppColors.accentText,
        contentTextStyle: AppText.title.copyWith(
          fontFamily: AppText.family,
          fontSize: 16,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      // How dark the page gets behind the date and time pickers.
      dialogTheme: const DialogThemeData(barrierColor: Colors.black54),
      tooltipTheme: TooltipThemeData(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: AppText.label.copyWith(color: AppColors.text),
        decoration: BoxDecoration(
          color: const Color(0xFF34345A),
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.accentText),
      ),
    );
  }
}
