import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../domain/models/mood.dart';
import '../theme/diary_palette.dart';

/// Mood-driven GPU fragment shader backdrop with radial liquid shockwave
/// transitions, smart battery/typing time dilation, and a seamless CustomPainter
/// fallback while the shader program preloads.
class AmbientGlassBackdrop extends StatefulWidget {
  final DiaryMood? mood;
  final Color? moodAccent;

  /// Normalized (0..1) screen position of the tapped mood pill so the radial
  /// shockwave expands directly from the user's finger.
  final Offset? touchOrigin;

  /// Slows shader motion during Focus Mode or active keyboard typing to save
  /// battery and prevent visual distraction while writing.
  final bool isFocusMode;

  const AmbientGlassBackdrop({
    super.key,
    this.mood,
    this.moodAccent,
    this.touchOrigin,
    this.isFocusMode = false,
  });

  @override
  State<AmbientGlassBackdrop> createState() => _AmbientGlassBackdropState();
}

class _AmbientGlassBackdropState extends State<AmbientGlassBackdrop>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static ui.FragmentProgram? _cachedProgram;
  static Future<ui.FragmentProgram>? _loadingFuture;

  ui.FragmentShader? _shader;
  late final Ticker _ticker;
  late final AnimationController _transitionCtrl;

  Duration _lastTick = Duration.zero;
  double _elapsedSeconds = 0.0;
  bool _appActive = true;

  double _currMoodId = 0.0;
  double _prevMoodId = 0.0;
  Color? _currMoodColor;
  Color? _prevMoodColor;
  Offset _waveOrigin = const Offset(0.5, 0.18);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final initialMood = widget.mood ?? _inferMoodFromColor(widget.moodAccent);
    _currMoodId = _moodToShaderId(initialMood);
    _prevMoodId = _currMoodId;
    _currMoodColor = initialMood?.color ?? widget.moodAccent;
    _prevMoodColor = _currMoodColor;
    if (widget.touchOrigin != null) {
      _waveOrigin = widget.touchOrigin!;
    }

    _transitionCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 880),
      value: 1.0,
    );

    _ticker = createTicker(_onTick);
    _ensureShaderLoaded();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTickerState();
  }

  @override
  void didUpdateWidget(covariant AmbientGlassBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);

    final nextMood = widget.mood ?? _inferMoodFromColor(widget.moodAccent);
    final nextId = _moodToShaderId(nextMood);
    final nextColor = nextMood?.color ?? widget.moodAccent;

    if (nextId != _currMoodId || nextColor != _currMoodColor) {
      _prevMoodId = _currMoodId;
      _prevMoodColor = _currMoodColor;
      _currMoodId = nextId;
      _currMoodColor = nextColor;
      if (widget.touchOrigin != null) {
        _waveOrigin = Offset(
          widget.touchOrigin!.dx.clamp(0.0, 1.0),
          widget.touchOrigin!.dy.clamp(0.0, 1.0),
        );
      }
      _transitionCtrl.forward(from: 0.0);
    }

    _syncTickerState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _syncTickerState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _transitionCtrl.dispose();
    _shader?.dispose();
    super.dispose();
  }

  static double _moodToShaderId(DiaryMood? mood) {
    return switch (mood) {
      null => 0.0,
      DiaryMood.joyful => 1.0,
      DiaryMood.calm => 2.0,
      DiaryMood.grateful => 3.0,
      DiaryMood.excited => 4.0,
      DiaryMood.neutral => 5.0,
      DiaryMood.tired => 6.0,
      DiaryMood.anxious => 7.0,
      DiaryMood.sad => 8.0,
      DiaryMood.angry => 9.0,
    };
  }

  static DiaryMood? _inferMoodFromColor(Color? color) {
    if (color == null) return null;
    for (final m in DiaryMood.values) {
      if (m.color == color) return m;
    }
    return null;
  }

  Future<void> _ensureShaderLoaded() async {
    try {
      final program = _cachedProgram ??
          await (_loadingFuture ??=
              ui.FragmentProgram.fromAsset('shaders/mood_atmosphere.frag'));
      _cachedProgram = program;
      if (!mounted) return;
      setState(() {
        _shader = program.fragmentShader();
      });
      _syncTickerState();
    } catch (_) {
      // Fallback CustomPainter remains active if shaders are unavailable.
    }
  }

  void _syncTickerState() {
    if (!mounted) return;
    final tickerEnabled = TickerMode.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final shouldRun = _shader != null && _appActive && tickerEnabled && !reduceMotion;

    if (shouldRun && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final rawDt = (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;
    final clampedDt = rawDt.clamp(0.0, 0.05);

    // Smoothly slow down animation pace when typing or in Focus Mode.
    final keyboardOpen =
        mounted && MediaQuery.viewInsetsOf(context).bottom > 80.0;
    final timeScale = (widget.isFocusMode || keyboardOpen) ? 0.28 : 1.0;

    setState(() {
      _elapsedSeconds = (_elapsedSeconds + clampedDt * timeScale) % 3600.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final currPrimary = _currMoodColor ?? p.accent;
    final prevPrimary = _prevMoodColor ?? p.accent;
    final activeShader = _shader;

    if (activeShader != null) {
      return RepaintBoundary(
        child: AnimatedBuilder(
          animation: _transitionCtrl,
          builder: (context, _) {
            return CustomPaint(
              painter: _MoodShaderPainter(
                shader: activeShader,
                time: _elapsedSeconds,
                isLight: p.isLight,
                currMoodId: _currMoodId,
                prevMoodId: _prevMoodId,
                transition: _transitionCtrl.value,
                touchOrigin: _waveOrigin,
                baseTop: p.background,
                baseBottom: p.backgroundGradientEnd,
                currPrimary: currPrimary,
                prevPrimary: prevPrimary,
                defaultSecondary: p.accentSecondary,
              ),
              child: const SizedBox.expand(),
            );
          },
        ),
      );
    }

    // Seamless fallback while shader program initializes on first launch.
    final hasMood = _currMoodColor != null;
    return RepaintBoundary(
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: currPrimary),
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
        builder: (context, animatedPrimary, _) {
          final primary = animatedPrimary ?? currPrimary;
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

class _MoodShaderPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final double time;
  final bool isLight;
  final double currMoodId;
  final double prevMoodId;
  final double transition;
  final Offset touchOrigin;
  final Color baseTop;
  final Color baseBottom;
  final Color currPrimary;
  final Color prevPrimary;
  final Color defaultSecondary;

  const _MoodShaderPainter({
    required this.shader,
    required this.time,
    required this.isLight,
    required this.currMoodId,
    required this.prevMoodId,
    required this.transition,
    required this.touchOrigin,
    required this.baseTop,
    required this.baseBottom,
    required this.currPrimary,
    required this.prevPrimary,
    required this.defaultSecondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 0..1: uResolution
    shader.setFloat(0, size.width);
    shader.setFloat(1, size.height);
    // 2: uTime
    shader.setFloat(2, time);
    // 3: uIsLight
    shader.setFloat(3, isLight ? 1.0 : 0.0);
    // 4..6: uCurrMoodId, uPrevMoodId, uTransition
    shader.setFloat(4, currMoodId);
    shader.setFloat(5, prevMoodId);
    shader.setFloat(6, transition);
    // 7..8: uTouchOrigin
    shader.setFloat(7, touchOrigin.dx);
    shader.setFloat(8, touchOrigin.dy);
    // 9..11: uBaseTop
    shader.setFloat(9, baseTop.r);
    shader.setFloat(10, baseTop.g);
    shader.setFloat(11, baseTop.b);
    // 12..14: uBaseBottom
    shader.setFloat(12, baseBottom.r);
    shader.setFloat(13, baseBottom.g);
    shader.setFloat(14, baseBottom.b);
    // 15..17: uCurrPrimary
    shader.setFloat(15, currPrimary.r);
    shader.setFloat(16, currPrimary.g);
    shader.setFloat(17, currPrimary.b);
    // 18..20: uPrevPrimary
    shader.setFloat(18, prevPrimary.r);
    shader.setFloat(19, prevPrimary.g);
    shader.setFloat(20, prevPrimary.b);
    // 21..23: uDefaultSecondary
    shader.setFloat(21, defaultSecondary.r);
    shader.setFloat(22, defaultSecondary.g);
    shader.setFloat(23, defaultSecondary.b);

    final paint = Paint()..shader = shader;
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant _MoodShaderPainter old) {
    return old.time != time ||
        old.transition != transition ||
        old.currMoodId != currMoodId ||
        old.prevMoodId != prevMoodId ||
        old.isLight != isLight ||
        old.currPrimary != currPrimary;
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