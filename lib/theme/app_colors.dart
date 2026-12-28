import 'package:material_ui/material_ui.dart';

// The colors of the app: the original dark ones, and their light counterparts.
// A widget gets the ones that are in use from `context.colors`.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.backgroundMiddle,
    required this.corner,
    required this.cornerGlow,
    required this.card,
    required this.frontCard,
    required this.message,
    required this.text,
    required this.textMuted,
    required this.textFaint,
    required this.outline,
    required this.line,
    required this.mark,
    required this.accentText,
    required this.danger,
    required this.dangerText,
  });

  // The violet is the same in both. Words and icons on it are always white.
  static const primary = Color(0xFF6C63FF);
  static const primaryLight = Color(0xFF8B85FF);
  static const onPrimary = Colors.white;

  static const keyGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryLight, primary],
  );

  // The page, its color halfway down, and the light in its top-left corner.
  final Color background;
  final Color backgroundMiddle;
  final Color corner;
  final Color cornerGlow;

  // Cards, the card at the front of the pile, and short messages.
  final Color card;
  final Color frontCard;
  final Color message;

  final Color text;
  final Color textMuted;
  final Color textFaint;
  final Color outline;
  final Color line;

  // Violet for lines, icons, and checks.
  final Color mark;
  final Color danger;

  // Violet and red for small text, which needs more contrast.
  final Color accentText;
  final Color dangerText;

  static final dark = AppColors(
    background: const Color(0xFF0F0F1A),
    backgroundMiddle: const Color(0xFF17172E),
    corner: const Color(0xFF1A1A3E),
    cornerGlow: const Color(0xFF2B2860),
    card: const Color(0xFF1E1E32),
    frontCard: const Color(0xFF29276A),
    message: const Color(0xFF34345A),
    text: Colors.white,
    textMuted: Colors.white.withValues(alpha: 0.66),
    textFaint: Colors.white.withValues(alpha: 0.55),
    outline: Colors.white.withValues(alpha: 0.46),
    line: Colors.white.withValues(alpha: 0.09),
    mark: primaryLight,
    accentText: const Color(0xFFABA6FF),
    danger: const Color(0xFFFF6B6B),
    dangerText: const Color(0xFFFF8A8A),
  );

  static const _navy = Color(0xFF17162E);

  static final light = AppColors(
    background: const Color(0xFFF3F2FA),
    backgroundMiddle: const Color(0xFFEEECFA),
    corner: const Color(0xFFE8E5FB),
    cornerGlow: const Color(0xFFD6D1FF),
    card: Colors.white,
    frontCard: const Color(0xFFE4E1FF),
    message: Colors.white,
    text: _navy,
    textMuted: _navy.withValues(alpha: 0.68),
    textFaint: _navy.withValues(alpha: 0.64),
    outline: _navy.withValues(alpha: 0.5),
    line: _navy.withValues(alpha: 0.1),
    mark: primary,
    accentText: const Color(0xFF473DC4),
    danger: const Color(0xFFD93A45),
    dangerText: const Color(0xFFB4232F),
  );

  // There are only these two, so nothing ever replaces a single color.
  @override
  AppColors copyWith() => this;

  // Halfway between the two, while the app changes from one to the other.
  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color Function(AppColors colors) pick) =>
        Color.lerp(pick(this), pick(other), t)!;
    return AppColors(
      background: mix((it) => it.background),
      backgroundMiddle: mix((it) => it.backgroundMiddle),
      corner: mix((it) => it.corner),
      cornerGlow: mix((it) => it.cornerGlow),
      card: mix((it) => it.card),
      frontCard: mix((it) => it.frontCard),
      message: mix((it) => it.message),
      text: mix((it) => it.text),
      textMuted: mix((it) => it.textMuted),
      textFaint: mix((it) => it.textFaint),
      outline: mix((it) => it.outline),
      line: mix((it) => it.line),
      mark: mix((it) => it.mark),
      accentText: mix((it) => it.accentText),
      danger: mix((it) => it.danger),
      dangerText: mix((it) => it.dangerText),
    );
  }
}
