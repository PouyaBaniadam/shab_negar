import 'package:flutter/material.dart';

/// Semantic color tokens decoupled from widgets so the entire UI skin
/// can be redesigned later without touching feature code.
@immutable
class DiaryPalette extends ThemeExtension<DiaryPalette> {
  final bool isLight;
  final Color background;
  final Color backgroundGradientEnd;
  final Color surface;
  final Color glassTint;
  final Color glassBorder;
  final Color glassHighlight;
  final Color ink;
  final Color inkMuted;
  final Color accent;
  final Color accentSecondary;
  final Color danger;
  final Color divider;

  const DiaryPalette({
    required this.isLight,
    required this.background,
    required this.backgroundGradientEnd,
    required this.surface,
    required this.glassTint,
    required this.glassBorder,
    required this.glassHighlight,
    required this.ink,
    required this.inkMuted,
    required this.accent,
    required this.accentSecondary,
    required this.danger,
    required this.divider,
  });

  static const light = DiaryPalette(
    isLight: true,
    background: Color(0xFFF2F5FA),
    backgroundGradientEnd: Color(0xFFE5ECF6),
    surface: Color(0xFFFFFFFF),
    glassTint: Color(0x99FFFFFF),
    glassBorder: Color(0xCCFFFFFF),
    glassHighlight: Color(0x55FFFFFF),
    ink: Color(0xFF141824),
    inkMuted: Color(0xFF606A80),
    accent: Color(0xFF3B82F6),
    accentSecondary: Color(0xFF8B5CF6),
    danger: Color(0xFFEF4444),
    divider: Color(0x1A141824),
  );

  static const dark = DiaryPalette(
    isLight: false,
    background: Color(0xFF0A0D16),
    backgroundGradientEnd: Color(0xFF12182B),
    surface: Color(0xFF141A29),
    glassTint: Color(0x28FFFFFF),
    glassBorder: Color(0x33FFFFFF),
    glassHighlight: Color(0x22FFFFFF),
    ink: Color(0xFFF3F6FC),
    inkMuted: Color(0xFF9AA5BD),
    accent: Color(0xFF60A5FA),
    accentSecondary: Color(0xFFA78BFA),
    danger: Color(0xFFF87171),
    divider: Color(0x22FFFFFF),
  );

  @override
  DiaryPalette copyWith({
    bool? isLight,
    Color? background,
    Color? backgroundGradientEnd,
    Color? surface,
    Color? glassTint,
    Color? glassBorder,
    Color? glassHighlight,
    Color? ink,
    Color? inkMuted,
    Color? accent,
    Color? accentSecondary,
    Color? danger,
    Color? divider,
  }) {
    return DiaryPalette(
      isLight: isLight ?? this.isLight,
      background: background ?? this.background,
      backgroundGradientEnd:
      backgroundGradientEnd ?? this.backgroundGradientEnd,
      surface: surface ?? this.surface,
      glassTint: glassTint ?? this.glassTint,
      glassBorder: glassBorder ?? this.glassBorder,
      glassHighlight: glassHighlight ?? this.glassHighlight,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      accent: accent ?? this.accent,
      accentSecondary: accentSecondary ?? this.accentSecondary,
      danger: danger ?? this.danger,
      divider: divider ?? this.divider,
    );
  }

  @override
  DiaryPalette lerp(ThemeExtension<DiaryPalette>? other, double t) {
    if (other is! DiaryPalette) return this;
    return DiaryPalette(
      isLight: t < 0.5 ? isLight : other.isLight,
      background: Color.lerp(background, other.background, t)!,
      backgroundGradientEnd:
      Color.lerp(backgroundGradientEnd, other.backgroundGradientEnd, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      glassTint: Color.lerp(glassTint, other.glassTint, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      glassHighlight: Color.lerp(glassHighlight, other.glassHighlight, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSecondary: Color.lerp(accentSecondary, other.accentSecondary, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
    );
  }
}

extension DiaryPaletteContext on BuildContext {
  DiaryPalette get palette => Theme.of(this).extension<DiaryPalette>()!;
}