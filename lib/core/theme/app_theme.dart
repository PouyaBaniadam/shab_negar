import 'package:flutter/material.dart';
import 'diary_palette.dart';

class AppTheme {
  static const String _fontFamily = 'Vazirmatn';

  static ThemeData build(Brightness brightness) {
    final palette = brightness == Brightness.light
        ? DiaryPalette.light
        : DiaryPalette.dark;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: _fontFamily,
      scaffoldBackgroundColor: palette.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: palette.accent,
        brightness: brightness,
        surface: palette.surface,
      ),
      textTheme: ThemeData(brightness: brightness)
          .textTheme
          .apply(
        fontFamily: _fontFamily,
        bodyColor: palette.ink,
        displayColor: palette.ink,
      ),
      extensions: [palette],
    );
  }
}