import 'package:flutter/material.dart';
import 'package:silky_scroll/silky_scroll.dart';

/// Shared ultra-smooth SilkyScroll presets for mouse wheel, trackpad, and touch.
class DiarySilkyScroll {
  static const Duration verticalDuration = Duration(milliseconds: 1100);
  static const Duration horizontalDuration = Duration(milliseconds: 900);
  static const Curve smoothCurve = Curves.easeOutQuart;
  static const ScrollPhysics bouncingPhysics = BouncingScrollPhysics(
    parent: AlwaysScrollableScrollPhysics(),
  );

  static Widget vertical({
    Key? key,
    ScrollController? controller,
    double scrollSpeed = 1.3,
    double decayLogFactor = 9.0,
    required SilkyScrollWidgetBuilder builder,
  }) {
    return SilkyScroll(
      key: key,
      controller: controller,
      direction: Axis.vertical,
      physics: bouncingPhysics,
      silkyScrollDuration: verticalDuration,
      scrollSpeed: scrollSpeed,
      animationCurve: smoothCurve,
      decayLogFactor: decayLogFactor,
      enableStretchEffect: false,
      builder: builder,
    );
  }

  static Widget horizontal({
    Key? key,
    ScrollController? controller,
    double scrollSpeed = 1.25,
    double decayLogFactor = 9.5,
    MouseWheelVerticalDeltaBehavior mouseWheelVerticalDeltaBehavior =
        MouseWheelVerticalDeltaBehavior.forwardToVerticalAncestorOrSelf,
    required SilkyScrollWidgetBuilder builder,
  }) {
    return SilkyScroll(
      key: key,
      controller: controller,
      direction: Axis.horizontal,
      physics: bouncingPhysics,
      silkyScrollDuration: horizontalDuration,
      scrollSpeed: scrollSpeed,
      animationCurve: smoothCurve,
      decayLogFactor: decayLogFactor,
      enableStretchEffect: false,
      mouseWheelVerticalDeltaBehavior: mouseWheelVerticalDeltaBehavior,
      builder: builder,
    );
  }
}
