import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

enum GlassVariant {
  regular,
  clear,
}

/// Visual and optical hierarchy mirroring iOS 26/27 Liquid Glass guidelines:
/// - [chrome]: Floating headers, toolbars, docks, FABs (full multi-pass premium refraction).
/// - [hero]: Standalone focal surfaces like the calendar (single-pass meniscus glass).
/// - [card]: Dense scrolling content cards and writing surfaces (fast frosted specular panel).
/// - [overlay]: Modals and dialogs rendered above the scene.
enum GlassSurfaceTier {
  chrome,
  hero,
  card,
  overlay,
}

class DiaryGlassTheme {
  /// Returns null when untinted regular glass should inherit the calibrated
  /// `GlassThemeData.ios27()` shader settings from `LiquidGlassWidgets.wrap()`.
  static LiquidGlassSettings? optionalSettingsFor(
    BuildContext context, {
    GlassVariant variant = GlassVariant.regular,
    Color? tint,
    bool isModal = false,
  }) {
    if (!isModal && tint == null) {
      if (variant == GlassVariant.clear) {
        return LiquidGlassSettings.clear(context);
      }
      return null;
    }

    return settingsFor(
      context,
      variant: variant,
      tint: tint,
      isModal: isModal,
    );
  }

  /// Explicit calibrated optical settings for tinted glass, modals, and
  /// callers requiring a non-null `LiquidGlassSettings` instance.
  static LiquidGlassSettings settingsFor(
    BuildContext context, {
    GlassVariant variant = GlassVariant.regular,
    Color? tint,
    bool isModal = false,
  }) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final isClear = variant == GlassVariant.clear;

    if (!isModal && tint == null && isClear) {
      return LiquidGlassSettings.clear(context);
    }

    final Color resolvedGlassColor;
    if (isModal) {
      resolvedGlassColor = isLight
          ? Colors.white.withValues(alpha: 0.78)
          : const Color(0xFF141A2E).withValues(alpha: 0.78);
    } else if (tint != null) {
      final isVeryDarkTint = HSLColor.fromColor(tint).lightness < 0.25;
      if (isVeryDarkTint) {
        resolvedGlassColor = tint.withValues(alpha: isLight ? 0.24 : 0.56);
      } else {
        resolvedGlassColor = tint.withValues(
          alpha: isClear ? (isLight ? 0.20 : 0.28) : (isLight ? 0.24 : 0.30),
        );
      }
    } else if (isLight) {
      resolvedGlassColor =
          Colors.white.withValues(alpha: isClear ? 0.24 : 0.42);
    } else {
      resolvedGlassColor =
          Colors.white.withValues(alpha: isClear ? 0.10 : 0.12);
    }

    return LiquidGlassSettings(
      glassColor: resolvedGlassColor,
      blur: isModal ? 12.0 : (isClear ? 4.5 : 8.0),
      thickness: isModal ? 22.0 : (isClear ? 28.0 : 22.0),
      lightIntensity: isLight ? 1.25 : 1.05,
      ambientStrength: isLight ? 0.62 : 0.42,
      saturation: isClear ? 1.45 : 1.32,
    );
  }
}
