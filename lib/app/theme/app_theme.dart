import 'package:flutter/material.dart';

abstract final class Studio {
  static const lime = Color(0xffd4ff71);
  static const ink = Color(0xff10121d);
  static const violet = Color(0xffb8a5ff);
  static const aqua = Color(0xff65dfdf);
  static const pageWidth = 1080.0;
  static const gutter = 20.0;
  static const gap = 12.0;
  static const small = 8.0;
  static const inset = 16.0;
  static const radius = BorderRadius.all(Radius.circular(22));
  static const control = BorderRadius.all(Radius.circular(15));
  static const numbers = [FontFeature.tabularFigures()];
}

extension StudioContext on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get type => Theme.of(this).textTheme;
}

abstract final class AppTheme {
  static final dark = _build(Brightness.dark);
  static final light = _build(Brightness.light);

  static ThemeData _build(Brightness brightness) {
    final night = brightness == Brightness.dark;
    final palette = ColorScheme.fromSeed(
      seedColor: Studio.violet,
      brightness: brightness,
      primary: night ? Studio.lime : const Color(0xff496600),
      onPrimary: night ? Studio.ink : Colors.white,
      secondary: night ? Studio.violet : const Color(0xff6341b7),
      tertiary: night ? Studio.aqua : const Color(0xff00686b),
      surface: night ? const Color(0xff0d0f19) : const Color(0xfff4f5fb),
      surfaceContainer: night ? const Color(0xff191c2b) : Colors.white,
      surfaceContainerHigh: night
          ? const Color(0xff25293b)
          : const Color(0xffe9ebf5),
      onSurface: night ? const Color(0xfff7f8ff) : Studio.ink,
      onSurfaceVariant: night
          ? const Color(0xffaeb2c7)
          : const Color(0xff5a6176),
      outlineVariant: night ? const Color(0xff303449) : const Color(0xffdfe1ed),
    );
    final base = ThemeData(useMaterial3: true, colorScheme: palette);
    final text = base.textTheme
        .copyWith(
          headlineLarge: TextStyle(
            color: palette.onSurface,
            fontSize: 36,
            height: 1.1,
            letterSpacing: -1.4,
            fontWeight: FontWeight.w800,
          ),
          titleLarge: TextStyle(
            color: palette.onSurface,
            fontSize: 23,
            height: 1.2,
            letterSpacing: -0.8,
            fontWeight: FontWeight.w800,
          ),
          titleMedium: TextStyle(
            color: palette.onSurface,
            fontSize: 18,
            height: 1.25,
            letterSpacing: -0.4,
            fontWeight: FontWeight.w700,
          ),
          titleSmall: TextStyle(
            color: palette.onSurface,
            fontSize: 15,
            height: 1.3,
            fontWeight: FontWeight.w600,
          ),
          labelLarge: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
          labelSmall: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
          bodyMedium: TextStyle(
            fontSize: 14,
            height: 1.4,
            color: palette.onSurfaceVariant,
          ),
          bodySmall: TextStyle(
            fontSize: 13,
            height: 1.4,
            color: palette.onSurfaceVariant,
          ),
        )
        .apply(fontFamily: 'Roboto');
    const shape = RoundedRectangleBorder(borderRadius: Studio.control);
    return base.copyWith(
      textTheme: text,
      scaffoldBackgroundColor: palette.surface,
      dividerColor: palette.outlineVariant,
      appBarTheme: AppBarThemeData(
        backgroundColor: palette.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 68,
        centerTitle: true,
        titleTextStyle: text.titleMedium?.copyWith(color: palette.onSurface),
        actionsPadding: const EdgeInsets.only(right: Studio.inset),
      ),
      cardTheme: CardThemeData(
        margin: EdgeInsets.zero,
        color: palette.surfaceContainer,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: Studio.radius,
          side: BorderSide(color: palette.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: shape,
          textStyle: text.labelLarge,
          foregroundColor: Studio.ink,
          backgroundColor: Studio.lime,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
          foregroundColor: palette.onSurface,
          side: BorderSide(color: palette.outlineVariant),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(48),
          shape: shape,
          foregroundColor: palette.onSurface,
          backgroundColor: palette.surfaceContainerHigh,
        ),
      ),
      iconTheme: IconThemeData(color: palette.onSurface, size: 22),
      dividerTheme: DividerThemeData(color: palette.outlineVariant, space: 1),
      listTileTheme: ListTileThemeData(
        iconColor: palette.onSurfaceVariant,
        titleTextStyle: text.titleSmall?.copyWith(color: palette.onSurface),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: palette.secondary,
        thumbColor: palette.secondary,
      ),
    );
  }
}
