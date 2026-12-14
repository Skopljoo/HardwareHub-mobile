import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Paleta boja – minimalistički dark mode sa maslinasto-zelenim akcentima.
class AppColors {
  AppColors._();

  static const background = Color(0xFF0D0F12);
  static const card = Color(0xFF161A20);
  static const cardElevated = Color(0xFF1A1F26);
  static const border = Color(0xFF1E242D);
  static const borderStrong = Color(0xFF2A323D);

  static const accent = Color(0xFF6B8E23);
  static const accentLight = Color(0xFF84A93C);

  static const textPrimary = Color(0xFFE6E8EB);
  static const textSecondary = Color(0xFF8A93A0);
  static const textMuted = Color(0xFF5C6470);

  static const error = Color(0xFFE5484D);
  static const warning = Color(0xFFF5A524);
}

/// Tipografija: Space Grotesk (naslovi), Inter (tekst), JetBrains Mono (brojevi/specifikacije).
class AppText {
  AppText._();

  static TextStyle heading(double size, {FontWeight weight = FontWeight.w600, Color? color}) =>
      GoogleFonts.spaceGrotesk(
        fontSize: size,
        fontWeight: weight,
        color: color ?? AppColors.textPrimary,
        letterSpacing: -0.2,
      );

  static TextStyle body(double size, {FontWeight weight = FontWeight.w400, Color? color}) =>
      GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color ?? AppColors.textPrimary);

  static TextStyle mono(double size, {FontWeight weight = FontWeight.w500, Color? color}) =>
      GoogleFonts.jetBrainsMono(fontSize: size, fontWeight: weight, color: color ?? AppColors.textPrimary);
}

class AppTheme {
  AppTheme._();

  static ThemeData dark() {
    final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
    final textTheme = GoogleFonts.interTextTheme(base.textTheme).apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      dividerColor: AppColors.border,
      splashColor: AppColors.accent.withValues(alpha: 0.12),
      highlightColor: AppColors.accent.withValues(alpha: 0.06),
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accentLight,
        onPrimary: Color(0xFF0D0F12),
        secondary: AppColors.accent,
        onSecondary: AppColors.textPrimary,
        surface: AppColors.background,
        onSurface: AppColors.textPrimary,
        surfaceContainerHighest: AppColors.card,
        surfaceContainerHigh: AppColors.card,
        surfaceContainer: AppColors.card,
        surfaceContainerLow: AppColors.card,
        error: AppColors.error,
        outline: AppColors.borderStrong,
        outlineVariant: AppColors.border,
        inverseSurface: AppColors.cardElevated,
        onInverseSurface: AppColors.textPrimary,
      ),
      textTheme: textTheme.copyWith(
        titleLarge: AppText.heading(20),
        titleMedium: AppText.heading(16),
        headlineSmall: AppText.heading(22),
      ),
    );
  }
}

/// Zajednički stil za tekstualna polja.
InputDecoration appInputDecoration({String? hint, String? label, IconData? icon, String? suffixText}) {
  OutlineInputBorder b(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c),
      );
  return InputDecoration(
    hintText: hint,
    labelText: label,
    suffixText: suffixText,
    prefixIcon: icon == null ? null : Icon(icon, size: 20, color: AppColors.textSecondary),
    filled: true,
    fillColor: AppColors.card,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    hintStyle: AppText.body(14, color: AppColors.textMuted),
    labelStyle: AppText.body(14, color: AppColors.textSecondary),
    border: b(AppColors.border),
    enabledBorder: b(AppColors.border),
    focusedBorder: b(AppColors.accent),
    errorBorder: b(AppColors.error),
    focusedErrorBorder: b(AppColors.error),
  );
}
