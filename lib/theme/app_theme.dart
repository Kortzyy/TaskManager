import 'package:flutter/material.dart';

// The app's original palette, kept in one place so every screen shares it.
abstract final class AppColors {
  static const background = Color(0xFF0F0F1A);
  static const surface = Color(0xFF1A1A2E);
  static const card = Color(0xFF1E1E32);
  static const cardMuted = Color(0xFF161625);
  static const indigo = Color(0xFF1A1A3E);
  static const primary = Color(0xFF6C63FF);
  static const primaryLight = Color(0xFF8B85FF);
  static const danger = Color(0xFFFF6B6B);

  static const text = Colors.white;
  static final textMuted = Colors.white.withValues(alpha: 0.62);
  static final border = Colors.white.withValues(alpha: 0.07);

  static const primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryLight, primary],
  );
}

abstract final class AppTheme {
  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.primaryLight,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      error: AppColors.danger,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Urbanist',
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.card,
        actionTextColor: AppColors.primaryLight,
        contentTextStyle: const TextStyle(
          fontFamily: 'Urbanist',
          color: AppColors.text,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.border),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.primaryLight),
      ),
    );
  }
}
