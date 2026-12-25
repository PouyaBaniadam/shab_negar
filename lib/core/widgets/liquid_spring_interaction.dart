import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

class LiquidSpringInteraction extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final bool inflateOnPress;
  final double? scaleDelta;
  final double maxDragOffset;
  final bool enableHaptics;
  final bool enableSpecularGleam;

  const LiquidSpringInteraction({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.inflateOnPress = true,
    this.scaleDelta,
    this.maxDragOffset = 5.5,
    this.enableHaptics = true,
    this.enableSpecularGleam = true,
  });

  @override
  State<LiquidSpringInteraction> createState() =>
      _LiquidSpringInteractionState();
}

class _LiquidSpringInteractionState extends State<LiquidSpringInteraction>
    with TickerProviderStateMixin {
  static const SpringDescription _pressSpring = SpringDescription(
    mass: 1.0,
    stiffness: 520.0,
    damping: 26.0,
  );

  static const SpringDescription _releaseJellySpring = SpringDescription(
    mass: 1.0,
    stiffness: 300.0,
    damping: 13.5,
  );

  static const SpringDescription _dragReturnSpring = SpringDescription(
    mass: 1.0,
    stiffness: 280.0,
    damping: 14.0,
  );

  AnimationController? _pressCtrl;
  AnimationController? _dragXCtrl;
  AnimationController? _dragYCtrl;
  Listenable? _combinedMotion;

  int? _activePointer;
  Offset _downGlobalPos = Offset.zero;
  Alignment _touchAlignment = Alignment.center;
  bool _isTracking = false;

  bool _ensureControllers() {
    if (_combinedMotion != null) return false;
    _pressCtrl = AnimationController.unbounded(vsync: this, value: 0.0);
    _dragXCtrl = AnimationController.unbounded(vsync: this, value: 0.0);
    _dragYCtrl = AnimationController.unbounded(vsync: this, value: 0.0);
    _combinedMotion = Listenable.merge([_pressCtrl!, _dragXCtrl!, _dragYCtrl!]);
    return true;
  }

  @override
  void dispose() {
    _pressCtrl?.dispose();
    _dragXCtrl?.dispose();
    _dragYCtrl?.dispose();
    super.dispose();
  }

  double _rubberBand(double delta, double maxOffset) {
    if (maxOffset <= 0) return 0.0;
    return maxOffset * (delta / (delta.abs() + maxOffset * 2.4));
  }

  void _updateTouchAlignment(Offset localPos) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.isEmpty) return;
    final ax = ((localPos.dx / box.size.width) * 2.0 - 1.0).clamp(-1.0, 1.0);
    final ay = ((localPos.dy / box.size.height) * 2.0 - 1.0).clamp(-1.0, 1.0);
    _touchAlignment = Alignment(ax, ay);
  }

  void _onPointerDown(PointerDownEvent event) {
    if (widget.onTap == null) return;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final createdNow = _ensureControllers();
    _activePointer = event.pointer;
    _downGlobalPos = event.position;
    _isTracking = true;
    _updateTouchAlignment(event.localPosition);

    if (createdNow && mounted) {
      setState(() {});
    }

    if (reduceMotion) {
      _pressCtrl!.value = 1.0;
      return;
    }

    _pressCtrl!.animateWith(
      SpringSimulation(_pressSpring, _pressCtrl!.value, 1.0, 0.0),
    );
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_isTracking || event.pointer != _activePointer) return;
    final delta = event.position - _downGlobalPos;

    if (delta.distance > 22.0) {
      _release();
      return;
    }

    _updateTouchAlignment(event.localPosition);
    if (MediaQuery.disableAnimationsOf(context)) return;

    _dragXCtrl?.value = _rubberBand(delta.dx, widget.maxDragOffset);
    _dragYCtrl?.value = _rubberBand(delta.dy, widget.maxDragOffset);
  }

  void _release() {
    if (!_isTracking && _activePointer == null) return;
    _isTracking = false;
    _activePointer = null;

    if (!mounted) return;
    final pressCtrl = _pressCtrl;
    final dragXCtrl = _dragXCtrl;
    final dragYCtrl = _dragYCtrl;
    if (pressCtrl == null || dragXCtrl == null || dragYCtrl == null) return;

    if (MediaQuery.disableAnimationsOf(context)) {
      pressCtrl.value = 0.0;
      dragXCtrl.value = 0.0;
      dragYCtrl.value = 0.0;
      return;
    }

    pressCtrl.animateWith(
      SpringSimulation(
        _releaseJellySpring,
        pressCtrl.value,
        0.0,
        pressCtrl.velocity,
      ),
    );
    if (dragXCtrl.value.abs() > 0.01) {
      dragXCtrl.animateWith(
        SpringSimulation(_dragReturnSpring, dragXCtrl.value, 0.0, 0.0),
      );
    } else {
      dragXCtrl.value = 0.0;
    }
    if (dragYCtrl.value.abs() > 0.01) {
      dragYCtrl.animateWith(
        SpringSimulation(_dragReturnSpring, dragYCtrl.value, 0.0, 0.0),
      );
    } else {
      dragYCtrl.value = 0.0;
    }
  }

  void _handleTap() {
    if (widget.enableHaptics) {
      HapticFeedback.selectionClick();
    }
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;

    final motion = _combinedMotion;
    if (motion == null) {
      return Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _handleTap,
          child: widget.child,
        ),
      );
    }

    final isLight = Theme.of(context).brightness == Brightness.light;
    final effectiveDelta =
        widget.scaleDelta ?? (widget.inflateOnPress ? 0.048 : -0.020);

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTap,
        child: AnimatedBuilder(
          animation: motion,
          child: widget.child,
          builder: (context, child) {
            final p = _pressCtrl!.value;
            final dx = _dragXCtrl!.value;
            final dy = _dragYCtrl!.value;

            final baseScale = 1.0 + p * effectiveDelta;
            final axisDiff =
                ((dx.abs() - dy.abs()) * 0.0055).clamp(-0.036, 0.036);
            final scaleX = (baseScale + axisDiff).clamp(0.90, 1.12);
            final scaleY = (baseScale - axisDiff * 0.55).clamp(0.90, 1.12);
            final gleamIntensity = p.clamp(0.0, 1.0);

            Widget transformed = Transform.translate(
              offset: Offset(dx, dy),
              child: Transform.scale(
                scaleX: scaleX,
                scaleY: scaleY,
                alignment: Alignment.center,
                child: child,
              ),
            );

            if (widget.enableSpecularGleam && gleamIntensity > 0.01) {
              transformed = Stack(
                fit: StackFit.passthrough,
                children: [
                  transformed,
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Transform.translate(
                        offset: Offset(dx, dy),
                        child: Transform.scale(
                          scaleX: scaleX,
                          scaleY: scaleY,
                          alignment: Alignment.center,
                          child: ClipRRect(
                            borderRadius: widget.borderRadius,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: _touchAlignment,
                                  radius: 1.15,
                                  colors: [
                                    Colors.white.withValues(
                                      alpha: gleamIntensity *
                                          (isLight ? 0.36 : 0.24),
                                    ),
                                    Colors.white.withValues(
                                      alpha: gleamIntensity *
                                          (isLight ? 0.10 : 0.06),
                                    ),
                                    Colors.transparent,
                                  ],
                                  stops: const [0.0, 0.45, 1.0],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }

            return transformed;
          },
        ),
      ),
    );
  }
}
