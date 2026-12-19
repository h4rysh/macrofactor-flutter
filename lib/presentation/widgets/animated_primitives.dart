import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Silky-smooth numeric count-up / count-down odometer text.
/// Interpolates smoothly from the previous value to [value] on updates.
class AnimatedCountText extends StatefulWidget {
  const AnimatedCountText({
    super.key,
    required this.value,
    this.initialValue = 0.0,
    this.formatter,
    this.style,
    this.prefix = '',
    this.suffix = '',
    this.duration = AppMotion.countUp,
    this.curve = AppMotion.decelerated,
  });

  final double value;
  final double initialValue;
  final String Function(double)? formatter;
  final TextStyle? style;
  final String prefix;
  final String suffix;
  final Duration duration;
  final Curve curve;

  @override
  State<AnimatedCountText> createState() => _AnimatedCountTextState();
}

class _AnimatedCountTextState extends State<AnimatedCountText> {
  late double _fromValue;

  @override
  void initState() {
    super.initState();
    _fromValue = widget.initialValue;
  }

  @override
  void didUpdateWidget(covariant AnimatedCountText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _fromValue = oldWidget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = AppTypography.withTabularFigures(
      widget.style ?? DefaultTextStyle.of(context).style,
    );
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    if (disableAnimations) {
      final formatted = widget.formatter != null
          ? widget.formatter!(widget.value)
          : widget.value.round().toString();
      return Text(
        '${widget.prefix}$formatted${widget.suffix}',
        style: effectiveStyle,
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: _fromValue, end: widget.value),
      duration: widget.duration,
      curve: widget.curve,
      builder: (context, animatedValue, child) {
        final formatted = widget.formatter != null
            ? widget.formatter!(animatedValue)
            : animatedValue.round().toString();
        return Text(
          '${widget.prefix}$formatted${widget.suffix}',
          style: effectiveStyle,
        );
      },
    );
  }
}

/// GPU-composited linear macro progress bar with zero layout thrash and no glow.
class AnimatedMacroBar extends StatelessWidget {
  const AnimatedMacroBar({
    super.key,
    required this.ratio,
    required this.color,
    this.height = 6.0,
    this.backgroundColor,
    this.duration = AppMotion.barFill,
    this.curve = AppMotion.decelerated,
  });

  final double ratio;
  final Color color;
  final double height;
  final Color? backgroundColor;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    final effectiveBg = backgroundColor ?? context.sc.cardElevated;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final targetRatio = ratio.clamp(0.0, 1.0);
    final radius = BorderRadius.circular(height / 2);

    Widget buildBar(double fillRatio) {
      return Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: effectiveBg,
          borderRadius: radius,
        ),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: fillRatio.clamp(0.0, 1.0),
          heightFactor: 1.0,
          child: Container(
            decoration: BoxDecoration(
              color: color,
              borderRadius: radius,
            ),
          ),
        ),
      );
    }

    if (disableAnimations) {
      return buildBar(targetRatio);
    }

    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: targetRatio),
        duration: duration,
        curve: curve,
        builder: (context, animatedRatio, _) => buildBar(animatedRatio),
      ),
    );
  }
}
