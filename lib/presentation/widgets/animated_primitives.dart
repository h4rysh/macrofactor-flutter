import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Silky-smooth numeric count-up / count-down odometer text.
/// Interpolates smoothly from the previous value to [value] on updates.
class AnimatedCountText extends StatefulWidget {
  const AnimatedCountText({
    super.key,
    required this.value,
    this.initialValue,
    this.formatter,
    this.style,
    this.prefix = '',
    this.suffix = '',
    this.duration = AppMotion.normal,
    this.curve = AppMotion.easeOut,
  });

  final double value;
  final double? initialValue;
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
  late double _currentAnimatedValue;

  @override
  void initState() {
    super.initState();
    _fromValue = widget.initialValue ?? widget.value;
    _currentAnimatedValue = _fromValue;
  }

  @override
  void didUpdateWidget(covariant AnimatedCountText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _fromValue = _currentAnimatedValue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = AppTypography.withTabularFigures(
      widget.style ?? DefaultTextStyle.of(context).style,
    );
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    if (disableAnimations) {
      _currentAnimatedValue = widget.value;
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
        _currentAnimatedValue = animatedValue;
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
