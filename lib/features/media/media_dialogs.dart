import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';
import '../../core/theme/diary_palette.dart';
import '../../core/utils/desktop_media_helper.dart';
import '../../core/widgets/liquid_glass_surface.dart';
import '../../core/widgets/liquid_spring_interaction.dart';

class MediaDialogs {
  static void _hideKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod('TextInput.hide');
  }

  static Future<void> _showWithoutKeyboard(
    BuildContext context, {
    required WidgetBuilder builder,
  }) async {
    _hideKeyboard();
    await showLiquidGlassDialog<void>(context: context, builder: builder);
    _hideKeyboard();
    WidgetsBinding.instance.addPostFrameCallback((_) => _hideKeyboard());
  }

  static Future<void> showAudio(
    BuildContext context, {
    required File file,
    required String title,
  }) {
    DesktopMediaHelper.ensureInitialized();
    return _showWithoutKeyboard(
      context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: _AudioPlayerDialogBody(file: file, title: title),
      ),
    );
  }

  static Future<void> showVideo(
    BuildContext context, {
    required File file,
    required String title,
  }) {
    DesktopMediaHelper.ensureInitialized();
    return _showWithoutKeyboard(
      context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: _VideoPlayerDialogBody(file: file, title: title),
      ),
    );
  }

  static Future<void> showImage(
    BuildContext context, {
    required File file,
    required String title,
  }) {
    return _showWithoutKeyboard(
      context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(12),
        child: LiquidGlassSurface(
          borderRadius: 28,
          useBackdropGroup: false,
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ctx.palette.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Header expand button to open the image in fullscreen mode
                  LiquidGlassIconButton(
                    grouped: true,
                    size: 36,
                    iconSize: 19,
                    icon: Icons.fullscreen_rounded,
                    iconColor: ctx.palette.accent,
                    onTap: () =>
                        _openFullscreenImage(ctx, file: file, title: title),
                  ),
                  const SizedBox(width: 6),
                  LiquidGlassIconButton(
                    grouped: true,
                    size: 36,
                    iconSize: 18,
                    icon: Icons.close_rounded,
                    iconColor: ctx.palette.inkMuted,
                    onTap: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: InteractiveViewer(
                        minScale: 0.8,
                        maxScale: 4.0,
                        child: Image.file(file, fit: BoxFit.contain),
                      ),
                    ),
                    // Floating corner expand button overlay on the image preview
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: GestureDetector(
                        onTap: () =>
                            _openFullscreenImage(ctx, file: file, title: title),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Icon(
                            Icons.open_in_full_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Pushes an immersive fullscreen image viewer with pinch-to-zoom and
  /// double-tap zoom support.
  static Future<void> _openFullscreenImage(
    BuildContext context, {
    required File file,
    required String title,
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black,
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (ctx, animation, _) {
          return FadeTransition(
            opacity: animation,
            child: _FullscreenImageViewer(file: file, title: title),
          );
        },
      ),
    );
  }
}

/// Fullscreen interactive image viewer with double-tap zoom and toggleable HUD.
class _FullscreenImageViewer extends StatefulWidget {
  final File file;
  final String title;

  const _FullscreenImageViewer({required this.file, required this.title});

  @override
  State<_FullscreenImageViewer> createState() => _FullscreenImageViewerState();
}

class _FullscreenImageViewerState extends State<_FullscreenImageViewer> {
  final TransformationController _transformCtrl = TransformationController();
  bool _showOverlay = true;

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  void _handleDoubleTap() {
    if (_transformCtrl.value != Matrix4.identity()) {
      _transformCtrl.value = Matrix4.identity();
    } else {
      _transformCtrl.value = Matrix4.diagonal3Values(2.2, 2.2, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: () => setState(() => _showOverlay = !_showOverlay),
            onDoubleTap: _handleDoubleTap,
            child: InteractiveViewer(
              transformationController: _transformCtrl,
              minScale: 0.8,
              maxScale: 5.0,
              child: Center(
                child: Image.file(
                  widget.file,
                  fit: BoxFit.contain,
                  width: double.infinity,
                  height: double.infinity,
                ),
              ),
            ),
          ),
          if (_showOverlay)
            Positioned(
              top: topInset + 12,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.60),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.28),
                        ),
                      ),
                      child: const Icon(
                        Icons.fullscreen_exit_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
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

String _formatMediaDuration(Duration d) {
  final totalSeconds = d.inSeconds < 0 ? 0 : d.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) return '$hours:$mm:$ss';
  return '$mm:$ss';
}

class _AudioPlayerDialogBody extends StatefulWidget {
  final File file;
  final String title;

  const _AudioPlayerDialogBody({required this.file, required this.title});

  @override
  State<_AudioPlayerDialogBody> createState() => _AudioPlayerDialogBodyState();
}

class _AudioPlayerDialogBodyState extends State<_AudioPlayerDialogBody> {
  static const int _barCount = 42;

  final AudioPlayer _player = AudioPlayer();
  late List<double> _waveformBars;
  double? _dragProgress;

  @override
  void initState() {
    super.initState();
    final seed = widget.file.existsSync() ? widget.file.lengthSync() : 42;
    final rng = math.Random(seed);
    _waveformBars = List.generate(_barCount, (i) {
      final env = 0.55 + 0.45 * math.sin((i / (_barCount - 1)) * math.pi);
      return (0.22 + rng.nextDouble() * 0.78) * env;
    });
    _sampleFileWaveform();
    _initAudio();
  }

  /// Derives a consistent visual waveform from evenly spaced windows across
  /// any audio format (m4a, mp3, wav, ogg, aac, opus) without codec crashes.
  Future<void> _sampleFileWaveform() async {
    try {
      final length = await widget.file.length();
      if (length < 512) return;

      final raf = await widget.file.open(mode: FileMode.read);
      try {
        final headerSkip = math.min(256, length ~/ 8);
        final usable = length - headerSkip;
        final stride = usable ~/ _barCount;
        if (stride <= 0) return;

        final rawEnergies = <double>[];
        const sampleWindow = 64;

        for (int i = 0; i < _barCount; i++) {
          final pos = headerSkip + i * stride;
          await raf.setPosition(pos);
          final chunk = await raf.read(math.min(sampleWindow, length - pos));
          if (chunk.isEmpty) {
            rawEnergies.add(0.25);
            continue;
          }
          double sum = 0;
          for (final b in chunk) {
            sum += (b - 128).abs();
          }
          rawEnergies.add(sum / (chunk.length * 128.0));
        }

        final minVal = rawEnergies.reduce(math.min);
        final maxVal = rawEnergies.reduce(math.max);
        final span = (maxVal - minVal).abs();

        if (span > 0.01 && mounted) {
          setState(() {
            _waveformBars = [
              for (int i = 0; i < rawEnergies.length; i++)
                (0.20 + ((rawEnergies[i] - minVal) / span) * 0.80).clamp(
                  0.18,
                  1.0,
                ),
            ];
          });
        }
      } finally {
        await raf.close();
      }
    } catch (_) {
      // Keep deterministic fallback bars seamlessly.
    }
  }

  Future<void> _initAudio() async {
    await _player.setFilePath(widget.file.path);
    await _player.play();
  }

  Future<void> _seekToProgress(double progress) async {
    final total = _player.duration;
    if (total == null || total.inMilliseconds <= 0) return;
    final targetMs = (total.inMilliseconds * progress.clamp(0.0, 1.0)).round();
    await _player.seek(Duration(milliseconds: targetMs));
  }

  Future<void> _togglePlayPause(PlayerState? state) async {
    final playing = state?.playing ?? false;
    final completed = state?.processingState == ProcessingState.completed;
    if (completed) {
      await _player.seek(Duration.zero);
      await _player.play();
    } else if (playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return LiquidGlassSurface(
      borderRadius: 28,
      useBackdropGroup: false,
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.graphic_eq_rounded, color: p.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              LiquidGlassIconButton(
                grouped: true,
                size: 36,
                iconSize: 18,
                icon: Icons.close_rounded,
                iconColor: p.inkMuted,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // Single unified interactive LTR waveform scrubber.
          Directionality(
            textDirection: TextDirection.ltr,
            child: StreamBuilder<Duration>(
              stream: _player.positionStream,
              builder: (context, posSnap) {
                final total = _player.duration ?? Duration.zero;
                final pos = posSnap.data ?? Duration.zero;
                final liveProgress = total.inMilliseconds <= 0
                    ? 0.0
                    : (pos.inMilliseconds / total.inMilliseconds).clamp(
                        0.0,
                        1.0,
                      );
                final effectiveProgress = _dragProgress ?? liveProgress;
                final displayPos = _dragProgress != null
                    ? Duration(
                        milliseconds: (total.inMilliseconds * _dragProgress!)
                            .round(),
                      )
                    : pos;

                return Column(
                  children: [
                    _InteractiveWaveformScrubber(
                      bars: _waveformBars,
                      progress: effectiveProgress,
                      activeColor: p.accent,
                      secondaryColor: p.accentSecondary,
                      inactiveColor: p.inkMuted.withValues(alpha: 0.28),
                      onScrubUpdate: (v) {
                        setState(() => _dragProgress = v);
                      },
                      onScrubEnd: (v) async {
                        await _seekToProgress(v);
                        if (mounted) {
                          setState(() => _dragProgress = null);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _formatMediaDuration(displayPos),
                          style: TextStyle(
                            color: p.inkMuted,
                            fontSize: 12,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          _formatMediaDuration(total),
                          style: TextStyle(
                            color: p.inkMuted,
                            fontSize: 12,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          StreamBuilder<PlayerState>(
            stream: _player.playerStateStream,
            builder: (context, stateSnap) {
              final state = stateSnap.data;
              final playing =
                  (state?.playing ?? false) &&
                  state?.processingState != ProcessingState.completed;
              return _ElasticPlayPauseOrb(
                isPlaying: playing,
                accent: p.accent,
                accentSecondary: p.accentSecondary,
                onTap: () => _togglePlayPause(state),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ElasticPlayPauseOrb extends StatelessWidget {
  final bool isPlaying;
  final Color accent;
  final Color accentSecondary;
  final VoidCallback onTap;

  const _ElasticPlayPauseOrb({
    required this.isPlaying,
    required this.accent,
    required this.accentSecondary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidSpringInteraction(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      inflateOnPress: true,
      scaleDelta: 0.10,
      maxDragOffset: 5.0,
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [accent, accentSecondary],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.45),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.42),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(
          isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          color: Colors.white,
          size: 32,
        ),
      ),
    );
  }
}

/// Single-track interactive waveform where tapping or dragging left-to-right
/// directly scrubs audio playback.
class _InteractiveWaveformScrubber extends StatelessWidget {
  final List<double> bars;
  final double progress;
  final Color activeColor;
  final Color secondaryColor;
  final Color inactiveColor;
  final ValueChanged<double> onScrubUpdate;
  final ValueChanged<double> onScrubEnd;

  const _InteractiveWaveformScrubber({
    required this.bars,
    required this.progress,
    required this.activeColor,
    required this.secondaryColor,
    required this.inactiveColor,
    required this.onScrubUpdate,
    required this.onScrubEnd,
  });

  double _fractionFor(double dx, double width) {
    if (width <= 0) return 0.0;
    return (dx / width).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) {
            final v = _fractionFor(d.localPosition.dx, width);
            onScrubUpdate(v);
            onScrubEnd(v);
          },
          onHorizontalDragStart: (d) {
            onScrubUpdate(_fractionFor(d.localPosition.dx, width));
          },
          onHorizontalDragUpdate: (d) {
            onScrubUpdate(_fractionFor(d.localPosition.dx, width));
          },
          onHorizontalDragEnd: (_) {
            onScrubEnd(progress);
          },
          child: SizedBox(
            height: 60,
            width: double.infinity,
            child: CustomPaint(
              painter: _WaveformScrubberPainter(
                bars: bars,
                progress: progress,
                activeColor: activeColor,
                secondaryColor: secondaryColor,
                inactiveColor: inactiveColor,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WaveformScrubberPainter extends CustomPainter {
  final List<double> bars;
  final double progress;
  final Color activeColor;
  final Color secondaryColor;
  final Color inactiveColor;

  const _WaveformScrubberPainter({
    required this.bars,
    required this.progress,
    required this.activeColor,
    required this.secondaryColor,
    required this.inactiveColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;

    final count = bars.length;
    final slotWidth = size.width / count;
    final barWidth = (slotWidth * 0.54).clamp(2.4, 4.5);
    final midY = size.height / 2;
    final maxBarHeight = size.height - 12;
    final scrubX = progress.clamp(0.0, 1.0) * size.width;

    final activeShader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [activeColor, secondaryColor],
    ).createShader(Offset.zero & size);

    final activePaint = Paint()..shader = activeShader;
    final inactivePaint = Paint()..color = inactiveColor;

    for (int i = 0; i < count; i++) {
      final centerX = (i + 0.5) * slotWidth;
      final barH = (maxBarHeight * bars[i]).clamp(6.0, maxBarHeight);
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(centerX, midY),
          width: barWidth,
          height: barH,
        ),
        const Radius.circular(4),
      );
      canvas.drawRRect(rect, centerX <= scrubX ? activePaint : inactivePaint);
    }

    // Sleek vertical playhead indicator showing exact draggable scrub point.
    final playheadX = scrubX.clamp(2.0, size.width - 2.0);
    final playheadPaint = Paint()
      ..color = activeColor
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(playheadX, 4),
      Offset(playheadX, size.height - 4),
      playheadPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _WaveformScrubberPainter old) =>
      old.progress != progress ||
      old.bars != bars ||
      old.activeColor != activeColor ||
      old.inactiveColor != inactiveColor;
}

class _VideoPlayerDialogBody extends StatefulWidget {
  final File file;
  final String title;

  const _VideoPlayerDialogBody({required this.file, required this.title});

  @override
  State<_VideoPlayerDialogBody> createState() => _VideoPlayerDialogBodyState();
}

class _VideoPlayerDialogBodyState extends State<_VideoPlayerDialogBody> {
  late final VideoPlayerController _controller;
  double? _dragValue;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(widget.file)
      ..initialize().then((_) {
        if (mounted) {
          setState(() {});
          _controller.play();
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _togglePlayPause(VideoPlayerValue val) async {
    final atEnd = val.duration > Duration.zero && val.position >= val.duration;
    if (atEnd) {
      await _controller.seekTo(Duration.zero);
      await _controller.play();
    } else if (val.isPlaying) {
      await _controller.pause();
    } else {
      await _controller.play();
    }
  }

  /// Opens the active video in fullscreen mode while sharing the same
  /// [VideoPlayerController] so playback continues without interruption.
  Future<void> _openFullscreenVideo() async {
    if (!_controller.value.isInitialized) return;
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black,
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (ctx, animation, _) {
          return FadeTransition(
            opacity: animation,
            child: _FullscreenVideoPlayer(
              controller: _controller,
              title: widget.title,
            ),
          );
        },
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final maxVideoHeight = MediaQuery.sizeOf(context).height * 0.54;

    return LiquidGlassSurface(
      borderRadius: 28,
      useBackdropGroup: false,
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Header expand button to switch video to fullscreen
              if (_controller.value.isInitialized) ...[
                LiquidGlassIconButton(
                  grouped: true,
                  size: 36,
                  iconSize: 19,
                  icon: Icons.fullscreen_rounded,
                  iconColor: p.accent,
                  onTap: _openFullscreenVideo,
                ),
                const SizedBox(width: 6),
              ],
              LiquidGlassIconButton(
                grouped: true,
                size: 36,
                iconSize: 18,
                icon: Icons.close_rounded,
                iconColor: p.inkMuted,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_controller.value.isInitialized) ...[
            ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: _controller,
              builder: (_, val, __) {
                final totalMs = val.duration.inMilliseconds;
                final posMs = val.position.inMilliseconds;
                final liveProgress = totalMs <= 0
                    ? 0.0
                    : (posMs / totalMs).clamp(0.0, 1.0);
                final effectiveProgress = _dragValue ?? liveProgress;
                final displayPos = _dragValue != null
                    ? Duration(milliseconds: (totalMs * _dragValue!).round())
                    : val.position;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: maxVideoHeight),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: AspectRatio(
                          aspectRatio: val.aspectRatio,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              GestureDetector(
                                onTap: () => _togglePlayPause(val),
                                child: VideoPlayer(_controller),
                              ),
                              if (!val.isPlaying)
                                IgnorePointer(
                                  child: Container(
                                    width: 56,
                                    height: 56,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.black.withValues(
                                        alpha: 0.45,
                                      ),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.4,
                                        ),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.play_arrow_rounded,
                                      color: Colors.white,
                                      size: 34,
                                    ),
                                  ),
                                ),
                              // Floating corner expand button overlay on the video frame
                              Positioned(
                                bottom: 10,
                                right: 10,
                                child: GestureDetector(
                                  onTap: _openFullscreenVideo,
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.55,
                                      ),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.35,
                                        ),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.open_in_full_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Forced Left-to-Right scrubber & timestamps even in RTL.
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Column(
                        children: [
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 7,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 14,
                              ),
                            ),
                            child: Slider(
                              value: effectiveProgress,
                              activeColor: p.accent,
                              inactiveColor: p.inkMuted.withValues(alpha: 0.28),
                              onChanged: (v) {
                                setState(() => _dragValue = v);
                              },
                              onChangeEnd: (v) async {
                                if (totalMs > 0) {
                                  await _controller.seekTo(
                                    Duration(
                                      milliseconds: (totalMs * v).round(),
                                    ),
                                  );
                                }
                                if (mounted) setState(() => _dragValue = null);
                              },
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatMediaDuration(displayPos),
                                  style: TextStyle(
                                    color: p.inkMuted,
                                    fontSize: 12,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Text(
                                  _formatMediaDuration(val.duration),
                                  style: TextStyle(
                                    color: p.inkMuted,
                                    fontSize: 12,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ElasticPlayPauseOrb(
                      isPlaying: val.isPlaying,
                      accent: p.accent,
                      accentSecondary: p.accentSecondary,
                      onTap: () => _togglePlayPause(val),
                    ),
                  ],
                );
              },
            ),
          ] else
            const Padding(
              padding: EdgeInsets.all(40),
              child: CircularProgressIndicator(),
            ),
        ],
      ),
    );
  }
}

/// Fullscreen video player reusing the active [VideoPlayerController] without
/// interrupting playback or reloading the file.
class _FullscreenVideoPlayer extends StatefulWidget {
  final VideoPlayerController controller;
  final String title;

  const _FullscreenVideoPlayer({required this.controller, required this.title});

  @override
  State<_FullscreenVideoPlayer> createState() => _FullscreenVideoPlayerState();
}

class _FullscreenVideoPlayerState extends State<_FullscreenVideoPlayer> {
  double? _dragValue;
  bool _showControls = true;

  Future<void> _togglePlayPause(VideoPlayerValue val) async {
    final atEnd = val.duration > Duration.zero && val.position >= val.duration;
    if (atEnd) {
      await widget.controller.seekTo(Duration.zero);
      await widget.controller.play();
    } else if (val.isPlaying) {
      await widget.controller.pause();
    } else {
      await widget.controller.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: Colors.black,
      body: ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: widget.controller,
        builder: (context, val, _) {
          final totalMs = val.duration.inMilliseconds;
          final posMs = val.position.inMilliseconds;
          final liveProgress = totalMs <= 0
              ? 0.0
              : (posMs / totalMs).clamp(0.0, 1.0);
          final effectiveProgress = _dragValue ?? liveProgress;
          final displayPos = _dragValue != null
              ? Duration(milliseconds: (totalMs * _dragValue!).round())
              : val.position;

          return Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _showControls = !_showControls),
                child: Center(
                  child: InteractiveViewer(
                    minScale: 1.0,
                    maxScale: 3.0,
                    child: AspectRatio(
                      aspectRatio: val.aspectRatio,
                      child: VideoPlayer(widget.controller),
                    ),
                  ),
                ),
              ),
              if (_showControls) ...[
                // Top title bar & exit fullscreen button
                Positioned(
                  top: topInset + 12,
                  left: 16,
                  right: 16,
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.22),
                            ),
                          ),
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.60),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.28),
                            ),
                          ),
                          child: const Icon(
                            Icons.fullscreen_exit_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Bottom LTR playback & scrubber control bar
                Positioned(
                  bottom: bottomInset + 18,
                  left: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.20),
                      ),
                    ),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => _togglePlayPause(val),
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: p.accent,
                              ),
                              child: Icon(
                                val.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _formatMediaDuration(displayPos),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 4,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 7,
                                ),
                                overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 14,
                                ),
                              ),
                              child: Slider(
                                value: effectiveProgress,
                                activeColor: p.accent,
                                inactiveColor: Colors.white.withValues(
                                  alpha: 0.28,
                                ),
                                onChanged: (v) {
                                  setState(() => _dragValue = v);
                                },
                                onChangeEnd: (v) async {
                                  if (totalMs > 0) {
                                    await widget.controller.seekTo(
                                      Duration(
                                        milliseconds: (totalMs * v).round(),
                                      ),
                                    );
                                  }
                                  if (mounted) {
                                    setState(() => _dragValue = null);
                                  }
                                },
                              ),
                            ),
                          ),
                          Text(
                            _formatMediaDuration(val.duration),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
