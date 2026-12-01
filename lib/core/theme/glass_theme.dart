import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

enum GlassVariant {
  regular,
  clear,
}

class DiaryGlassTheme {
  static LiquidGlassSettings settingsFor(
    BuildContext context, {
    GlassVariant variant = GlassVariant.regular,
    Color? tint,
    bool isModal = false,
  }) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final isClear = variant == GlassVariant.clear;

    final Color resolvedGlassColor;
    if (isModal) {
      resolvedGlassColor = isLight
          ? Colors.white.withValues(alpha: 0.90)
          : const Color(0xFF171D32).withValues(alpha: 0.86);
    } else if (tint != null) {
      final isVeryDarkTint = HSLColor.fromColor(tint).lightness < 0.25;
      if (isVeryDarkTint) {
        resolvedGlassColor = tint.withValues(alpha: isLight ? 0.28 : 0.62);
      } else {
        resolvedGlassColor = tint.withValues(alpha: isLight ? 0.30 : 0.36);
      }
    } else if (isLight) {
      resolvedGlassColor =
          Colors.white.withValues(alpha: isClear ? 0.34 : 0.48);
    } else {
      resolvedGlassColor =
          Colors.white.withValues(alpha: isClear ? 0.14 : 0.12);
    }

    return LiquidGlassSettings(
      glassColor: resolvedGlassColor,
      blur: isModal ? 14.0 : (isClear ? 6.0 : 10.0),
      thickness: isClear ? 22.0 : 16.0,
      lightIntensity: isLight ? 1.05 : 0.85,
      ambientStrength: isLight ? 0.55 : 0.35,
      saturation: 1.22,
    );
  }
}
