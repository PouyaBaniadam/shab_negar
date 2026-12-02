import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/diary_palette.dart';
import '../../core/widgets/ambient_glass_backdrop.dart';
import '../../domain/models/mood.dart';
import '../../l10n/l10n_extension.dart';

/// Cinematic nocturnal Liquid Glass splash screen crafted for "ShabNegar":
/// - Live nocturnal GPU shader backdrop + orbiting crescent-moon astral halo.
/// - Converging starlight dust motes & expanding liquid shockwave rings.
/// - 3D glass prism emblem with a diagonal specular shimmer sweep.
/// - Portal zoom-through transition into `HomeScreen`.
class ShabNegarSplashScreen extends StatefulWidget {
  final Future<void> initializationFuture;
  final Widget homeScreen;

  const ShabNegarSplashScreen({
    super.key,
    required this.initializationFuture,
    required this.homeScreen,
  });

  @override
  State<ShabNegarSplashScreen> createState() => _ShabNegarSplashScreenState();
}

class _ShabNegarSplashScreenState extends State<ShabNegarSplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introCtrl;
  late final AnimationController _orbitCtrl;
  bool _isReady = false;

  @override
  void initState() {
    super.initState();
    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    )..forward();

    _orbitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat();

    _awaitBoot();
  }

  Future<void> _awaitBoot() async {
    final minDisplay = Future<void>.delayed(const Duration(milliseconds: 980));
    try {
      await Future.wait([widget.initializationFuture, minDisplay]);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _isReady = true);
  }

  @override
  void dispose() {
    _introCtrl.dispose();
    _orbitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 560),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final isSplash = child.key == const ValueKey('shab_negar_splash');
        if (isSplash) {
// Portal zoom-out dissolve as the splash screen gives way to HomeScreen.
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 1.12, end: 1.0).animate(animation),
              child: child,
            ),
          );
        }
        return FadeTransition(opacity: animation, child: child);
      },
      child: _isReady ? widget.homeScreen : _buildSplashBody(context),
    );
  }

  Widget _buildSplashBody(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;

    final emblemScale = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.0, 0.68, curve: Curves.easeOutBack),
    );
    final emblemFade = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );
    final shimmerSweep = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.22, 0.88, curve: Curves.easeInOutCubic),
    );
    final titleReveal = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.30, 0.85, curve: Curves.easeOutCubic),
    );

    return Scaffold(
      key: const ValueKey('shab_negar_splash'),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const AmbientGlassBackdrop(mood: DiaryMood.neutral),

// Orbiting crescent-moon halo, starlight particles & liquid ripples.
          Center(
            child: AnimatedBuilder(
              animation: Listenable.merge([_introCtrl, _orbitCtrl]),
              builder: (_, __) {
                return CustomPaint(
                  size: const Size.square(320),
                  painter: _NocturnalAstralHaloPainter(
                    introProgress: _introCtrl.value,
                    orbitPhase: _orbitCtrl.value * 2 * math.pi,
                    accent: p.accent,
                    secondary: p.accentSecondary,
                    isLight: p.isLight,
                  ),
                );
              },
            ),
          ),

// Central Liquid Glass emblem prism + choreographed title reveal.
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FadeTransition(
                  opacity: emblemFade,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.72, end: 1.0)
                        .animate(emblemScale),
                    child: AnimatedBuilder(
                      animation: shimmerSweep,
                      builder: (context, child) {
                        final sweepPos = -1.3 + shimmerSweep.value * 2.6;
                        return Container(
                          width: 118,
                          height: 118,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(36),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: p.isLight
                                  ? [
                                      Colors.white.withValues(alpha: 0.82),
                                      Colors.white.withValues(alpha: 0.54),
                                    ]
                                  : [
                                      const Color(0xFF1E2946)
                                          .withValues(alpha: 0.76),
                                      const Color(0xFF0F1526)
                                          .withValues(alpha: 0.68),
                                    ],
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(
                                alpha: p.isLight ? 0.90 : 0.28,
                              ),
                              width: 1.3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: p.accent.withValues(
                                  alpha: p.isLight ? 0.22 : 0.36,
                                ),
                                blurRadius: 36,
                                spreadRadius: -2,
                              ),
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: p.isLight ? 0.08 : 0.42,
                                ),
                                blurRadius: 24,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(35),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
// Inner ambient aura behind the emblem
                                Container(
                                  width: 78,
                                  height: 78,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [
                                        p.accent.withValues(alpha: 0.28),
                                        p.accentSecondary
                                            .withValues(alpha: 0.0),
                                      ],
                                    ),
                                  ),
                                ),
                                child!,
// Diagonal specular glass shimmer sweep
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment(
                                            sweepPos - 0.45,
                                            sweepPos - 0.45,
                                          ),
                                          end: Alignment(
                                            sweepPos + 0.45,
                                            sweepPos + 0.45,
                                          ),
                                          colors: [
                                            Colors.white.withValues(alpha: 0.0),
                                            Colors.white.withValues(
                                              alpha: p.isLight ? 0.48 : 0.26,
                                            ),
                                            Colors.white.withValues(alpha: 0.0),
                                          ],
                                          stops: const [0.0, 0.5, 1.0],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      child: Image.asset(
                        'assets/images/shab_negar_emblem.png',
                        width: 70,
                        height: 70,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                AnimatedBuilder(
                  animation: titleReveal,
                  builder: (context, child) {
                    final v = titleReveal.value;
                    return Opacity(
                      opacity: v,
                      child: Transform.translate(
                        offset: Offset(0, (1.0 - v) * 14),
                        child: child,
                      ),
                    );
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l.appTitle,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 27,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: 48,
                        height: 3.5,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          gradient: LinearGradient(
                            colors: [p.accent, p.accentSecondary],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: p.accent.withValues(alpha: 0.45),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NocturnalAstralHaloPainter extends CustomPainter {
  final double introProgress;
  final double orbitPhase;
  final Color accent;
  final Color secondary;
  final bool isLight;

  const _NocturnalAstralHaloPainter({
    required this.introProgress,
    required this.orbitPhase,
    required this.accent,
    required this.secondary,
    required this.isLight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 - 22);

// 1. Expanding liquid shockwave rings
    for (int i = 0; i < 2; i++) {
      final t = ((orbitPhase / (2 * math.pi)) + i * 0.5) % 1.0;
      final radius = 58.0 + t * 88.0;
      final alpha = (1.0 - t) * (isLight ? 0.20 : 0.26) * introProgress;
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * (1.0 - t) + 0.4
        ..color = Color.lerp(accent, secondary, t)!
            .withValues(alpha: alpha.clamp(0.0, 1.0));
      canvas.drawCircle(center, radius, ringPaint);
    }

// 2. Rotating iridescent crescent-moon arc around the emblem
    final arcRadius = 78.0 + math.sin(orbitPhase * 2) * 2.5;
    final arcRect = Rect.fromCircle(center: center, radius: arcRadius);
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        transform: GradientRotation(orbitPhase),
        colors: [
          accent.withValues(alpha: 0.0),
          accent.withValues(alpha: 0.65 * introProgress),
          secondary.withValues(alpha: 0.85 * introProgress),
          Colors.white.withValues(alpha: (isLight ? 0.7 : 0.9) * introProgress),
          accent.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.35, 0.65, 0.82, 1.0],
      ).createShader(arcRect);
    canvas.drawCircle(center, arcRadius, arcPaint);

// 3. Orbiting starlight dust motes
    const moteCount = 10;
    for (int i = 0; i < moteCount; i++) {
      final fi = i.toDouble();
      final angle =
          orbitPhase * (i.isEven ? 0.8 : -0.6) + fi * (math.pi * 2 / moteCount);
      final dist = 68.0 + (i % 3) * 18.0 + math.sin(orbitPhase * 2 + fi) * 6.0;
      final pos = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );
      final twinkle =
          (0.4 + 0.6 * math.sin(orbitPhase * 3 + fi * 1.7)) * introProgress;
      final moteRadius = 1.6 + (i % 2) * 1.1;

      final glowPaint = Paint()
        ..color = (i.isEven ? accent : secondary)
            .withValues(alpha: (twinkle * 0.45).clamp(0.0, 1.0))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      canvas.drawCircle(pos, moteRadius * 2.2, glowPaint);

      final corePaint = Paint()
        ..color =
            Colors.white.withValues(alpha: (twinkle * 0.85).clamp(0.0, 1.0));
      canvas.drawCircle(pos, moteRadius * 0.8, corePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _NocturnalAstralHaloPainter old) =>
      old.introProgress != introProgress ||
      old.orbitPhase != orbitPhase ||
      old.isLight != isLight;
}
