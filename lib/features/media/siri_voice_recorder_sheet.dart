import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:record/record.dart';
import '../../core/theme/diary_palette.dart';
import '../../core/widgets/liquid_glass_surface.dart';
import '../../data/services/media_vault_service.dart';
import '../../domain/models/media_attachment.dart';
import '../../l10n/l10n_extension.dart';

/// Lightweight paint-phase notifier so the voice orb repaints at 60/120Hz
/// without triggering any widget tree `setState` rebuilds.
class _VoiceOrbPaintNotifier extends ChangeNotifier {
  void markNeedsPaint() => notifyListeners();
}

class SiriVoiceRecorderSheet extends StatefulWidget {
  final String entryDateKey;
  final MediaVaultService vaultService;
  final bool insideGlassSheet;

  const SiriVoiceRecorderSheet({
    super.key,
    required this.entryDateKey,
    required this.vaultService,
    this.insideGlassSheet = false,
  });

  /// Kept as a fast no-op so startup never blocks on native audio HAL initialization.
  static Future<void> preload() async {}

  /// Presents the voice recorder bottom sheet using Flutter's direct modal route
  /// with our `LiquidGlassSurface` to avoid `GlassSheetDetent.fitted` layout stalls.
  static Future<MediaAttachment?> show(
    BuildContext context, {
    required String entryDateKey,
    required MediaVaultService vaultService,
  }) {
    return showModalBottomSheet<MediaAttachment>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SiriVoiceRecorderSheet(
        entryDateKey: entryDateKey,
        vaultService: vaultService,
        insideGlassSheet: false,
      ),
    );
  }

  @override
  State<SiriVoiceRecorderSheet> createState() => _SiriVoiceRecorderSheetState();
}

class _SiriVoiceRecorderSheetState extends State<SiriVoiceRecorderSheet>
    with SingleTickerProviderStateMixin {
  /// Lazily instantiated ONLY when the user actually taps the record button.
  /// Instantiating `AudioRecorder()` in field declaration or `initState` blocks
  /// the Android platform thread while the IME keyboard window is closing.
  AudioRecorder? _recorder;

  final _VoiceOrbPaintNotifier _paintNotifier = _VoiceOrbPaintNotifier();
  Ticker? _ticker;
  StreamSubscription<Amplitude>? _ampSub;
  Timer? _durationTimer;

  // Multi-layer liquid glass wave blobs
  late final _LiquidCubicBlob _middleBlob;
  late final _LiquidCubicBlob _outerBlob;

  bool _isRecording = false;
  bool _isStartingRecorder = false;
  bool _isPressedDown = false;

  // Raw and multi-band smoothed microphone amplitude values
  double _rawVoiceAmp = 0.0;
  double _fastAmp = 0.0;
  double _mediumAmp = 0.0;
  double _slowAmp = 0.0;

  // Spring expansion state (0.0 = idle, 1.0 = active recording)
  double _recordExpand = 0.0;
  double _recordExpandVel = 0.0;

  // 0.0 = checkmark confirmation icon, 1.0 = 3-bar voice equalizer (|||)
  double _speakMorph = 0.0;
  bool _isSpeakingActive = false;
  double _silenceHoldTimer = 0.0;

  // Dynamic height factors for each of the 3 equalizer bars
  double _barLeft = 0.0;
  double _barCenter = 0.0;
  double _barRight = 0.0;
  double _clockSeconds = 0.0;
  Duration _lastTick = Duration.zero;

  Duration _elapsed = Duration.zero;
  ({String id, String relativePath, String fullPath})? _target;

  @override
  void initState() {
    super.initState();
    _middleBlob = _LiquidCubicBlob(pointCount: 8, seed: 101);
    _outerBlob = _LiquidCubicBlob(pointCount: 9, seed: 233);
    // Notice: Ticker is NOT started in initState so the bottom sheet entrance
    // animation runs with zero CPU/GPU contention.
    _ticker = createTicker(_onTick);
  }

  void _ensureTickerRunning() {
    final t = _ticker;
    if (t != null && !t.isActive) {
      _lastTick = Duration.zero;
      t.start();
    }
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final dt =
        ((elapsed - _lastTick).inMicroseconds / 1000000.0).clamp(0.001, 0.05);
    _lastTick = elapsed;
    _clockSeconds += dt;

    // 1. Hooke's-law spring physics for orb expansion when recording starts.
    final targetExpand = _isRecording ? 1.0 : (_isPressedDown ? 0.30 : 0.0);
    const springK = 260.0;
    const damping = 22.0;
    final force =
        (targetExpand - _recordExpand) * springK - _recordExpandVel * damping;
    _recordExpandVel += force * dt;
    _recordExpand = (_recordExpand + _recordExpandVel * dt).clamp(0.0, 1.15);

    // 2. Multi-band attack/release smoothing for microphone amplitude.
    final targetAmp = _isRecording ? _rawVoiceAmp : 0.0;
    final fastRate = targetAmp > _fastAmp ? 26.0 : 12.0;
    final medRate = targetAmp > _mediumAmp ? 18.0 : 7.5;
    final slowRate = targetAmp > _slowAmp ? 12.0 : 4.8;

    _fastAmp += (targetAmp - _fastAmp) * (dt * fastRate).clamp(0.0, 1.0);
    _mediumAmp += (targetAmp - _mediumAmp) * (dt * medRate).clamp(0.0, 1.0);
    _slowAmp += (targetAmp - _slowAmp) * (dt * slowRate).clamp(0.0, 1.0);

    // 3. Voice activity detection with a short hold timer for pauses between words.
    if (_isRecording) {
      if (_rawVoiceAmp > 0.11) {
        _isSpeakingActive = true;
        _silenceHoldTimer = 0.42;
      } else {
        if (_silenceHoldTimer > 0.0) {
          _silenceHoldTimer -= dt;
          if (_silenceHoldTimer <= 0.0) {
            _isSpeakingActive = false;
          }
        } else {
          _isSpeakingActive = false;
        }
      }
    } else {
      _isSpeakingActive = false;
      _silenceHoldTimer = 0.0;
    }

    // Smooth morph factor between checkmark icon and voice equalizer bars.
    final targetMorph = _isSpeakingActive ? 1.0 : 0.0;
    const morphSpeed = 4.2;
    if (_speakMorph < targetMorph) {
      _speakMorph = (_speakMorph + dt * morphSpeed).clamp(0.0, 1.0);
    } else if (_speakMorph > targetMorph) {
      _speakMorph = (_speakMorph - dt * morphSpeed).clamp(0.0, 1.0);
    }

    // 4. Animate the 3 equalizer bars.
    final waveL = 0.72 + 0.28 * math.sin(_clockSeconds * 19.0 + 0.4);
    final waveC = 0.80 + 0.20 * math.sin(_clockSeconds * 24.0 + 1.7);
    final waveR = 0.70 + 0.30 * math.cos(_clockSeconds * 21.0 + 3.1);

    final targetBarC = (_fastAmp * 1.28 * waveC).clamp(0.0, 1.0);
    final targetBarL = (_mediumAmp * 1.05 * waveL).clamp(0.0, 1.0);
    final targetBarR = (_mediumAmp * 1.02 * waveR).clamp(0.0, 1.0);

    final barAttack = dt * 24.0;
    final barRelease = dt * 11.5;
    _barCenter += (targetBarC - _barCenter) *
        (targetBarC > _barCenter ? barAttack : barRelease).clamp(0.0, 1.0);
    _barLeft += (targetBarL - _barLeft) *
        (targetBarL > _barLeft ? barAttack : barRelease).clamp(0.0, 1.0);
    _barRight += (targetBarR - _barRight) *
        (targetBarR > _barRight ? barAttack : barRelease).clamp(0.0, 1.0);

    // 5. Advance C2-smooth cubic Bezier liquid blob geometry.
    _middleBlob.update(
      dt: dt,
      amplitude: _mediumAmp,
      minSpeed: 0.9,
      maxSpeed: 4.6,
      rotationDir: 1.0,
    );
    _outerBlob.update(
      dt: dt,
      amplitude: _slowAmp,
      minSpeed: 0.75,
      maxSpeed: 3.9,
      rotationDir: -1.0,
    );

    _paintNotifier.markNeedsPaint();

    // Stop the ticker automatically once the orb settles back into idle state.
    final settledIdle = !_isRecording &&
        !_isPressedDown &&
        _recordExpand < 0.001 &&
        _recordExpandVel.abs() < 0.001 &&
        _fastAmp < 0.001;
    if (settledIdle && (_ticker?.isActive ?? false)) {
      _ticker?.stop();
    }
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _ampSub?.cancel();
    _ticker?.dispose();
    _paintNotifier.dispose();
    _recorder?.dispose();
    super.dispose();
  }

  Future<void> _toggleRecording() async {
    if (_isStartingRecorder) return;

    if (_isRecording) {
      await _stopAndAttach();
      return;
    }

    _isStartingRecorder = true;
    try {
      // Lazily create AudioRecorder here when the user taps the mic button.
      final recorder = _recorder ??= AudioRecorder();
      if (!await recorder.hasPermission()) return;

      final target = await widget.vaultService.prepareAudioRecordingTarget();
      _target = target;

      await recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000),
        path: target.fullPath,
      );

      _ampSub = recorder
          .onAmplitudeChanged(const Duration(milliseconds: 24))
          .listen((amp) {
        final db = amp.current.clamp(-60.0, 0.0);
        final normalized = ((db + 43.0) / 38.0).clamp(0.0, 1.0);
        _rawVoiceAmp = math.pow(normalized, 1.18).toDouble();
      });

      _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _elapsed += const Duration(seconds: 1));
        }
      });

      if (mounted) {
        setState(() {
          _isRecording = true;
          _rawVoiceAmp = 0.0;
        });
        _ensureTickerRunning();
      }
    } finally {
      _isStartingRecorder = false;
    }
  }

  /// Properly manages PopScope and safe widget detachment when user manually stops/saves.
  Future<void> _stopAndAttach() async {
    _durationTimer?.cancel();
    await _ampSub?.cancel();
    await _recorder?.stop();

    final target = _target;
    if (target == null || !mounted) return;

    final attachment = await widget.vaultService.registerRecordedAudio(
      id: target.id,
      entryDateKey: widget.entryDateKey,
      relativePath: target.relativePath,
      title: MediaVaultService.formatTimestampTitle(),
      durationMs: _elapsed.inMilliseconds,
    );

    if (mounted) {
      setState(() {
        _isRecording = false;
        _isStartingRecorder = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(attachment);
      });
    }
  }

  /// Safely cleans up files and unlocks PopScope before closing the dialog.
  Future<void> _cancelRecording() async {
    _durationTimer?.cancel();
    await _ampSub?.cancel();
    if (_isRecording) {
      try {
        await _recorder?.stop();
      } catch (_) {}
      final path = _target?.fullPath;
      if (path != null) {
        try {
          final file = File(path);
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }
    }

    if (mounted) {
      setState(() {
        _isRecording = false;
        _isStartingRecorder = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  Future<void> _importExistingAudio() async {
    if (_isRecording) return;
    final attachment = await widget.vaultService.pickAudioFromDevice(
      entryDateKey: widget.entryDateKey,
    );
    if (attachment != null && mounted) {
      Navigator.of(context).pop(attachment);
    }
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;

    // Determine if the sheet is allowed to be closed normally
    final bool isLocked = _isRecording || _isStartingRecorder;

    final bodyContent = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!widget.insideGlassSheet)
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: p.inkMuted.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        // Timer pill synchronized with the active theme palette
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: _isRecording
                ? p.accent.withValues(alpha: 0.16)
                : p.inkMuted.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _isRecording
                  ? p.accent.withValues(alpha: 0.30)
                  : Colors.transparent,
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isRecording)
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsetsDirectional.only(end: 6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.accent,
                  ),
                ),
              Text(
                _formatDuration(_elapsed),
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  color: _isRecording ? p.ink : p.inkMuted,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // Main Liquid Glass Voice Orb Canvas (isolated in a RepaintBoundary)
        SizedBox(
          width: 230,
          height: 230,
          child: Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) {
                _isPressedDown = true;
                _ensureTickerRunning();
              },
              onTapCancel: () {
                _isPressedDown = false;
                _ensureTickerRunning();
              },
              onTapUp: (_) {
                _isPressedDown = false;
                _ensureTickerRunning();
                _toggleRecording();
              },
              child: RepaintBoundary(
                child: CustomPaint(
                  size: const Size.square(230),
                  painter: _ThemeLiquidVoiceCirclePainter(
                    repaint: _paintNotifier,
                    middleBlob: _middleBlob,
                    outerBlob: _outerBlob,
                    getRecordExpand: () => _recordExpand,
                    getFastAmp: () => _fastAmp,
                    getMediumAmp: () => _mediumAmp,
                    getSlowAmp: () => _slowAmp,
                    getSpeakMorph: () => _speakMorph,
                    getBarLeft: () => _barLeft,
                    getBarCenter: () => _barCenter,
                    getBarRight: () => _barRight,
                    palette: p,
                  ),
                ),
              ),
            ),
          ),
        ),

        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            LiquidGlassSurface.grouped(
              borderRadius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              onTap: _isRecording ? null : _importExistingAudio,
              child: Opacity(
                opacity: _isRecording ? 0.4 : 1.0,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.audio_file_rounded, size: 17, color: p.accent),
                    const SizedBox(width: 6),
                    Text(
                      l.mediaImportAudio,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            LiquidGlassSurface.grouped(
              borderRadius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              onTap: _cancelRecording,
              child: Text(
                l.cancel,
                style: TextStyle(
                  color: p.inkMuted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );

    Widget safeContainer;
    if (widget.insideGlassSheet) {
      safeContainer = Material(
        type: MaterialType.transparency,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: bodyContent,
          ),
        ),
      );
    } else {
      safeContainer = Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: LiquidGlassSurface(
          borderRadius: 30,
          useBackdropGroup: false,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: bodyContent,
        ),
      );
    }

    // Wrap the entire visual tree in PopScope to intercept swipe-down/back-button
    // attempts while the recording is actively running.
    return PopScope(
      canPop: !isLocked,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && isLocked) {
          // Trigger a strong vibration if the user tries to dismiss while recording
          HapticFeedback.heavyImpact();
        }
      },
      child: safeContainer,
    );
  }
}

/// C2-Smooth closed cubic Bezier wave generator for 120Hz liquid blob motion.
class _LiquidCubicBlob {
  final int pointCount;
  final math.Random _rng;
  late final List<double> _radius;
  late final List<double> _radiusNext;
  late final List<double> _progress;
  late final List<double> _speed;
  double rotationAngle = 0.0;

  _LiquidCubicBlob({
    required this.pointCount,
    required int seed,
  }) : _rng = math.Random(seed) {
    _radius = List<double>.filled(pointCount, 0.0);
    _radiusNext = List<double>.filled(pointCount, 0.0);
    _progress = List<double>.filled(pointCount, 0.0);
    _speed = List<double>.filled(pointCount, 1.0);

    for (int i = 0; i < pointCount; i++) {
      _generateNextTarget(i);
      _radius[i] = _radiusNext[i];
      _generateNextTarget(i);
      _progress[i] = _rng.nextDouble();
    }
  }

  void _generateNextTarget(int i) {
    _radiusNext[i] = _rng.nextDouble();
    _speed[i] = 0.72 + _rng.nextDouble() * 0.56;
  }

  void update({
    required double dt,
    required double amplitude,
    required double minSpeed,
    required double maxSpeed,
    required double rotationDir,
  }) {
    final speedMultiplier = minSpeed + (maxSpeed - minSpeed) * amplitude;
    rotationAngle =
        (rotationAngle + dt * rotationDir * (0.22 + amplitude * 0.85)) %
            (math.pi * 2);

    for (int i = 0; i < pointCount; i++) {
      _progress[i] += dt * speedMultiplier * _speed[i];
      if (_progress[i] >= 1.0) {
        _progress[i] = 0.0;
        _radius[i] = _radiusNext[i];
        _generateNextTarget(i);
      }
    }
  }

  Path buildPath({
    required Offset center,
    required double minRadius,
    required double maxDeformation,
  }) {
    final n = pointCount;
    final handleFactor = (4.0 / 3.0) * math.tan(math.pi / (2.0 * n));

    final points = List<Offset>.filled(n, Offset.zero);
    final tangents = List<Offset>.filled(n, Offset.zero);
    final handleLengths = List<double>.filled(n, 0.0);

    for (int i = 0; i < n; i++) {
      final t = _progress[i].clamp(0.0, 1.0);
      final eased = 0.5 - 0.5 * math.cos(t * math.pi);
      final normR = _radius[i] * (1.0 - eased) + _radiusNext[i] * eased;
      final r = minRadius + maxDeformation * normR;

      final theta = rotationAngle + (i * 2.0 * math.pi / n);
      final cosT = math.cos(theta);
      final sinT = math.sin(theta);

      points[i] = Offset(center.dx + cosT * r, center.dy + sinT * r);
      tangents[i] = Offset(-sinT, cosT);
      handleLengths[i] = r * handleFactor;
    }

    final path = Path()..moveTo(points[0].dx, points[0].dy);
    for (int i = 0; i < n; i++) {
      final next = (i + 1) % n;
      final p0 = points[i];
      final p1 = points[next];
      final t0 = tangents[i];
      final t1 = tangents[next];
      final l0 = handleLengths[i];
      final l1 = handleLengths[next];

      final cp1 = Offset(p0.dx + t0.dx * l0, p0.dy + t0.dy * l0);
      final cp2 = Offset(p1.dx - t1.dx * l1, p1.dy - t1.dy * l1);

      path.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p1.dx, p1.dy);
    }
    path.close();
    return path;
  }
}

/// Crisp, zero-blur crystal glass voice orb painter synchronized with [DiaryPalette].
class _ThemeLiquidVoiceCirclePainter extends CustomPainter {
  final _LiquidCubicBlob middleBlob;
  final _LiquidCubicBlob outerBlob;
  final double Function() getRecordExpand;
  final double Function() getFastAmp;
  final double Function() getMediumAmp;
  final double Function() getSlowAmp;
  final double Function() getSpeakMorph;
  final double Function() getBarLeft;
  final double Function() getBarCenter;
  final double Function() getBarRight;
  final DiaryPalette palette;

  const _ThemeLiquidVoiceCirclePainter({
    super.repaint,
    required this.middleBlob,
    required this.outerBlob,
    required this.getRecordExpand,
    required this.getFastAmp,
    required this.getMediumAmp,
    required this.getSlowAmp,
    required this.getSpeakMorph,
    required this.getBarLeft,
    required this.getBarCenter,
    required this.getBarRight,
    required this.palette,
  });

  double get recordExpand => getRecordExpand();
  double get fastAmp => getFastAmp();
  double get mediumAmp => getMediumAmp();
  double get slowAmp => getSlowAmp();
  double get speakMorph => getSpeakMorph();
  double get barLeft => getBarLeft();
  double get barCenter => getBarCenter();
  double get barRight => getBarRight();

  // HSL-derived theme tones matching DiaryPalette
  Color get _coreTop {
    final hsl = HSLColor.fromColor(palette.accent);
    return hsl
        .withLightness((hsl.lightness + 0.06).clamp(0.15, 0.85))
        .toColor();
  }

  Color get _coreBottom {
    final hsl = HSLColor.fromColor(palette.accent);
    return hsl
        .withLightness((hsl.lightness - 0.10).clamp(0.10, 0.80))
        .toColor();
  }

  Color get _glassDeep {
    final hsl = HSLColor.fromColor(palette.accent);
    return hsl
        .withLightness(palette.isLight ? 0.28 : 0.14)
        .withSaturation((hsl.saturation * 0.85).clamp(0.0, 1.0))
        .toColor();
  }

  Color get _glassEdge {
    final hsl = HSLColor.fromColor(palette.accent);
    return hsl
        .withLightness(
            (hsl.lightness + (palette.isLight ? 0.10 : 0.16)).clamp(0.20, 0.92))
        .toColor();
  }

  Color get _rimBright =>
      Color.lerp(Colors.white, _glassEdge, palette.isLight ? 0.15 : 0.25)!;

  Color get _rimDark => _glassDeep;

  // Automatic contrast icon color over the primary theme accent
  Color get _onAccentIcon =>
      palette.accent.computeLuminance() > 0.52 ? palette.ink : Colors.white;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final expand = recordExpand.clamp(0.0, 1.0);

    // Core circle radius: 30px idle -> 48px active recording
    final coreRadius = 30.0 + 18.0 * recordExpand + (fastAmp * 2.2 * expand);

    // -------------------------------------------------------------------------
    // 1. Liquid Glass Wave Layers (Crystal sharp without heavy GPU MaskFilter)
    // -------------------------------------------------------------------------
    if (expand > 0.02) {
      final outerBaseR = coreRadius + (15.0 + slowAmp * 15.5) * expand;
      final outerDeform = (1.1 + slowAmp * 28.0) * expand;
      final outerMaxR = outerBaseR + outerDeform;

      final outerPath = outerBlob.buildPath(
        center: center,
        minRadius: outerBaseR,
        maxDeformation: outerDeform,
      );

      _paintSharpCrystalBlob(
        canvas: canvas,
        center: center,
        path: outerPath,
        coreRadius: coreRadius,
        maxRadius: outerMaxR,
        opacity: (0.85 * expand).clamp(0.0, 1.0),
        isOuter: true,
      );

      final midBaseR = coreRadius + (7.5 + mediumAmp * 9.0) * expand;
      final midDeform = (0.8 + mediumAmp * 18.0) * expand;
      final midMaxR = midBaseR + midDeform;

      final midPath = middleBlob.buildPath(
        center: center,
        minRadius: midBaseR,
        maxDeformation: midDeform,
      );

      _paintSharpCrystalBlob(
        canvas: canvas,
        center: center,
        path: midPath,
        coreRadius: coreRadius,
        maxRadius: midMaxR,
        opacity: (0.95 * expand).clamp(0.0, 1.0),
        isOuter: false,
      );
    }

    // -------------------------------------------------------------------------
    // 2. Central Core Lens
    // -------------------------------------------------------------------------
    final coreRect = Rect.fromCircle(center: center, radius: coreRadius);

    // Soft ambient radial gradient shadow (replaces expensive MaskFilter.blur)
    final shadowRadius = coreRadius + 10.0;
    final shadowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.black.withValues(alpha: 0.24 * expand + 0.12),
          Colors.black.withValues(alpha: 0.0),
        ],
        stops: const [0.65, 1.0],
      ).createShader(Rect.fromCircle(
          center: center + const Offset(0, 2.5), radius: shadowRadius));
    canvas.drawCircle(center + const Offset(0, 2.5), shadowRadius, shadowPaint);

    // Idle background tones blended with theme surface & ink
    final idleBgTop = palette.isLight
        ? Color.lerp(palette.ink, palette.accent, 0.12)!
        : Color.lerp(const Color(0xFF1E222B), palette.accent, 0.14)!;
    final idleBgBot = palette.isLight
        ? Color.lerp(palette.ink, Colors.black, 0.18)!
        : Color.lerp(const Color(0xFF14171E), palette.accent, 0.08)!;

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(idleBgTop, _coreTop, expand)!,
          Color.lerp(idleBgBot, _coreBottom, expand)!,
        ],
      ).createShader(coreRect);
    canvas.drawCircle(center, coreRadius, fillPaint);

    // Spherical specular lens sheen on the central glass core
    final innerSheenPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.42, -0.45),
        radius: 0.95,
        colors: [
          Colors.white.withValues(alpha: 0.24 * expand + 0.10),
          Colors.white.withValues(alpha: 0.04 * expand),
          Colors.white.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(coreRect);
    canvas.drawCircle(center, coreRadius, innerSheenPaint);

    // Crisp refractive outer rim (Anisotropic Glass Rim)
    final coreRimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..shader = SweepGradient(
        center: Alignment.center,
        colors: [
          Color.lerp(Colors.white.withValues(alpha: 0.35), _rimBright, expand)!,
          Color.lerp(Colors.white.withValues(alpha: 0.08), _rimDark, expand)!,
          Color.lerp(Colors.white.withValues(alpha: 0.42), _rimBright, expand)!,
          Color.lerp(Colors.white.withValues(alpha: 0.08), _rimDark, expand)!,
          Color.lerp(Colors.white.withValues(alpha: 0.35), _rimBright, expand)!,
        ],
        stops: const [0.0, 0.25, 0.52, 0.78, 1.0],
        transform: const GradientRotation(math.pi * 0.20),
      ).createShader(coreRect);
    canvas.drawCircle(center, coreRadius - 0.8, coreRimPaint);

    // Subtle inner etched ring for edge sharpness
    final innerEtchPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75
      ..color = Colors.white.withValues(alpha: 0.18 * expand + 0.06);
    canvas.drawCircle(center, coreRadius - 2.2, innerEtchPaint);

    // -------------------------------------------------------------------------
    // 3. Center Icon: Microphone -> Checkmark <-> 3 Voice Equalizer Bars
    // -------------------------------------------------------------------------
    _paintCenterIcon(
      canvas: canvas,
      center: center,
      expand: expand,
      speakMorph: speakMorph,
    );
  }

  /// Renders a liquid glass wave layer with Fresnel edge illumination and
  /// sharp anisotropic rims without any GPU-heavy `MaskFilter.blur`.
  void _paintSharpCrystalBlob({
    required Canvas canvas,
    required Offset center,
    required Path path,
    required double coreRadius,
    required double maxRadius,
    required double opacity,
    required bool isOuter,
  }) {
    final bounds = Rect.fromCircle(center: center, radius: maxRadius + 2);
    final innerStop = (coreRadius / maxRadius).clamp(0.25, 0.85);
    final alphaFactor = palette.isLight ? 0.78 : 1.0;

    // 1. Glass body with optical depth (deep in center, bright Fresnel edge)
    final bodyPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = RadialGradient(
        colors: [
          _glassDeep.withValues(
              alpha: (isOuter ? 0.14 : 0.24) * opacity * alphaFactor),
          _glassDeep.withValues(
              alpha: (isOuter ? 0.18 : 0.30) * opacity * alphaFactor),
          palette.accent.withValues(
              alpha: (isOuter ? 0.24 : 0.36) * opacity * alphaFactor),
          _glassEdge.withValues(
              alpha: (isOuter ? 0.42 : 0.56) * opacity * alphaFactor),
        ],
        stops: [
          0.0,
          innerStop,
          (innerStop + (1.0 - innerStop) * 0.70).clamp(0.0, 0.96),
          1.0,
        ],
      ).createShader(bounds);
    canvas.drawPath(path, bodyPaint);

    // 2. Sharp sub-rim refraction
    final subRimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = isOuter ? 2.2 : 2.8
      ..color = _glassEdge.withValues(
          alpha: (isOuter ? 0.22 : 0.30) * opacity * alphaFactor);
    canvas.drawPath(path, subRimPaint);

    // 3. Crisp anisotropic specular outer rim
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = isOuter ? 1.35 : 1.65
      ..shader = SweepGradient(
        center: Alignment.center,
        colors: [
          _rimBright.withValues(alpha: (isOuter ? 0.82 : 0.94) * opacity),
          _glassEdge.withValues(alpha: (isOuter ? 0.35 : 0.48) * opacity),
          _rimDark.withValues(alpha: (isOuter ? 0.18 : 0.26) * opacity),
          _rimBright.withValues(alpha: (isOuter ? 0.88 : 0.96) * opacity),
          _glassEdge.withValues(alpha: (isOuter ? 0.32 : 0.45) * opacity),
          _rimDark.withValues(alpha: (isOuter ? 0.18 : 0.26) * opacity),
          _rimBright.withValues(alpha: (isOuter ? 0.82 : 0.94) * opacity),
        ],
        stops: const [0.0, 0.16, 0.32, 0.50, 0.68, 0.84, 1.0],
        transform: GradientRotation(isOuter ? math.pi * 0.20 : math.pi * 0.24),
      ).createShader(bounds);
    canvas.drawPath(path, rimPaint);
  }

  /// Morphs the center icon without any offscreen `saveLayer` allocation.
  void _paintCenterIcon({
    required Canvas canvas,
    required Offset center,
    required double expand,
    required double speakMorph,
  }) {
    const idleIconColor = Colors.white;
    final activeIconColor = Color.lerp(idleIconColor, _onAccentIcon, expand)!;

    // A) Before full expansion: morph Microphone -> Checkmark
    if (expand < 0.98) {
      if (expand < 0.60) {
        final micT = (expand / 0.60).clamp(0.0, 1.0);
        final micScale = 1.0 - 0.38 * micT;
        final micAlpha = (1.0 - micT).clamp(0.0, 1.0);

        _drawScaled(
          canvas: canvas,
          center: center,
          scale: micScale,
          draw: () =>
              _drawMicrophoneIcon(canvas, center, activeIconColor, micAlpha),
        );
      }

      if (expand > 0.35) {
        final checkT = ((expand - 0.35) / 0.65).clamp(0.0, 1.0);
        final checkScale = 0.55 + 0.45 * Curves.easeOutBack.transform(checkT);
        final checkAlpha = checkT;

        _drawScaled(
          canvas: canvas,
          center: center,
          scale: checkScale,
          draw: () =>
              _drawCheckmarkIcon(canvas, center, activeIconColor, checkAlpha),
        );
      }
      return;
    }

    // B) During recording: morph smoothly between Checkmark (silence) and 3 Voice Bars (speaking)
    final pulseGlow = math.sin(speakMorph * math.pi).clamp(0.0, 1.0);
    if (pulseGlow > 0.01) {
      final glowRadius = 17.0 + 4.0 * pulseGlow;
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            activeIconColor.withValues(alpha: 0.45 * pulseGlow),
            activeIconColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: glowRadius));
      canvas.drawCircle(center, glowRadius, glowPaint);
    }

    // 1. Checkmark icon (shown during silence to finish & save recording)
    if (speakMorph < 0.65) {
      final checkT = (speakMorph / 0.65).clamp(0.0, 1.0);
      final checkAlpha = (1.0 - checkT).clamp(0.0, 1.0);
      final checkScale = 1.0 - 0.35 * checkT;

      _drawScaled(
        canvas: canvas,
        center: center,
        scale: checkScale,
        draw: () =>
            _drawCheckmarkIcon(canvas, center, activeIconColor, checkAlpha),
      );
    }

    // 2. Three animated voice bars (shown when the user is speaking)
    if (speakMorph > 0.35) {
      final barsT = ((speakMorph - 0.35) / 0.65).clamp(0.0, 1.0);
      final barsAlpha = barsT;
      final barsScale = 0.60 + 0.40 * barsT;

      _drawScaled(
        canvas: canvas,
        center: center,
        scale: barsScale,
        draw: () =>
            _drawThreeVoiceBars(canvas, center, activeIconColor, barsAlpha),
      );
    }
  }

  void _drawScaled({
    required Canvas canvas,
    required Offset center,
    required double scale,
    required VoidCallback draw,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale, scale);
    canvas.translate(-center.dx, -center.dy);
    draw();
    canvas.restore();
  }

  /// Draws the 3 vertical voice equalizer bars (|||).
  void _drawThreeVoiceBars(
      Canvas canvas, Offset center, Color color, double alpha) {
    const barWidth = 5.2;
    const minDotHeight = 5.2;
    const maxSideExtra = 11.5;
    const maxCenterExtra = 18.5;
    const spacing = 10.4;

    final hLeft = minDotHeight + maxSideExtra * barLeft.clamp(0.0, 1.0);
    final hCenter = minDotHeight + maxCenterExtra * barCenter.clamp(0.0, 1.0);
    final hRight = minDotHeight + maxSideExtra * barRight.clamp(0.0, 1.0);

    final paint = Paint()
      ..color = color.withValues(alpha: alpha.clamp(0.0, 1.0))
      ..style = PaintingStyle.fill;

    const radius = Radius.circular(barWidth / 2);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx - spacing, center.dy),
          width: barWidth,
          height: hLeft,
        ),
        radius,
      ),
      paint,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center,
          width: barWidth,
          height: hCenter,
        ),
        radius,
      ),
      paint,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx + spacing, center.dy),
          width: barWidth,
          height: hRight,
        ),
        radius,
      ),
      paint,
    );
  }

  /// Draws the clean confirmation checkmark icon for saving the voice note.
  void _drawCheckmarkIcon(
      Canvas canvas, Offset center, Color color, double alpha) {
    final paint = Paint()
      ..color = color.withValues(alpha: alpha.clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(center.dx - 8.5, center.dy + 0.5)
      ..lineTo(center.dx - 2.2, center.dy + 6.8)
      ..lineTo(center.dx + 9.5, center.dy - 5.8);

    canvas.drawPath(path, paint);
  }

  /// Draws the microphone icon before recording starts.
  void _drawMicrophoneIcon(
      Canvas canvas, Offset center, Color color, double alpha) {
    final strokePaint = Paint()
      ..color = color.withValues(alpha: alpha.clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final capsuleRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy - 2.5),
        width: 8.4,
        height: 13.5,
      ),
      const Radius.circular(4.2),
    );
    canvas.drawRRect(capsuleRect, strokePaint);

    final cradleRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy - 1.0),
      width: 15.2,
      height: 15.2,
    );
    canvas.drawArc(cradleRect, 0, math.pi, false, strokePaint);

    canvas.drawLine(
      Offset(center.dx, center.dy + 6.8),
      Offset(center.dx, center.dy + 10.5),
      strokePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ThemeLiquidVoiceCirclePainter old) =>
      old.palette != palette;
}
