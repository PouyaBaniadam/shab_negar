import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../theme/diary_palette.dart';
import 'liquid_glass_surface.dart';

enum DiaryToastTone { info, success, warning, error }

/// Floating iOS-style Liquid Glass banner/snackbar rendered in the root overlay
/// so it appears cleanly above pages, keyboards, FABs, and modal bottom sheets.
class DiaryGlassToast {
  static OverlayEntry? _activeEntry;
  static VoidCallback? _activeForceRemove;

  static void show(
    BuildContext context, {
    required String message,
    DiaryToastTone tone = DiaryToastTone.info,
    IconData? icon,
    Duration duration = const Duration(milliseconds: 3000),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _activeForceRemove?.call();
    _activeEntry = null;
    _activeForceRemove = null;

    var removed = false;
    late OverlayEntry entry;

    void removeNow() {
      if (removed) return;
      removed = true;
      if (identical(_activeEntry, entry)) {
        _activeEntry = null;
        _activeForceRemove = null;
      }
      entry.remove();
    }

    entry = OverlayEntry(
      builder: (_) => _GlassToastOverlay(
        message: message,
        tone: tone,
        icon: icon,
        duration: duration,
        onRemoved: removeNow,
      ),
    );

    _activeEntry = entry;
    _activeForceRemove = removeNow;
    overlay.insert(entry);
  }
}

class _GlassToastOverlay extends StatefulWidget {
  final String message;
  final DiaryToastTone tone;
  final IconData? icon;
  final Duration duration;
  final VoidCallback onRemoved;

  const _GlassToastOverlay({
    required this.message,
    required this.tone,
    this.icon,
    required this.duration,
    required this.onRemoved,
  });

  @override
  State<_GlassToastOverlay> createState() => _GlassToastOverlayState();
}

class _GlassToastOverlayState extends State<_GlassToastOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _enterCtrl;
  late final AnimationController _progressCtrl;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();

    if (widget.tone == DiaryToastTone.error) {
      HapticFeedback.mediumImpact();
    } else if (widget.tone == DiaryToastTone.success) {
      HapticFeedback.lightImpact();
    }

    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _scaleAnim = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _enterCtrl,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    _fadeAnim = CurvedAnimation(
      parent: _enterCtrl,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _slideAnim = Tween<Offset>(begin: const Offset(0, -0.38), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _enterCtrl,
            curve: Curves.easeOutBack,
            reverseCurve: Curves.easeInCubic,
          ),
        );

    _progressCtrl = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _dismiss();
        }
      });

    _enterCtrl.forward();
    _progressCtrl.forward();
  }

  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    try {
      await _enterCtrl.reverse();
    } catch (_) {}
    if (mounted) widget.onRemoved();
  }

  @override
  void dispose() {
    _progressCtrl.dispose();
    _enterCtrl.dispose();
    super.dispose();
  }

  (Color accent, IconData icon) _resolveTone(DiaryPalette p) {
    return switch (widget.tone) {
      DiaryToastTone.success => (
        const Color(0xFF10B981),
        widget.icon ?? Icons.check_circle_rounded,
      ),
      DiaryToastTone.warning => (
        const Color(0xFFF59E0B),
        widget.icon ?? Icons.warning_amber_rounded,
      ),
      DiaryToastTone.error => (
        p.danger,
        widget.icon ?? Icons.error_outline_rounded,
      ),
      DiaryToastTone.info => (
        p.accent,
        widget.icon ?? Icons.info_outline_rounded,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final topInset = MediaQuery.paddingOf(context).top;
    final (toneColor, toneIcon) = _resolveTone(p);

    return Positioned(
      top: topInset + 12,
      left: 16,
      right: 16,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SlideTransition(
            position: _slideAnim,
            child: FadeTransition(
              opacity: _fadeAnim,
              child: ScaleTransition(
                scale: _scaleAnim,
                child: Dismissible(
                  key: UniqueKey(),
                  direction: DismissDirection.up,
                  onDismissed: (_) => widget.onRemoved(),
                  child: Material(
                    type: MaterialType.transparency,
                    child: LiquidGlassSurface(
                      borderRadius: 24,
                      useBackdropGroup: false,
                      quality: GlassQuality.standard,
                      tintOverride: toneColor,
                      stretchOnTouch: true,
                      inflateOnTouch: false,
                      onTap: _dismiss,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Stack(
                          children: [
                            // Subtle tint glow + specular light sweep on entrance
                            Positioned.fill(
                              child: IgnorePointer(
                                child: AnimatedBuilder(
                                  animation: _progressCtrl,
                                  builder: (_, __) {
                                    final sweepT = (_progressCtrl.value / 0.30)
                                        .clamp(0.0, 1.0);
                                    final sweepAlpha = sweepT < 1.0
                                        ? (1.0 - sweepT) *
                                              (p.isLight ? 0.34 : 0.22)
                                        : 0.0;
                                    return DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment(
                                            -1.5 + sweepT * 3.0,
                                            -0.6,
                                          ),
                                          end: Alignment(
                                            -0.5 + sweepT * 3.0,
                                            0.6,
                                          ),
                                          colors: [
                                            toneColor.withValues(
                                              alpha: p.isLight ? 0.07 : 0.12,
                                            ),
                                            Colors.white.withValues(
                                              alpha: sweepAlpha,
                                            ),
                                            toneColor.withValues(
                                              alpha: p.isLight ? 0.04 : 0.08,
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                12,
                                14,
                                14,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: toneColor.withValues(alpha: 0.18),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: toneColor.withValues(
                                          alpha: 0.42,
                                        ),
                                        width: 0.9,
                                      ),
                                    ),
                                    child: Icon(
                                      toneIcon,
                                      color: toneColor,
                                      size: 18.5,
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Flexible(
                                    child: Text(
                                      widget.message,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: p.ink,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Luminous hairline countdown bar at bottom edge
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: IgnorePointer(
                                child: AnimatedBuilder(
                                  animation: _progressCtrl,
                                  builder: (_, __) {
                                    final remaining =
                                        (1.0 - _progressCtrl.value).clamp(
                                          0.0,
                                          1.0,
                                        );
                                    return FractionallySizedBox(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      widthFactor: remaining,
                                      child: Container(
                                        height: 2.5,
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              toneColor.withValues(alpha: 0.85),
                                              p.accentSecondary.withValues(
                                                alpha: 0.75,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
