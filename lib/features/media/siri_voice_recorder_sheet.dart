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
/// fluid aurora orb animates directly on and around the record button itself.
class SiriVoiceRecorderSheet extends StatefulWidget {
  final String entryDateKey;
  final MediaVaultService vaultService;

  /// When presented via `showLiquidGlassModalSheet`, skips wrapping an extra
  /// nested glass box so the native liquid morphing sheet surface shines directly.
  final bool insideGlassSheet;

  const SiriVoiceRecorderSheet({
    super.key,
    required this.entryDateKey,
    required this.vaultService,
    this.insideGlassSheet = false,
  });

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
  double _normalizedAmplitude = 0.0;
  Duration _elapsed = Duration.zero;
  ({String id, String relativePath, String fullPath})? _target;

  @override
  void initState() {
    super.initState();
    _orbController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _ampSub?.cancel();
    _recorder.dispose();
    _orbController.dispose();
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
        .onAmplitudeChanged(const Duration(milliseconds: 55))
        .listen((amp) {
      // Map dBFS (-55..0) into a lively, smooth 0.08..1.0 curve.
      final norm = ((amp.current + 55) / 55).clamp(0.08, 1.0);
      if (mounted) {
        setState(() {
          _normalizedAmplitude = _normalizedAmplitude * 0.42 + norm * 0.58;
        });
      }
    });

    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _elapsed += const Duration(seconds: 1));
      }
    });

    setState(() {
      _isRecording = true;
      _normalizedAmplitude = 0.16;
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
      title: 'Voice Note ${_formatDuration(_elapsed)}',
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
        // Siri luminous orb centered directly on the elastic record button.
        SizedBox(
          width: 196,
          height: 196,
          child: AnimatedBuilder(
            animation: _orbController,
            builder: (_, __) {
              final phase = _orbController.value * 2 * math.pi;
              final energy = _isRecording ? _normalizedAmplitude : 0.0;
              final buttonScale = _isRecording
                  ? 1.0 + energy * 0.10
                  : 1.0 + math.sin(phase) * 0.025;

              return Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size.square(196),
                    painter: _SiriOrbPainter(
                      phase: phase,
                      energy: energy,
                      isRecording: _isRecording,
                      isLight: p.isLight,
                    ),
                  ),
                  LiquidSpringInteraction(
                    onTap: _toggleRecording,
                    borderRadius: BorderRadius.circular(999),
                    inflateOnPress: true,
                    scaleDelta: 0.09,
                    maxDragOffset: 6.0,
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
                            colors: _isRecording
                                ? const [
                                    Color(0xFFFF6B8B),
                                    Color(0xFFEC4899),
                                    Color(0xFF7C3AED),
                                  ]
                                : const [
                                    Color(0xFF38BDF8),
                                    Color(0xFF6366F1),
                                    Color(0xFF9333EA),
                                  ],
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.55),
                            width: 1.6,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: (_isRecording
                                      ? const Color(0xFFEC4899)
                                      : const Color(0xFF6366F1))
                                  .withValues(
                                alpha: _isRecording ? 0.50 : 0.32,
                              ),
                              blurRadius: _isRecording ? 24 : 14,
                              spreadRadius: _isRecording ? 2 : 0,
                            ),
                          ],
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Subtle top specular highlight inside the orb core.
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

/// Renders Siri / Apple Intelligence inspired fluid aurora petals, reactive
/// sonar rings, and a rotating iridescent halo tightly centered on the button.
class _SiriOrbPainter extends CustomPainter {
  final double phase;
  final double energy;
  final bool isRecording;
  final bool isLight;

  const _SiriOrbPainter({
    required this.phase,
    required this.energy,
    required this.isRecording,
    required this.isLight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const baseRadius = 42.0;

    final palette = isRecording
        ? const [
            Color(0xFF38BDF8), // Electric Cyan
            Color(0xFF818CF8), // Indigo
            Color(0xFFE879F9), // Magenta
            Color(0xFFFB7185), // Rose Coral
          ]
        : const [
            Color(0xFF38BDF8),
            Color(0xFF6366F1),
            Color(0xFFA855F7),
            Color(0xFFEC4899),
          ];

    // 1. Expanding voice-reactive pulse ripples while recording.
    if (isRecording) {
      for (int r = 0; r < 2; r++) {
        final t = ((phase / (2 * math.pi)) + r * 0.5) % 1.0;
        final rippleRadius = baseRadius + 4 + t * (42 + energy * 18);
        final rippleAlpha = (1.0 - t) * (0.28 + energy * 0.25);
        final rippleColor = Color.lerp(palette[0], palette[2], t)!;

        final ripplePaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * (1.0 - t) + 0.6
          ..color = rippleColor.withValues(alpha: rippleAlpha.clamp(0.0, 0.55));
        canvas.drawCircle(center, rippleRadius, ripplePaint);
      }
    }

    // 2. Organic morphing fluid aurora blobs orbiting directly around the button.
    final activeAmp = isRecording ? (0.26 + energy * 0.74) : 0.14;
    for (int i = 0; i < palette.length; i++) {
      final dir = i.isEven ? 1.0 : -1.0;
      final angle = phase * dir * (1.0 + i * 0.22) + i * (math.pi / 2);
      final orbitDist = isRecording
          ? (6.0 + energy * 16.0) * (0.75 + 0.25 * math.sin(phase * 2 + i))
          : 4.0 + 2.0 * math.sin(phase + i);

      final blobCenter = Offset(
        center.dx + math.cos(angle) * orbitDist,
        center.dy + math.sin(angle) * orbitDist,
      );

      final blobRadius =
          baseRadius + (isRecording ? (16.0 + energy * 30.0) : 14.0) - i * 2.2;

      final blobPath = _buildOrganicBlobPath(
        center: blobCenter,
        radius: blobRadius,
        wobble: isRecording ? (4.5 + energy * 11.5) : 3.0,
        phase: phase * (dir * 1.4) + i * 1.5,
        lobes: 3 + (i % 2),
      );

      final alpha =
          (isLight ? 0.34 : 0.44) * activeAmp + (isRecording ? 0.18 : 0.12);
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
    final ringRadius = baseRadius + (isRecording ? 4.5 + energy * 5.0 : 3.5);
    final ringRect = Rect.fromCircle(center: center, radius: ringRadius);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = isRecording ? (2.6 + energy * 1.6) : 2.0
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        transform: GradientRotation(phase * (isRecording ? 2.2 : 1.0)),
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

  Path _buildOrganicBlobPath({
    required Offset center,
    required double radius,
    required double wobble,
    required double phase,
    required int lobes,
  }) {
    const int steps = 48;
    final path = Path();
    for (int i = 0; i <= steps; i++) {
      final theta = (i / steps) * math.pi * 2;
      final harmonic = math.sin(lobes * theta + phase) * 0.65 +
          math.cos((lobes + 2) * theta - phase * 1.3) * 0.35;
      final r = radius + wobble * harmonic;
      final x = center.dx + math.cos(theta) * r;
      final y = center.dy + math.sin(theta) * r;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant _SiriOrbPainter old) =>
      old.phase != phase ||
      old.energy != energy ||
      old.isRecording != isRecording ||
      old.isLight != isLight;
}
