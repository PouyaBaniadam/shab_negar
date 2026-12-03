import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../domain/models/mood.dart';
import '../theme/diary_palette.dart';

/// Lightweight notifier driving CustomPainter repaints directly in the paint
/// phase without triggering any Flutter widget tree `setState` rebuilds.
class _ShaderClock extends ChangeNotifier {
  double elapsedSeconds = 0.0;

  void advance(double deltaSeconds) {
    elapsedSeconds = (elapsedSeconds + deltaSeconds) % 3600.0;
    notifyListeners();
  }
}

/// Mood-driven GPU fragment shader backdrop with radial liquid shockwave
/// transitions, zero-rebuild paint-phase ticking, smart frame pacing,
/// and static zero-cost rendering when no mood is selected (`HomeScreen`).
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

  /// Preloads the fragment shader binary AND warms up the GPU pipeline state
  /// object (PSO) on an offscreen canvas during splash screen so the first
  /// navigation to `DiaryDetailScreen` never hitches.
  static Future<void> preload() async {
    try {
      final program = await _AmbientGlassBackdropState._loadProgram();
      final shader = program.fragmentShader();
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 16, 16));

      // Populate all 24 uniform slots and force the GPU driver to compile
      // both steady and transition branches.
      for (int i = 0; i < 24; i++) {
        shader.setFloat(i, 1.0);
      }
      shader.setFloat(0, 16.0);
      shader.setFloat(1, 16.0);
      shader.setFloat(4, 1.0); // Joyful branch
      shader.setFloat(5, 8.0); // Sad branch (rain droplets)
      shader.setFloat(6, 0.5); // Mid-transition branch

      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 16, 16),
        Paint()..shader = shader,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(4, 4);
      image.dispose();
      picture.dispose();
      shader.dispose();
    } catch (_) {
      // Safely ignore if shaders are unsupported on the current target.
    }
  }

  @override
  State<AmbientGlassBackdrop> createState() => _AmbientGlassBackdropState();
}

class _AmbientGlassBackdropState extends State<AmbientGlassBackdrop>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static ui.FragmentProgram? _cachedProgram;
  static Future<ui.FragmentProgram>? _loadingFuture;

  static Future<ui.FragmentProgram> _loadProgram() {
    return _loadingFuture ??=
        ui.FragmentProgram.fromAsset('shaders/mood_atmosphere.frag')
            .then((program) {
      _cachedProgram = program;
      return program;
    });
  }

  ui.FragmentShader? _shader;
  final _ShaderClock _clock = _ShaderClock();
  late final Ticker _ticker;
  late final AnimationController _transitionCtrl;
  late final Listenable _painterRepaint;

  Duration _lastTick = Duration.zero;
  Duration _lastFramePaint = Duration.zero;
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
      duration: const Duration(milliseconds: 820),
      value: 1.0,
    )..addStatusListener((_) => _syncTickerState());

    _painterRepaint = Listenable.merge([_clock, _transitionCtrl]);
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
    _clock.dispose();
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
      DiaryMood.hopeful => 10.0,
      DiaryMood.inspired => 11.0,
      DiaryMood.nostalgic => 12.0,
      DiaryMood.lonely => 13.0,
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
    if (_cachedProgram != null) {
      _shader = _cachedProgram!.fragmentShader();
      _syncTickerState();
      return;
    }
    try {
      final program = await _loadProgram();
      if (!mounted) return;
      setState(() {
        _shader = program.fragmentShader();
      });
      _syncTickerState();
    } catch (_) {
      // Fallback CustomPainter remains active if shaders are unavailable.
    }
  }

  bool get _hasActiveMoodScene =>
      _currMoodId > 0.5 || _transitionCtrl.isAnimating;

  void _syncTickerState() {
    if (!mounted) return;
    final tickerEnabled = TickerMode.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    // Only tick the GPU shader when a mood is active or transitioning.
    // On HomeScreen (no mood), 0 shader ticks run so scrolling is 120Hz.
    final shouldRun = _shader != null &&
        _appActive &&
        tickerEnabled &&
        !reduceMotion &&
        _hasActiveMoodScene;

    if (shouldRun && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _lastFramePaint = Duration.zero;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      _lastFramePaint = elapsed;
      return;
    }

    // During radial shockwave transition run at full display refresh rate;
    // during steady ambient animation cap to ~40 FPS (25ms) for low power draw.
    final isTransitioning = _transitionCtrl.isAnimating;
    if (!isTransitioning && (elapsed - _lastFramePaint).inMilliseconds < 25) {
      return;
    }

    final rawDt = (elapsed - _lastFramePaint).inMicroseconds / 1000000.0;
    _lastTick = elapsed;
    _lastFramePaint = elapsed;
    final clampedDt = rawDt.clamp(0.0, 0.06);

    final keyboardOpen =
        mounted && MediaQuery.viewInsetsOf(context).bottom > 80.0;
    final timeScale = (widget.isFocusMode || keyboardOpen) ? 0.25 : 1.0;

    // Advances clock & repaints CustomPainter directly without widget setState!
    _clock.advance(clampedDt * timeScale);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final currPrimary = _currMoodColor ?? p.accent;
    final prevPrimary = _prevMoodColor ?? p.accent;
    final activeShader = _shader;

    // Use the GPU mood shader whenever a mood is active or transitioning.
    if (activeShader != null && _hasActiveMoodScene) {
      return RepaintBoundary(
        child: CustomPaint(
          painter: _MoodShaderPainter(
            repaint: _painterRepaint,
            shader: activeShader,
            clock: _clock,
            transition: _transitionCtrl,
            isLight: p.isLight,
            currMoodId: _currMoodId,
            prevMoodId: _prevMoodId,
            touchOrigin: _waveOrigin,
            baseTop: p.background,
            baseBottom: p.backgroundGradientEnd,
            currPrimary: currPrimary,
            prevPrimary: prevPrimary,
            defaultSecondary: p.accentSecondary,
          ),
          child: const SizedBox.expand(),
        ),
      );
    }

    // Ultra-fast static cached backdrop for HomeScreen and untinted default state.
    final hasMood = _currMoodColor != null;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _AuroraMeshPainter(
          isLight: p.isLight,
          hasMood: hasMood,
          baseTop: p.background,
          baseBottom: p.backgroundGradientEnd,
          primary: currPrimary,
          defaultSecondary: p.accentSecondary,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _MoodShaderPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final _ShaderClock clock;
  final Animation<double> transition;
  final bool isLight;
  final double currMoodId;
  final double prevMoodId;
  final Offset touchOrigin;
  final Color baseTop;
  final Color baseBottom;
  final Color currPrimary;
  final Color prevPrimary;
  final Color defaultSecondary;

  const _MoodShaderPainter({
    required Listenable repaint,
    required this.shader,
    required this.clock,
    required this.transition,
    required this.isLight,
    required this.currMoodId,
    required this.prevMoodId,
    required this.touchOrigin,
    required this.baseTop,
    required this.baseBottom,
    required this.currPrimary,
    required this.prevPrimary,
    required this.defaultSecondary,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    shader.setFloat(0, size.width);
    shader.setFloat(1, size.height);
    shader.setFloat(2, clock.elapsedSeconds);
    shader.setFloat(3, isLight ? 1.0 : 0.0);
    shader.setFloat(4, currMoodId);
    shader.setFloat(5, prevMoodId);
    shader.setFloat(6, transition.value);
    shader.setFloat(7, touchOrigin.dx);
    shader.setFloat(8, touchOrigin.dy);
    shader.setFloat(9, baseTop.r);
    shader.setFloat(10, baseTop.g);
    shader.setFloat(11, baseTop.b);
    shader.setFloat(12, baseBottom.r);
    shader.setFloat(13, baseBottom.g);
    shader.setFloat(14, baseBottom.b);
    shader.setFloat(15, currPrimary.r);
    shader.setFloat(16, currPrimary.g);
    shader.setFloat(17, currPrimary.b);
    shader.setFloat(18, prevPrimary.r);
    shader.setFloat(19, prevPrimary.g);
    shader.setFloat(20, prevPrimary.b);
    shader.setFloat(21, defaultSecondary.r);
    shader.setFloat(22, defaultSecondary.g);
    shader.setFloat(23, defaultSecondary.b);

    final paint = Paint()..shader = shader;
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant _MoodShaderPainter old) {
    return old.currMoodId != currMoodId ||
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
