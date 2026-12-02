import 'package:flutter/material.dart';
import '../theme/diary_palette.dart';

/// Soft progressive edge veil behind floating Liquid Glass chrome so scrolling
/// content melts gently at screen edges while remaining vivid enough to refract
/// dramatically through the floating glass lenses above.
class LiquidScrollEdgeFade extends StatelessWidget {
  final bool isTop;
  final double height;
  final Color? moodAccent;

  const LiquidScrollEdgeFade({
    super.key,
    required this.isTop,
    this.height = 112,
    this.moodAccent,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final base = moodAccent != null
        ? Color.lerp(p.background, moodAccent, p.isLight ? 0.14 : 0.18)!
        : p.background;

    final colors = [
      base.withValues(alpha: p.isLight ? 0.72 : 0.78),
      base.withValues(alpha: p.isLight ? 0.34 : 0.40),
      base.withValues(alpha: 0.0),
    ];

    return IgnorePointer(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: isTop ? Alignment.topCenter : Alignment.bottomCenter,
              end: isTop ? Alignment.bottomCenter : Alignment.topCenter,
              colors: colors,
              stops: const [0.0, 0.52, 1.0],
            ),
          ),
        ),
      ),
    );
  }
}
