import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:thanos_snap_effect/thanos_snap_effect.dart';

/// Controller to programmatically trigger the Thanos snap effect from a parent.
class ThanosSnapController {
  Future<void> Function()? _startSnap;

  /// Triggers the particle snap animation.
  Future<void> snap() async {
    if (_startSnap != null) {
      await _startSnap!();
    }
  }
}

/// A highly reusable wrapper that applies the Thanos Snap particle effect
/// to any widget when deleted. It automatically blocks pointer events during
/// the animation and seamlessly shrinks its height to remove itself from lists.
class ThanosSnapDeletable extends StatefulWidget {
  final Widget child;
  final ThanosSnapController controller;
  final VoidCallback onCompleted;

  /// Whether the widget should cleanly animate its height to 0 after snapping.
  /// (True for lists, False for full-page deletions).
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

  /// Safely preloads the Thanos fragment shader on the GPU by passing a
  /// 1x1 transparent dummy texture. This forces Impeller to compile the Pipeline
  /// State Object (PSO) during startup without triggering a SIGSEGV crash,
  /// eliminating the massive frame drop (Jank) on the first deletion.
  static Future<void> preload() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(
        'packages/thanos_snap_effect/shader/thanos_snap_effect.glsl',
      );
      final shader = program.fragmentShader();

      // Create a dummy 1x1 invisible texture
      final imgRecorder = ui.PictureRecorder();
      final imgCanvas = Canvas(imgRecorder);
      imgCanvas.drawColor(Colors.transparent, BlendMode.clear);
      final dummyTexture = await imgRecorder.endRecording().toImage(1, 1);

      // Bind the dummy texture so the shader safely compiles without memory errors
      shader.setImageSampler(0, dummyTexture);
      for (int i = 0; i < 10; i++) {
        shader.setFloat(i, 1.0);
      }

      // Execute a micro-draw to compile the PSO on the GPU
      final drawRecorder = ui.PictureRecorder();
      final drawCanvas = Canvas(drawRecorder);
      drawCanvas.drawRect(
        const Rect.fromLTWH(0, 0, 1, 1),
        Paint()..shader = shader,
      );
      final resultImg = await drawRecorder.endRecording().toImage(1, 1);

      // Cleanup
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
  late AnimationController _animCtrl;
  bool _isSnapping = false;
  bool _isShrinking = false;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    widget.controller._startSnap = _runSnap;
  }

  @override
  void didUpdateWidget(covariant ThanosSnapDeletable oldWidget) {
    super.didUpdateWidget(oldWidget);
    // حل مشکل قطع شدن کنترلر:
    // وقتی لیست Rebuild می‌شود (مثل زمان ایمپورت بک‌آپ)، ویجت یک کنترلر جدید دریافت می‌کند.
    // اینجا کنترلر قدیمی را قطع و وظیفه را به کنترلر جدید وصل می‌کنیم.
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._startSnap = null;
      widget.controller._startSnap = _runSnap;
    }
  }

  @override
  void dispose() {
    widget.controller._startSnap = null;
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSnap() async {
    if (_isSnapping) return;

    if (mounted) {
      setState(() => _isSnapping = true);
    }

    // حل مشکل حذف نشدن از دیتابیس:
    // این کال‌بک (که وظیفه‌اش حذف واقعی از دیتابیس است) را ذخیره می‌کنیم
    // تا حتی اگر کاربر اسکرول کرد و این ویجت از صفحه خارج (Unmount) شد،
    // باز هم حذف در پس‌زمینه با موفقیت انجام شود.
    final deletionCallback = widget.onCompleted;

    try {
      await _animCtrl.forward().orCancel;
    } catch (_) {}

    if (widget.shrinkAfter && mounted) {
      setState(() => _isShrinking = true);
      await Future.delayed(const Duration(milliseconds: 320));
    }

    // اجرای تضمینی حذف از دیتابیس
    deletionCallback();
  }

  @override
  Widget build(BuildContext context) {
    Widget content = Snappable(
      animation: _animCtrl,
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
