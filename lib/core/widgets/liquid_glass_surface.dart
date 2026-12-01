import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../theme/diary_palette.dart';
import '../theme/glass_theme.dart';

/// Internal marker so child glass surfaces know whether a shared
/// AdaptiveLiquidGlassLayer already exists above them.
class _GlassScopeMarker extends InheritedWidget {
  final GlassQuality quality;

  const _GlassScopeMarker({
    required this.quality,
    required super.child,
  });

  static _GlassScopeMarker? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_GlassScopeMarker>();
  }

  @override
  bool updateShouldNotify(covariant _GlassScopeMarker oldWidget) =>
      oldWidget.quality != quality;
}

/// Shared glass layer scope for fixed headers, toolbars, and bottom docks.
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
    return _GlassScopeMarker(
      quality: quality,
      child: AdaptiveLiquidGlassLayer(
        quality: quality,
        settings: DiaryGlassTheme.settingsFor(context, variant: variant),
        child: child,
      ),
    );
  }
}

/// Groups related glass controls inside a unified liquid capsule.
class LiquidGlassPillGroup extends StatelessWidget {
  final Widget child;
  final double blend;
  final GlassVariant variant;
  final bool useBackdropGroup;
  final EdgeInsetsGeometry padding;

  const LiquidGlassPillGroup({
    super.key,
    required this.child,
    this.blend = 14.0,
    this.variant = GlassVariant.regular,
    this.useBackdropGroup = true,
    this.padding = const EdgeInsets.all(5),
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      borderRadius: 28,
      variant: variant,
      padding: padding,
      child: child,
    );
  }
}

/// Single reusable Liquid Glass container powered by `liquid_glass_widgets`.
class LiquidGlassSurface extends StatefulWidget {
  final Widget child;
  final double borderRadius;
  final bool isCircular;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? tintOverride;
  final GlassVariant variant;
  final GlassQuality quality;
  final VoidCallback? onTap;
  final bool stretchOnTouch;

  /// Avoids nested shader passes when placed inside another glass card
  /// (e.g. inline media cards inside the editor/reader card).
  final bool isNested;

  /// Kept optional for API compatibility across dialogs and sheets.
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
    this.onTap,
    this.stretchOnTouch = false,
    this.isNested = false,
    this.useBackdropGroup = true,
  });

  /// Pill item rendered inside `LiquidGlassPillGroup`.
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
  })  : isNested = true,
        useBackdropGroup = true;

  @override
  State<LiquidGlassSurface> createState() => _LiquidGlassSurfaceState();
}

class _LiquidGlassSurfaceState extends State<LiquidGlassSurface> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final effectiveRadius = widget.isCircular ? 999.0 : widget.borderRadius;
    final radius = BorderRadius.circular(effectiveRadius);

    Widget content = widget.padding != null
        ? Padding(padding: widget.padding!, child: widget.child)
        : widget.child;

    if (widget.onTap != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          splashColor: Colors.white.withValues(alpha: 0.14),
          highlightColor: Colors.white.withValues(alpha: 0.07),
          onHighlightChanged: widget.stretchOnTouch
              ? (down) {
                  if (_pressed != down) setState(() => _pressed = down);
                }
              : null,
          onTap: widget.onTap,
          child: content,
        ),
      );
    }

    Widget surface;
    if (widget.isNested) {
      final baseTint = widget.tintOverride;
      final bgColor = baseTint != null
          ? baseTint.withValues(alpha: p.isLight ? 0.22 : 0.26)
          : (p.isLight
              ? Colors.white.withValues(alpha: 0.36)
              : Colors.white.withValues(alpha: 0.10));
      final borderColor = baseTint != null
          ? baseTint.withValues(alpha: 0.45)
          : (p.isLight
              ? Colors.white.withValues(alpha: 0.65)
              : Colors.white.withValues(alpha: 0.20));

      surface = ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            color: bgColor,
            border: Border.all(color: borderColor, width: 1.0),
          ),
          child: content,
        ),
      );
    } else {
      final scope = _GlassScopeMarker.maybeOf(context);
      final needsOwnLayer = scope == null || widget.tintOverride != null;
      final shape = widget.isCircular
          ? const LiquidOval()
          : LiquidRoundedSuperellipse(borderRadius: widget.borderRadius);

      surface = GlassContainer(
        shape: shape,
        quality: scope?.quality ?? widget.quality,
        useOwnLayer: needsOwnLayer,
        settings: DiaryGlassTheme.settingsFor(
          context,
          variant: widget.variant,
          tint: widget.tintOverride,
          isModal: !widget.useBackdropGroup,
        ),
        padding: EdgeInsets.zero,
        child: content,
      );
    }

    if (widget.stretchOnTouch && widget.onTap != null) {
      surface = AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: surface,
      );
    }

    if (widget.margin != null) {
      surface = Padding(padding: widget.margin!, child: surface);
    }

    return surface;
  }
}

/// Reusable circular Liquid Glass icon button.
class LiquidGlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final double size;
  final double iconSize;
  final Color? iconColor;
  final Color? tint;
  final bool grouped;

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
            tintOverride: tint,
            onTap: onTap,
            stretchOnTouch: true,
            child: content,
          )
        : LiquidGlassSurface(
            isCircular: true,
            tintOverride: tint,
            onTap: onTap,
            stretchOnTouch: true,
            child: content,
          );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}
