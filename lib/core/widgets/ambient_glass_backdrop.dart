import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/diary_palette.dart';

/// Rich aurora mesh backdrop with stronger mood-driven colors and a deep
/// obsidian/charcoal atmosphere for dark moods (sad / depressed).
class AmbientGlassBackdrop extends StatelessWidget {
  final Color? moodAccent;

  const AmbientGlassBackdrop({super.key, this.moodAccent});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hasMood = moodAccent != null;
    final targetPrimary = moodAccent ?? p.accent;

    return RepaintBoundary(
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: targetPrimary),
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
        builder: (context, animatedPrimary, _) {
          final primary = animatedPrimary ?? targetPrimary;
          return CustomPaint(
            painter: _AuroraMeshPainter(
              isLight: p.isLight,
              hasMood: hasMood,
              baseTop: p.background,
              baseBottom: p.backgroundGradientEnd,
              primary: primary,
              defaultSecondary: p.accentSecondary,
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}

class _AuroraMeshPainter extends CustomPainter {
  final bool isLight;
  final bool hasMood;
  final Color baseTop;
  final Color baseBottom;
  final Color primary;
  final Color defaultSecondary;

  const _AuroraMeshPainter({
    required this.isLight,
    required this.hasMood,
    required this.baseTop,
    required this.baseBottom,
    required this.primary,
    required this.defaultSecondary,
  });

  Color _shiftHue(
    Color color,
    double degrees, {
    double? saturation,
    double? lightness,
  }) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withHue((hsl.hue + degrees) % 360)
        .withSaturation((saturation ?? hsl.saturation).clamp(0.0, 1.0))
        .withLightness((lightness ?? hsl.lightness).clamp(0.0, 1.0))
        .toColor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final primaryHsl = HSLColor.fromColor(primary);
    final isDarkObsidianMood = hasMood && primaryHsl.lightness < 0.26;

    if (isDarkObsidianMood) {
      _paintObsidianMood(canvas, size, rect);
      return;
    }

    // Derive a rich harmonious secondary tone when a mood is active so the
    // mood's color feels bold and unmistakable instead of washed out.
    final secondary = hasMood
        ? _shiftHue(
            primary,
            26,
            saturation: (primaryHsl.saturation + 0.08).clamp(0.55, 1.0),
            lightness: isLight ? 0.56 : 0.46,
          )
        : defaultSecondary;

    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(baseTop, primary, isLight ? 0.16 : 0.22)!,
          Color.lerp(baseBottom, primary, isLight ? 0.08 : 0.12)!,
          Color.lerp(baseBottom, secondary, isLight ? 0.18 : 0.24)!,
        ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    final warmHighlight = _shiftHue(
      primary,
      36,
      saturation: isLight ? 0.90 : 0.94,
      lightness: isLight ? 0.62 : 0.54,
    );
    final coolHighlight = _shiftHue(
      secondary,
      -34,
      saturation: isLight ? 0.88 : 0.92,
      lightness: isLight ? 0.58 : 0.50,
    );

    _drawOrb(
      canvas,
      center: Offset(size.width * 0.88, size.height * 0.10),
      radius: size.width * 0.82,
      color: primary,
      opacity: isLight ? 0.54 : 0.62,
    );
    _drawOrb(
      canvas,
      center: Offset(size.width * 0.08, size.height * 0.36),
      radius: size.width * 0.76,
      color: secondary,
      opacity: isLight ? 0.44 : 0.52,
    );
    _drawOrb(
      canvas,
      center: Offset(size.width * 0.86, size.height * 0.64),
      radius: size.width * 0.70,
      color: warmHighlight,
      opacity: isLight ? 0.40 : 0.46,
    );
    _drawOrb(
      canvas,
      center: Offset(size.width * 0.22, size.height * 0.90),
      radius: size.width * 0.84,
      color: coolHighlight,
      opacity: isLight ? 0.44 : 0.52,
    );

    _drawAuroraRibbon(
      canvas,
      size: size,
      yStartFactor: 0.16,
      yControlFactor: 0.34,
      yEndFactor: 0.24,
      strokeWidth: size.width * 0.24,
      colors: [
        primary.withValues(alpha: 0.0),
        primary.withValues(alpha: isLight ? 0.24 : 0.28),
        warmHighlight.withValues(alpha: isLight ? 0.20 : 0.24),
        warmHighlight.withValues(alpha: 0.0),
      ],
    );
    _drawAuroraRibbon(
      canvas,
      size: size,
      yStartFactor: 0.74,
      yControlFactor: 0.54,
      yEndFactor: 0.82,
      strokeWidth: size.width * 0.28,
      colors: [
        coolHighlight.withValues(alpha: 0.0),
        secondary.withValues(alpha: isLight ? 0.20 : 0.24),
        coolHighlight.withValues(alpha: isLight ? 0.22 : 0.24),
        coolHighlight.withValues(alpha: 0.0),
      ],
    );

    _drawSpecularArcs(canvas, size, rect, primary);
  }

  /// Deep charcoal / obsidian monochrome atmosphere for Sad & Depressed moods.
  void _paintObsidianMood(Canvas canvas, Size size, Rect rect) {
    final deepTop = isLight
        ? Color.lerp(const Color(0xFFD5DAE3), primary, 0.38)!
        : Color.lerp(const Color(0xFF040507), primary, 0.45)!;
    final deepMid = isLight
        ? Color.lerp(const Color(0xFFC4CBD8), primary, 0.46)!
        : const Color(0xFF07090E);
    final deepBottom = isLight
        ? Color.lerp(const Color(0xFFB3BCCB), primary, 0.55)!
        : Color.lerp(const Color(0xFF030406), primary, 0.30)!;

    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [deepTop, deepMid, deepBottom],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    final smoke = isLight ? primary : const Color(0xFF282E3D);
    final shadow = isLight ? const Color(0xFF0E1117) : const Color(0xFF000000);
    final ash = isLight ? const Color(0xFF3E4658) : const Color(0xFF3B4254);

    _drawOrb(
      canvas,
      center: Offset(size.width * 0.86, size.height * 0.12),
      radius: size.width * 0.84,
      color: smoke,
      opacity: isLight ? 0.52 : 0.42,
    );
    _drawOrb(
      canvas,
      center: Offset(size.width * 0.10, size.height * 0.42),
      radius: size.width * 0.78,
      color: shadow,
      opacity: isLight ? 0.36 : 0.65,
    );
    _drawOrb(
      canvas,
      center: Offset(size.width * 0.78, size.height * 0.74),
      radius: size.width * 0.72,
      color: ash,
      opacity: isLight ? 0.30 : 0.24,
    );

    _drawAuroraRibbon(
      canvas,
      size: size,
      yStartFactor: 0.20,
      yControlFactor: 0.36,
      yEndFactor: 0.26,
      strokeWidth: size.width * 0.24,
      colors: [
        ash.withValues(alpha: 0.0),
        ash.withValues(alpha: isLight ? 0.18 : 0.16),
        smoke.withValues(alpha: isLight ? 0.22 : 0.18),
        smoke.withValues(alpha: 0.0),
      ],
    );

    _drawSpecularArcs(canvas, size, rect, ash);
  }

  void _drawSpecularArcs(Canvas canvas, Size size, Rect rect, Color tone) {
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          Colors.white.withValues(alpha: isLight ? 0.40 : 0.14),
          tone.withValues(alpha: isLight ? 0.20 : 0.22),
          Colors.transparent,
        ],
      ).createShader(rect);

    canvas.drawArc(
      Rect.fromCircle(
        center: Offset(size.width * 0.92, size.height * 0.14),
        radius: size.width * 0.56,
      ),
      math.pi * 0.55,
      math.pi * 0.75,
      false,
      arcPaint,
    );

    canvas.drawArc(
      Rect.fromCircle(
        center: Offset(size.width * 0.08, size.height * 0.78),
        radius: size.width * 0.62,
      ),
      -math.pi * 0.45,
      math.pi * 0.70,
      false,
      arcPaint,
    );
  }

  void _drawOrb(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
    required double opacity,
  }) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: opacity),
          color.withValues(alpha: opacity * 0.42),
          color.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, paint);
  }

  void _drawAuroraRibbon(
    Canvas canvas, {
    required Size size,
    required double yStartFactor,
    required double yControlFactor,
    required double yEndFactor,
    required double strokeWidth,
    required List<Color> colors,
  }) {
    final path = Path()
      ..moveTo(-size.width * 0.15, size.height * yStartFactor)
      ..quadraticBezierTo(
        size.width * 0.48,
        size.height * yControlFactor,
        size.width * 1.15,
        size.height * yEndFactor,
      );

    final shader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: colors,
      stops: const [0.0, 0.35, 0.70, 1.0],
    ).createShader(Offset.zero & size);

    final outerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 1.35
      ..strokeCap = StrokeCap.round
      ..shader = shader;

    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 0.65
      ..strokeCap = StrokeCap.round
      ..shader = shader;

    canvas.drawPath(path, outerPaint);
    canvas.drawPath(path, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _AuroraMeshPainter old) {
    return old.isLight != isLight ||
        old.hasMood != hasMood ||
        old.baseTop != baseTop ||
        old.baseBottom != baseBottom ||
        old.primary != primary ||
        old.defaultSecondary != defaultSecondary;
  }
}
