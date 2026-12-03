import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../theme/diary_palette.dart';
import '../theme/glass_theme.dart';
import 'liquid_spring_interaction.dart';

/// Internal marker informing descendant surfaces about an enclosing
/// `AdaptiveLiquidGlassLayer` so sibling controls share one render pass.
class _GlassScopeMarker extends InheritedWidget {
  final GlassQuality quality;
  final GlassVariant variant;

  const _GlassScopeMarker({
    required this.quality,
    required this.variant,
    required super.child,
  });

  static _GlassScopeMarker? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_GlassScopeMarker>();
  }

  @override
  bool updateShouldNotify(covariant _GlassScopeMarker oldWidget) =>
      oldWidget.quality != quality || oldWidget.variant != variant;
}

/// Shared floating glass scope wiring `GlassBackdropGroup` and a single
/// `AdaptiveLiquidGlassLayer` so headers, toolbars, and docks cost only 1 pass.
class LiquidGlassScope extends StatelessWidget {
  final Widget child;
  final GlassVariant variant;
  final GlassQuality quality;
  final bool useBackdropGroup;

  const LiquidGlassScope({
    super.key,
    required this.child,
    this.variant = GlassVariant.regular,
    this.quality = GlassQuality.standard,
    this.useBackdropGroup = true,
  });

  @override
  Widget build(BuildContext context) {
    final settings = DiaryGlassTheme.optionalSettingsFor(
      context,
      variant: variant,
    );

    final layered = _GlassScopeMarker(
      quality: quality,
      variant: variant,
      child: settings != null
          ? AdaptiveLiquidGlassLayer(
              quality: quality,
              settings: settings,
              child: child,
            )
          : AdaptiveLiquidGlassLayer(
              quality: quality,
              child: child,
            ),
    );

    if (!useBackdropGroup) return layered;
    return GlassBackdropGroup(child: layered);
  }
}

/// Unifies related controls inside a single refractive iOS 27 liquid capsule.
class LiquidGlassPillGroup extends StatelessWidget {
  final Widget child;
  final double blend;
  final GlassVariant variant;
  final GlassQuality quality;
  final bool useBackdropGroup;
  final EdgeInsetsGeometry padding;

  const LiquidGlassPillGroup({
    super.key,
    required this.child,
    this.blend = 14.0,
    this.variant = GlassVariant.regular,
    this.quality = GlassQuality.standard,
    this.useBackdropGroup = true,
    this.padding = const EdgeInsets.all(5),
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      borderRadius: 28,
      variant: variant,
      quality: quality,
      useBackdropGroup: useBackdropGroup,
      padding: padding,
      child: child,
    );
  }
}

/// Reusable Liquid Glass surface engineered for 120Hz frame budgets:
/// - Default (`chrome`): Lightweight single-pass refractive glass sharing parent scope.
/// - `.card` / `.hero`: Zero-shader frosted specular surfaces for cards, calendar, and chips.
/// - `.grouped`: Vibrancy pill controls seated inside a shared glass platter.
class LiquidGlassSurface extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final bool isCircular;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? tintOverride;
  final GlassVariant variant;
  final GlassQuality quality;
  final GlassSurfaceTier tier;
  final VoidCallback? onTap;
  final bool stretchOnTouch;
  final bool inflateOnTouch;

  /// Avoids nested shader passes when placed inside another glass platter.
  final bool isNested;

  /// False for overlapping modal dialogs/sheets so they opt out of parent backdrop groups.
  final bool useBackdropGroup;

  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.isCircular = false,
    this.padding,
    this.margin,
    this.tintOverride,
    this.variant = GlassVariant.regular,
    this.quality = GlassQuality.standard,
    this.tier = GlassSurfaceTier.chrome,
    this.onTap,
    this.stretchOnTouch = false,
    this.inflateOnTouch = true,
    this.isNested = false,
    this.useBackdropGroup = true,
  });

  /// Vibrancy control seated inside a `LiquidGlassPillGroup` platter.
  const LiquidGlassSurface.grouped({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.isCircular = false,
    this.padding,
    this.margin,
    this.tintOverride,
    this.variant = GlassVariant.regular,
    this.quality = GlassQuality.standard,
    this.onTap,
    this.stretchOnTouch = true,
    this.inflateOnTouch = true,
  })  : tier = GlassSurfaceTier.chrome,
        isNested = true,
        useBackdropGroup = true;

  /// High-clarity translucent frosted platter for dense scrolling lists & editors.
  const LiquidGlassSurface.card({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.isCircular = false,
    this.padding,
    this.margin,
    this.tintOverride,
    this.onTap,
    this.stretchOnTouch = false,
  })  : variant = GlassVariant.regular,
        quality = GlassQuality.standard,
        tier = GlassSurfaceTier.card,
        inflateOnTouch = false,
        isNested = false,
        useBackdropGroup = true;

  /// Zero-shader frosted specular surface for focal cards & chips (Calendar, tags).
  const LiquidGlassSurface.hero({
    super.key,
    required this.child,
    this.borderRadius = 26,
    this.isCircular = false,
    this.padding,
    this.margin,
    this.tintOverride,
    this.onTap,
    this.stretchOnTouch = false,
  })  : variant = GlassVariant.regular,
        quality = GlassQuality.standard,
        tier = GlassSurfaceTier.hero,
        inflateOnTouch = false,
        isNested = false,
        useBackdropGroup = true;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final effectiveRadius = isCircular ? 999.0 : borderRadius;
    final radius = BorderRadius.circular(effectiveRadius);

    Widget content =
        padding != null ? Padding(padding: padding!, child: child) : child;

    Widget surface;
    if (isNested) {
      surface = _buildNestedVibrancySurface(p, radius, content);
    } else if (tier == GlassSurfaceTier.card || tier == GlassSurfaceTier.hero) {
      surface = _buildFrostedCardSurface(p, radius, content);
    } else {
      surface = _buildRefractiveGlassSurface(context, p, radius, content);
    }

    if (onTap != null) {
      final isCardLike =
          tier == GlassSurfaceTier.card || tier == GlassSurfaceTier.hero;
      final useElastic = stretchOnTouch || inflateOnTouch;
      surface = LiquidSpringInteraction(
        onTap: onTap,
        borderRadius: radius,
        inflateOnPress: inflateOnTouch && !isCardLike,
        scaleDelta: useElastic
            ? (isCardLike ? -0.018 : (inflateOnTouch ? 0.052 : -0.025))
            : -0.015,
        maxDragOffset: isCardLike ? 2.5 : 5.5,
        child: surface,
      );
    }

    if (margin != null) {
      surface = Padding(padding: margin!, child: surface);
    }

    return surface;
  }

  Widget _buildNestedVibrancySurface(
    DiaryPalette p,
    BorderRadius radius,
    Widget content,
  ) {
    final baseTint = tintOverride;
    final bgColor = baseTint != null
        ? baseTint.withValues(alpha: p.isLight ? 0.22 : 0.28)
        : (p.isLight
            ? Colors.white.withValues(alpha: 0.34)
            : Colors.white.withValues(alpha: 0.11));
    final borderColor = baseTint != null
        ? baseTint.withValues(alpha: p.isLight ? 0.48 : 0.55)
        : (p.isLight
            ? Colors.white.withValues(alpha: 0.72)
            : Colors.white.withValues(alpha: 0.22));

    return ClipRRect(
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(
                Colors.white.withValues(alpha: p.isLight ? 0.22 : 0.10),
                bgColor,
              ),
              bgColor,
            ],
          ),
          border: Border.all(color: borderColor, width: 0.9),
        ),
        child: content,
      ),
    );
  }

  Widget _buildFrostedCardSurface(
    DiaryPalette p,
    BorderRadius radius,
    Widget content,
  ) {
    final baseSurface = p.isLight
        ? Colors.white.withValues(alpha: 0.74)
        : const Color(0xFF141B2D).withValues(alpha: 0.70);
    final tintedTop = tintOverride != null
        ? Color.alphaBlend(
            tintOverride!.withValues(alpha: p.isLight ? 0.14 : 0.22),
            baseSurface,
          )
        : baseSurface;
    final tintedBottom = tintOverride != null
        ? Color.alphaBlend(
            tintOverride!.withValues(alpha: p.isLight ? 0.06 : 0.11),
            baseSurface,
          )
        : (p.isLight
            ? Colors.white.withValues(alpha: 0.64)
            : const Color(0xFF101625).withValues(alpha: 0.64));

    final rimColor = tintOverride != null
        ? Color.lerp(
            p.isLight ? Colors.white : Colors.white.withValues(alpha: 0.30),
            tintOverride!,
            0.35,
          )!
        : (p.isLight
            ? Colors.white.withValues(alpha: 0.85)
            : Colors.white.withValues(alpha: 0.17));

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.isLight ? 0.06 : 0.24),
            blurRadius: 18,
            offset: const Offset(0, 7),
            spreadRadius: -4,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [tintedTop, tintedBottom],
            ),
            border: Border.all(color: rimColor, width: 1.0),
          ),
          child: content,
        ),
      ),
    );
  }

  Widget _buildRefractiveGlassSurface(
    BuildContext context,
    DiaryPalette p,
    BorderRadius radius,
    Widget content,
  ) {
    final scope = _GlassScopeMarker.maybeOf(context);
    final isModal = !useBackdropGroup;

    // Share the parent AdaptiveLiquidGlassLayer whenever inside a scope!
    // Tints are applied via an inner translucent wash rather than spawning
    // a separate full-screen framebuffer copy per button.
    final needsOwnLayer = isModal || scope == null;

    final shape = isCircular
        ? const LiquidOval()
        : LiquidRoundedSuperellipse(borderRadius: borderRadius);

    final effectiveQuality = scope?.quality ?? quality;

    final settings = needsOwnLayer
        ? DiaryGlassTheme.optionalSettingsFor(
            context,
            variant: variant,
            tint: tintOverride,
            isModal: isModal,
          )
        : null;

    final tintWash = (!needsOwnLayer && tintOverride != null)
        ? tintOverride!.withValues(alpha: p.isLight ? 0.18 : 0.24)
        : null;

    final rimmedContent = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        color: tintWash,
        border: Border.all(
          color: tintOverride != null
              ? Color.lerp(
                  Colors.white.withValues(alpha: p.isLight ? 0.65 : 0.24),
                  tintOverride!,
                  0.35,
                )!
              : Colors.white.withValues(
                  alpha: p.isLight
                      ? (variant == GlassVariant.clear ? 0.65 : 0.55)
                      : (variant == GlassVariant.clear ? 0.24 : 0.18),
                ),
          width: 0.8,
        ),
      ),
      child: content,
    );

    final glass = settings != null
        ? GlassContainer(
            shape: shape,
            quality: effectiveQuality,
            useOwnLayer: needsOwnLayer,
            settings: settings,
            padding: EdgeInsets.zero,
            child: rimmedContent,
          )
        : GlassContainer(
            shape: shape,
            quality: effectiveQuality,
            useOwnLayer: needsOwnLayer,
            padding: EdgeInsets.zero,
            child: rimmedContent,
          );

    final elevated = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: (tintOverride ?? Colors.black).withValues(
              alpha: p.isLight
                  ? (tintOverride != null ? 0.14 : 0.07)
                  : (tintOverride != null ? 0.24 : 0.26),
            ),
            blurRadius: isModal ? 26 : 14,
            offset: Offset(0, isModal ? 12 : 5),
            spreadRadius: -3,
          ),
        ],
      ),
      child: glass,
    );

    if (isModal) {
      return GlassBackdropGroup(enabled: false, child: elevated);
    }
    return elevated;
  }
}

/// Reusable circular Liquid Glass icon button with elastic spring feedback.
class LiquidGlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final double size;
  final double iconSize;
  final Color? iconColor;
  final Color? tint;
  final bool grouped;
  final GlassVariant variant;

  const LiquidGlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.size = 42,
    this.iconSize = 20,
    this.iconColor,
    this.tint,
    this.grouped = false,
    this.variant = GlassVariant.regular,
  });

  @override
  Widget build(BuildContext context) {
    final color = iconColor ?? Theme.of(context).colorScheme.onSurface;
    final content = SizedBox.square(
      dimension: size,
      child: Center(
        child: Icon(icon, size: iconSize, color: color),
      ),
    );

    final button = grouped
        ? LiquidGlassSurface.grouped(
            isCircular: true,
            variant: variant,
            tintOverride: tint,
            onTap: onTap,
            stretchOnTouch: true,
            inflateOnTouch: true,
            child: content,
          )
        : LiquidGlassSurface(
            isCircular: true,
            variant: variant,
            tintOverride: tint,
            onTap: onTap,
            stretchOnTouch: true,
            inflateOnTouch: true,
            child: content,
          );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

/// Presents a fast, zero-hitch Liquid Glass bottom sheet using Flutter's
/// `showModalBottomSheet` wrapped in `LiquidGlassSurface` instead of
/// `GlassModalSheet.show`, eliminating multi-second first-open shader/layout stalls.
Future<T?> showLiquidGlassModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  dynamic morphFrom,
  Set<GlassSheetDetent> detents = const {GlassSheetDetent.fitted},
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: false,
    builder: (ctx) {
      final p = ctx.palette;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: LiquidGlassSurface(
          borderRadius: 30,
          useBackdropGroup: false,
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: p.inkMuted.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Flexible(
                child: Material(
                  type: MaterialType.transparency,
                  child: builder(ctx),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Presents a centered Liquid Glass dialog with an elastic iOS-style spring pop.
Future<T?> showLiquidGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.36),
    transitionDuration: const Duration(milliseconds: 340),
    pageBuilder: (ctx, _, __) => builder(ctx),
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      final scaleCurve = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      );
      final fadeCurve = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: fadeCurve,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.88, end: 1.0).animate(scaleCurve),
          child: child,
        ),
      );
    },
  );
}
