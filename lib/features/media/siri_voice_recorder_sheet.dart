import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:record/record.dart';
import '../../core/theme/diary_palette.dart';
import '../../core/widgets/liquid_glass_surface.dart';
import '../../core/widgets/liquid_spring_interaction.dart';
import '../../data/services/media_vault_service.dart';
import '../../domain/models/media_attachment.dart';
import '../../l10n/l10n_extension.dart';

/// Siri-inspired reactive voice recorder bottom sheet where the luminous
/// fluid aurora orb animates directly on and around the record button itself
/// with 120Hz frame-interpolated amplitude smoothing and bezier petals.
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

  /// Kept for boot preloader compatibility in `main.dart`.
  static Future<void> preload() async {}

  static Future<MediaAttachment?> show(
    BuildContext context, {
    required String entryDateKey,
    required MediaVaultService vaultService,
  }) {
    return showLiquidGlassModalSheet<MediaAttachment>(
      context: context,
      detents: const {GlassSheetDetent.fitted},
      builder: (_) => SiriVoiceRecorderSheet(
        entryDateKey: entryDateKey,
        vaultService: vaultService,
        insideGlassSheet: true,
      ),
    );
  }

  @override
  State<SiriVoiceRecorderSheet> createState() => _SiriVoiceRecorderSheetState();
}

class _SiriVoiceRecorderSheetState extends State<SiriVoiceRecorderSheet>
    with SingleTickerProviderStateMixin {
  final AudioRecorder _recorder = AudioRecorder();
  late final AnimationController _orbController;
  StreamSubscription<Amplitude>? _ampSub;
  Timer? _durationTimer;

  bool _isRecording = false;
  double _targetAmplitude = 0.0;
  double _smoothAmplitude = 0.0;
  double _smoothRecordBlend = 0.0;
  double _lastAnimValue = 0.0;
  double _continuousPhase = 0.0;
  Duration _elapsed = Duration.zero;
  ({String id, String relativePath, String fullPath})? _target;

  @override
  void initState() {
    super.initState();
    _orbController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )
      ..addListener(_onFrameTick)
      ..repeat();
  }

  /// Interpolates amplitude and phase on every 60/120Hz display frame
  /// so the orb never jumps or stutters between microphone samples.
  void _onFrameTick() {
    final curr = _orbController.value;
    double delta = curr - _lastAnimValue;
    if (delta < 0) delta += 1.0;
    _lastAnimValue = curr;

    final dt = (delta * 3.6).clamp(0.0, 0.05);

    // Smoothly transition between idle (0.0) and recording (1.0).
    final targetBlend = _isRecording ? 1.0 : 0.0;
    _smoothRecordBlend +=
        (targetBlend - _smoothRecordBlend) * (dt * 7.5).clamp(0.0, 1.0);

    // Fast attack on voice peaks, silky liquid decay during silence.
    final breathingFloor =
        _isRecording ? 0.12 + 0.04 * math.sin(_continuousPhase * 2.0) : 0.0;
    final effectiveTarget = math.max(_targetAmplitude, breathingFloor);
    final speed = effectiveTarget > _smoothAmplitude ? 14.0 : 5.0;
    _smoothAmplitude +=
        (effectiveTarget - _smoothAmplitude) * (dt * speed).clamp(0.0, 1.0);

    // Advance phase smoothly with voice energy so rotation never snaps.
    final phaseRate =
        1.0 + _smoothRecordBlend * (0.35 + _smoothAmplitude * 1.15);
    _continuousPhase =
        (_continuousPhase + delta * 2 * math.pi * phaseRate) % (math.pi * 2000);
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _ampSub?.cancel();
    _orbController.removeListener(_onFrameTick);
    _orbController.dispose();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await _stopAndAttach();
      return;
    }

    if (!await _recorder.hasPermission()) return;

    final target = await widget.vaultService.prepareAudioRecordingTarget();
    _target = target;

    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000),
      path: target.fullPath,
    );

    _ampSub = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 35))
        .listen((amp) {
      // Map dBFS (-55..0) into a smooth 0.08..1.0 target curve.
      _targetAmplitude = ((amp.current + 55.0) / 55.0).clamp(0.08, 1.0);
    });

    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _elapsed += const Duration(seconds: 1));
      }
    });

    setState(() {
      _isRecording = true;
      _targetAmplitude = 0.16;
    });
  }

  Future<void> _stopAndAttach() async {
    _durationTimer?.cancel();
    await _ampSub?.cancel();
    await _recorder.stop();

    final target = _target;
    if (target == null || !mounted) return;

    final attachment = await widget.vaultService.registerRecordedAudio(
      id: target.id,
      entryDateKey: widget.entryDateKey,
      relativePath: target.relativePath,
      title: MediaVaultService.formatTimestampTitle(),
      durationMs: _elapsed.inMilliseconds,
    );

    if (mounted) Navigator.of(context).pop(attachment);
  }

  Future<void> _cancelRecording() async {
    _durationTimer?.cancel();
    await _ampSub?.cancel();
    if (_isRecording) {
      try {
        await _recorder.stop();
      } catch (_) {}
      final path = _target?.fullPath;
      if (path != null) {
        try {
          final file = File(path);
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }
    }
    if (mounted) Navigator.of(context).pop();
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

    final body = Column(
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
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: _isRecording
                ? p.danger.withValues(alpha: 0.14)
                : p.inkMuted.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isRecording) ...[
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsetsDirectional.only(end: 6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.danger,
                  ),
                ),
              ],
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
        const SizedBox(height: 10),
        // Original Siri Luminous Orb centered directly on the glossy record button,
        // now driven by 120Hz frame-interpolated amplitude & smooth bezier curves.
        SizedBox(
          width: 196,
          height: 196,
          child: AnimatedBuilder(
            animation: _orbController,
            builder: (_, __) {
              final phase = _continuousPhase;
              final energy = _smoothAmplitude;
              final recBlend = _smoothRecordBlend;
              final buttonScale = 1.0 +
                  recBlend * (energy * 0.10) +
                  (1.0 - recBlend) * (math.sin(phase) * 0.025);

              return Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size.square(196),
                    painter: _SiriOrbPainter(
                      phase: phase,
                      energy: energy,
                      recordBlend: recBlend,
                      isLight: p.isLight,
                    ),
                  ),
                  LiquidSpringInteraction(
                    onTap: _toggleRecording,
                    borderRadius: BorderRadius.circular(999),
                    inflateOnPress: true,
                    scaleDelta: 0.08,
                    maxDragOffset: 5.5,
                    child: Transform.scale(
                      scale: buttonScale,
                      child: Container(
                        width: 78,
                        height: 78,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            center: const Alignment(-0.32, -0.35),
                            radius: 0.95,
                            colors: [
                              Color.lerp(
                                const Color(0xFF38BDF8),
                                const Color(0xFFFF6B8B),
                                recBlend,
                              )!,
                              Color.lerp(
                                const Color(0xFF6366F1),
                                const Color(0xFFEC4899),
                                recBlend,
                              )!,
                              Color.lerp(
                                const Color(0xFF9333EA),
                                const Color(0xFF7C3AED),
                                recBlend,
                              )!,
                            ],
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.55),
                            width: 1.6,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Color.lerp(
                                const Color(0xFF6366F1),
                                const Color(0xFFEC4899),
                                recBlend,
                              )!
                                  .withValues(
                                alpha: 0.32 + recBlend * 0.20,
                              ),
                              blurRadius: 14 + recBlend * 12,
                              spreadRadius: recBlend * 2,
                            ),
                          ],
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Subtle glass top highlight inside the orb core.
                            Positioned(
                              top: 7,
                              child: Container(
                                width: 42,
                                height: 18,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.white.withValues(alpha: 0.42),
                                      Colors.white.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              transitionBuilder: (child, anim) =>
                                  ScaleTransition(
                                scale: anim,
                                child: FadeTransition(
                                  opacity: anim,
                                  child: child,
                                ),
                              ),
                              child: _isRecording
                                  ? Container(
                                      key: const ValueKey('stop'),
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.mic_rounded,
                                      key: ValueKey('mic'),
                                      color: Colors.white,
                                      size: 34,
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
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

    if (widget.insideGlassSheet) {
      return Material(
        type: MaterialType.transparency,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: body,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: LiquidGlassSurface(
        borderRadius: 30,
        useBackdropGroup: false,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: body,
      ),
    );
  }
}

/// Renders Siri / Apple Intelligence inspired fluid aurora petals with smooth
/// quadratic bezier curves, reactive sonar rings, and a rotating iridescent halo.
class _SiriOrbPainter extends CustomPainter {
  final double phase;
  final double energy;
  final double recordBlend;
  final bool isLight;

  const _SiriOrbPainter({
    required this.phase,
    required this.energy,
    required this.recordBlend,
    required this.isLight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const baseRadius = 42.0;

    final palette = [
      const Color(0xFF38BDF8),
      Color.lerp(
          const Color(0xFF6366F1), const Color(0xFF818CF8), recordBlend)!,
      Color.lerp(
          const Color(0xFFA855F7), const Color(0xFFE879F9), recordBlend)!,
      Color.lerp(
          const Color(0xFFEC4899), const Color(0xFFFB7185), recordBlend)!,
    ];

    // 1. Expanding voice-reactive pulse ripples when recording.
    if (recordBlend > 0.01) {
      for (int r = 0; r < 2; r++) {
        final t = ((phase / (2 * math.pi)) + r * 0.5) % 1.0;
        final rippleRadius = baseRadius + 4 + t * (42 + energy * 18);
        final rippleAlpha = (1.0 - t) * (0.28 + energy * 0.25) * recordBlend;
        final rippleColor = Color.lerp(palette[0], palette[2], t)!;

        final ripplePaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * (1.0 - t) + 0.6
          ..color = rippleColor.withValues(alpha: rippleAlpha.clamp(0.0, 0.55));
        canvas.drawCircle(center, rippleRadius, ripplePaint);
      }
    }

    // 2. Smooth bezier-curved fluid aurora blobs orbiting around the button.
    final activeAmp = 0.14 + recordBlend * (0.12 + energy * 0.74);
    for (int i = 0; i < palette.length; i++) {
      final dir = i.isEven ? 1.0 : -1.0;
      final angle = phase * dir * (0.85 + i * 0.18) + i * (math.pi / 2);
      final idleOrbit = 4.0 + 2.0 * math.sin(phase + i);
      final recOrbit =
          (6.0 + energy * 15.0) * (0.75 + 0.25 * math.sin(phase * 1.5 + i));
      final orbitDist = idleOrbit + (recOrbit - idleOrbit) * recordBlend;

      final blobCenter = Offset(
        center.dx + math.cos(angle) * orbitDist,
        center.dy + math.sin(angle) * orbitDist,
      );

      final blobRadius =
          baseRadius + 14.0 + recordBlend * (2.0 + energy * 28.0) - i * 2.2;

      final wobble = 3.0 + recordBlend * (1.5 + energy * 10.5);
      final blobPath = _buildSmoothOrganicBlobPath(
        center: blobCenter,
        radius: blobRadius,
        wobble: wobble,
        phase: phase * (dir * 1.2) + i * 1.5,
        lobes: 3 + (i % 2),
      );

      final alpha =
          (isLight ? 0.34 : 0.44) * activeAmp + 0.12 + recordBlend * 0.06;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            palette[i].withValues(alpha: alpha.clamp(0.0, 0.72)),
            palette[i].withValues(alpha: (alpha * 0.42).clamp(0.0, 0.40)),
            palette[i].withValues(alpha: 0.0),
          ],
          stops: const [0.15, 0.62, 1.0],
        ).createShader(
          Rect.fromCircle(center: blobCenter, radius: blobRadius * 1.15),
        );

      canvas.drawPath(blobPath, paint);
    }

    // 3. Rotating iridescent Siri ring tightly framing the circular button.
    final ringRadius = baseRadius + 3.5 + recordBlend * (1.0 + energy * 4.5);
    final ringRect = Rect.fromCircle(center: center, radius: ringRadius);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 + recordBlend * (0.6 + energy * 1.4)
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        transform: GradientRotation(phase * 1.15),
        colors: [
          palette[0].withValues(alpha: 0.90),
          palette[1].withValues(alpha: 0.85),
          palette[2].withValues(alpha: 0.95),
          palette[3].withValues(alpha: 0.85),
          palette[0].withValues(alpha: 0.90),
        ],
      ).createShader(ringRect);

    canvas.drawCircle(center, ringRadius, ringPaint);
  }

  /// Builds a C1-continuous closed curve using midpoint quadratic bezier
  /// segments so the organic lobes never show polygonal corners.
  Path _buildSmoothOrganicBlobPath({
    required Offset center,
    required double radius,
    required double wobble,
    required double phase,
    required int lobes,
  }) {
    const int count = 36;
    final pts = List<Offset>.generate(count, (i) {
      final theta = (i / count) * math.pi * 2;
      final harmonic = math.sin(lobes * theta + phase) * 0.65 +
          math.cos((lobes + 2) * theta - phase * 1.25) * 0.35;
      final r = radius + wobble * harmonic;
      return Offset(
        center.dx + math.cos(theta) * r,
        center.dy + math.sin(theta) * r,
      );
    });

    final path = Path();
    final firstMid = Offset(
      (pts[count - 1].dx + pts[0].dx) * 0.5,
      (pts[count - 1].dy + pts[0].dy) * 0.5,
    );
    path.moveTo(firstMid.dx, firstMid.dy);

    for (int i = 0; i < count; i++) {
      final curr = pts[i];
      final next = pts[(i + 1) % count];
      final mid = Offset(
        (curr.dx + next.dx) * 0.5,
        (curr.dy + next.dy) * 0.5,
      );
      path.quadraticBezierTo(curr.dx, curr.dy, mid.dx, mid.dy);
    }

    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant _SiriOrbPainter old) =>
      old.phase != phase ||
      old.energy != energy ||
      old.recordBlend != recordBlend ||
      old.isLight != isLight;
}
