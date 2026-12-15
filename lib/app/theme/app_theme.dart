import 'package:flutter/material.dart';

abstract final class StudioColors {
  static const background = Color(0xFF0B111B);
  static const surface = Color(0xFF141D2B);
  static const accent = Color(0xFFB5F8CF);
  static const text = Color(0xFFF4F7FB);
  static const muted = Color(0xFF92A0B4);
  static const line = Color(0xFF263142);
}

abstract final class AppTheme {
  static final dark = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: StudioColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: StudioColors.accent,
      brightness: Brightness.dark,
      primary: StudioColors.accent,
      onPrimary: StudioColors.background,
      surface: StudioColors.surface,
      onSurface: StudioColors.text,
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        color: StudioColors.text,
        fontSize: 42,
        height: 1.08,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.8,
      ),
      headlineMedium: TextStyle(
        color: StudioColors.text,
        fontSize: 32,
        height: 1.1,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.1,
      ),
      titleLarge: TextStyle(
        color: StudioColors.text,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
      bodyMedium: TextStyle(
        color: StudioColors.muted,
        fontSize: 14,
        height: 1.5,
      ),
      labelSmall: TextStyle(
        color: StudioColors.muted,
        fontSize: 10,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.7,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        backgroundColor: StudioColors.accent,
        foregroundColor: StudioColors.background,
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: StudioColors.text,
        backgroundColor: StudioColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: StudioColors.line,
        borderRadius: BorderRadius.circular(10),
      ),
      textStyle: const TextStyle(color: StudioColors.text, fontSize: 12),
    ),
  );
}
