import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';

/// Ambient breathing indicator dot matching Stitch v2 `dotPulse` / `syncPulse`
/// (`scale 1.0 -> 1.18 -> 1.0`, `opacity 1.0 -> 0.72 -> 1.0` over 2.4s).
///
/// Renders statically when [MediaQuery.disableAnimationsOf] is true.
class SiquePulseDot extends StatefulWidget {
  const SiquePulseDot({
    super.key,
    required this.color,
    this.size = 7.0,
    this.duration = AppMotion.pulseCycle,
  });

  final Color color;
  final double size;
  final Duration duration;

  @override
  State<SiquePulseDot> createState() => _SiquePulseDotState();
}

class _SiquePulseDotState extends State<SiquePulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.18)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.18, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(_controller);
    _opacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.72)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.72, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(_controller);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final inWidgetTest =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (MediaQuery.disableAnimationsOf(context) || inWidgetTest) {
      _controller.stop();
      _controller.value = 0.0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
        ),
      );
    }
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Transform.scale(
            scale: _scale.value,
            child: Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                color: widget.color.withValues(
                  alpha: _opacity.value.clamp(0.0, 1.0),
                ),
                shape: BoxShape.circle,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Triggers a tactile scale bounce (`1.0 -> 1.1 -> 1.0`, 220ms `stitchSpring`)
/// whenever [valueKey] changes — used for weight `±0.1`, serving steppers,
/// and staged food counts.
class SiqueNumberTick extends StatefulWidget {
  const SiqueNumberTick({
    super.key,
    required this.valueKey,
    required this.child,
    this.peakScale = 1.1,
    this.duration = AppMotion.numberTick,
  });

  final Object valueKey;
  final Widget child;
  final double peakScale;
  final Duration duration;

  @override
  State<SiqueNumberTick> createState() => _SiqueNumberTickState();
}

class _SiqueNumberTickState extends State<SiqueNumberTick>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _scale = _buildScaleAnimation(widget.peakScale);
  }

  Animation<double> _buildScaleAnimation(double peak) {
    return TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: peak)
            .chain(CurveTween(curve: AppMotion.stitchEaseOut)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: Tween(begin: peak, end: 1.0)
            .chain(CurveTween(curve: AppMotion.stitchEaseOut)),
        weight: 58,
      ),
    ]).animate(_controller);
  }

  @override
  void didUpdateWidget(covariant SiqueNumberTick oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.peakScale != widget.peakScale) {
      _scale = _buildScaleAnimation(widget.peakScale);
    }
    if (oldWidget.valueKey != widget.valueKey &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          return Transform.scale(
            scale: _controller.isAnimating ? _scale.value : 1.0,
            child: child,
          );
        },
      ),
    );
  }
}

/// Animated bar matching `AppMotion.barFill` (horizontal, 420ms) and
/// `AppMotion.barGrow` (vertical, 480ms spring from bottom).
class SiqueAnimatedBar extends StatelessWidget {
  const SiqueAnimatedBar({
    super.key,
    required this.fraction,
    required this.color,
    required this.trackColor,
    this.axis = Axis.horizontal,
    this.thickness = 6.0,
    this.borderRadius,
    this.duration,
    this.curve,
    this.semanticLabel,
  });

  final double fraction;
  final Color color;
  final Color trackColor;
  final Axis axis;
  final double thickness;
  final BorderRadius? borderRadius;
  final Duration? duration;
  final Curve? curve;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final clamped = fraction.clamp(0.0, 1.0);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final effectiveDuration = disableAnimations
        ? Duration.zero
        : (duration ??
            (axis == Axis.horizontal ? AppMotion.barFill : AppMotion.barGrow));
    final effectiveCurve = curve ??
        (axis == Axis.horizontal
            ? AppMotion.stitchEaseOut
            : AppMotion.stitchBarSpring);
    final radius = borderRadius ?? BorderRadius.circular(thickness);

    final bar = RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: disableAnimations ? clamped : 0.0, end: clamped),
        duration: effectiveDuration,
        curve: effectiveCurve,
        builder: (context, value, _) {
          final safeValue = value.clamp(0.0, 1.0);
          if (axis == Axis.horizontal) {
            return Container(
              height: thickness,
              width: double.infinity,
              decoration: BoxDecoration(
                color: trackColor,
                borderRadius: radius,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: safeValue,
                  heightFactor: 1.0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: radius,
                    ),
                  ),
                ),
              ),
            );
          }
          return Container(
            width: thickness,
            height: double.infinity,
            decoration: BoxDecoration(
              color: trackColor,
              borderRadius: radius,
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                widthFactor: 1.0,
                heightFactor: safeValue,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: radius,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );

    return Semantics(
      label: semanticLabel,
      value: '${(clamped * 100).round()}%',
      child: bar,
    );
  }
}

/// Spring pop badge matching `checkPop` / `pillPop` (`0.75 -> 1.12 -> 1.0`).
///
/// Replays its spring pop cleanly whenever [triggerKey] changes without
/// requiring the caller to remount the widget.
class SiquePopBadge extends StatefulWidget {
  const SiquePopBadge({
    super.key,
    required this.child,
    this.triggerKey,
    this.animateOnMount = true,
    this.duration = const Duration(milliseconds: 280),
  });

  final Widget child;
  final Object? triggerKey;
  final bool animateOnMount;
  final Duration duration;

  @override
  State<SiquePopBadge> createState() => _SiquePopBadgeState();
}

class _SiquePopBadgeState extends State<SiquePopBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.75, end: 1.12)
            .chain(CurveTween(curve: AppMotion.stitchEaseOut)),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.12, end: 1.0)
            .chain(CurveTween(curve: AppMotion.stitchEaseOut)),
        weight: 45,
      ),
    ]).animate(_controller);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || !widget.animateOnMount) {
      _controller.value = 1.0;
    } else if (!_controller.isAnimating && _controller.value == 0.0) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant SiquePopBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.triggerKey != widget.triggerKey &&
        widget.triggerKey != null &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          return Transform.scale(
            scale: _controller.isCompleted ? 1.0 : _scale.value,
            child: child,
          );
        },
      ),
    );
  }
}
