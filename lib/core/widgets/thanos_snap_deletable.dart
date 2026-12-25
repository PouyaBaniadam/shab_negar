import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:thanos_snap_effect/thanos_snap_effect.dart';

/// Controller to programmatically trigger the Thanos snap effect from a parent.
class ThanosSnapController {
  Future<void> Function()? _startSnap;

  Future<void> snap() async {
    if (_startSnap != null) {
      await _startSnap!();
    }
  }
}

/// Zero-cost wrapper when idle: mounts `Snappable`, `AnimatedSize`, and its
/// `AnimationController` ONLY when `snap()` is actually triggered.
class ThanosSnapDeletable extends StatefulWidget {
  final Widget child;
  final ThanosSnapController controller;
  final VoidCallback onCompleted;
  final bool shrinkAfter;
  final double particleLifetime;

  const ThanosSnapDeletable({
    super.key,
    required this.child,
    required this.controller,
    required this.onCompleted,
    this.shrinkAfter = true,
    this.particleLifetime = 0.85,
  });

  static Future<void> preload() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(
        'packages/thanos_snap_effect/shader/thanos_snap_effect.glsl',
      );
      final shader = program.fragmentShader();

      final imgRecorder = ui.PictureRecorder();
      final imgCanvas = Canvas(imgRecorder);
      imgCanvas.drawColor(Colors.transparent, BlendMode.clear);
      final dummyTexture = await imgRecorder.endRecording().toImage(1, 1);

      shader.setImageSampler(0, dummyTexture);
      for (int i = 0; i < 10; i++) {
        shader.setFloat(i, 1.0);
      }

      final drawRecorder = ui.PictureRecorder();
      final drawCanvas = Canvas(drawRecorder);
      drawCanvas.drawRect(
        const Rect.fromLTWH(0, 0, 1, 1),
        Paint()..shader = shader,
      );
      final resultImg = await drawRecorder.endRecording().toImage(1, 1);

      resultImg.dispose();
      dummyTexture.dispose();
      shader.dispose();
    } catch (_) {}
  }

  @override
  State<ThanosSnapDeletable> createState() => _ThanosSnapDeletableState();
}

class _ThanosSnapDeletableState extends State<ThanosSnapDeletable>
    with SingleTickerProviderStateMixin {
  AnimationController? _animCtrl;
  bool _isSnapping = false;
  bool _isShrinking = false;

  @override
  void initState() {
    super.initState();
    widget.controller._startSnap = _runSnap;
  }

  @override
  void didUpdateWidget(covariant ThanosSnapDeletable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._startSnap = null;
      widget.controller._startSnap = _runSnap;
    }
  }

  @override
  void dispose() {
    widget.controller._startSnap = null;
    _animCtrl?.dispose();
    super.dispose();
  }

  Future<void> _runSnap() async {
    if (_isSnapping || _isShrinking) return;
    final deletionCallback = widget.onCompleted;
    if (!mounted) {
      deletionCallback();
      return;
    }

    _animCtrl ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    setState(() => _isSnapping = true);

    // Wait one frame so Snappable mounts around child before capturing it.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) {
      deletionCallback();
      return;
    }

    try {
      await _animCtrl!.forward().orCancel;
    } catch (_) {}

    if (widget.shrinkAfter && mounted) {
      setState(() => _isShrinking = true);
      await Future.delayed(const Duration(milliseconds: 320));
    }

    deletionCallback();
  }

  @override
  Widget build(BuildContext context) {
    // Zero wrapper/layout/shader overhead when idle.
    if (!_isSnapping && !_isShrinking) {
      return widget.child;
    }

    Widget content = Snappable(
      animation: _animCtrl!,
      outerPadding: const EdgeInsets.all(80.0),
      style: SnappableStyle(
        particleLifetime: widget.particleLifetime,
        fadeOutDuration: 0.6,
        particleSpeed: 0.8,
        particleSize:
            const SnappableParticleSize.squareFromRelativeWidth(0.007),
      ),
      child: widget.child,
    );

    if (widget.shrinkAfter) {
      content = AnimatedSize(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        child: _isShrinking
            ? const SizedBox(width: double.infinity, height: 0)
            : content,
      );
    }

    return IgnorePointer(
      ignoring: _isSnapping,
      child: content,
    );
  }
}
