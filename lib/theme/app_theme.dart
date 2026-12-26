import 'package:flutter/material.dart';

// The app's original palette, kept in one place so every screen shares it.
abstract final class AppColors {
  static const background = Color(0xFF0F0F1A);
  static const card = Color(0xFF1E1E32);
  static const indigo = Color(0xFF1A1A3E);
  static const glow = Color(0xFF2B2860);
  static const primary = Color(0xFF6C63FF);
  static const primaryLight = Color(0xFF8B85FF);
  static const danger = Color(0xFFFF6B6B);

  static const text = Colors.white;
  static final textMuted = Colors.white.withValues(alpha: 0.62);
  static final textDone = Colors.white.withValues(alpha: 0.45);
  static final line = Colors.white.withValues(alpha: 0.12);

  // Ruled paper: a violet tint that fades towards the bottom, and the rules.
  static final sheetTop = primary.withValues(alpha: 0.15);
  static final sheetBottom = primary.withValues(alpha: 0.03);
  static final rule = primaryLight.withValues(alpha: 0.24);

  static const primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryLight, primary],
  );
}

// The alignment grid. On every screen, words start on the left margin of one
// column and controls end on its right margin.
abstract final class AppGrid {
  static const margin = 24.0;
  static const columnWidth = 560.0;
  static const touchTarget = 48.0;
}

abstract final class AppText {
  // Headlines. This cut of the font is narrow and heavy, so use it large.
  static TextStyle display(double size, {double height = 1.05}) => TextStyle(
        fontFamily: 'Bricolage Grotesque Display',
        fontWeight: FontWeight.w800,
        fontSize: size,
        height: height,
        letterSpacing: size * -0.005,
        color: AppColors.text,
      );

  // Also the smallest text on violet. Anything smaller or lighter is hard to
  // read there.
  static const heading = TextStyle(
    fontSize: 19,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
  );

  static const title = TextStyle(
    fontSize: 18,
    height: 1.3,
    fontWeight: FontWeight.w600,
    color: AppColors.text,
  );

  static final caption = TextStyle(
    fontSize: 14.5,
    height: 1.35,
    fontWeight: FontWeight.w500,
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
      fontFamily: 'Bricolage Grotesque',
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      // Desktop and web make controls smaller by default. Keeping one size
      // keeps them on the grid everywhere.
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.card,
        actionTextColor: AppColors.primaryLight,
        contentTextStyle: AppText.title.copyWith(
          fontFamily: 'Bricolage Grotesque',
          fontSize: 16,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.primaryLight),
      ),
    );
  }
}
