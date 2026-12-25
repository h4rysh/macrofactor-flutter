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
    this.replayOnVisit = false,
  });

  final double value;
  final double? initialValue;
  final String Function(double)? formatter;
  final TextStyle? style;
  final String prefix;
  final String suffix;
  final Duration duration;
  final Curve curve;
  final bool replayOnVisit;

  @override
  State<AnimatedCountText> createState() => _AnimatedCountTextState();
}

class _AnimatedCountTextState extends State<AnimatedCountText> {
  late double _fromValue;
  late double _currentAnimatedValue;
  DateTime? _lastVisitReplayAt;
  bool _wasTickerEnabled = false;
  int _replayToken = 0;

  @override
  void initState() {
    super.initState();
    _fromValue = widget.initialValue ?? widget.value;
    _currentAnimatedValue = _fromValue;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.replayOnVisit || MediaQuery.disableAnimationsOf(context)) {
      _wasTickerEnabled = true;
      return;
    }
    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    final becameVisible = tickerEnabled && !_wasTickerEnabled;
    _wasTickerEnabled = tickerEnabled;
    if (becameVisible && widget.value != 0) {
      final now = DateTime.now();
      final last = _lastVisitReplayAt;
      if (last != null && now.difference(last) >= AppMotion.replayCooldown) {
        _fromValue = widget.value.abs() > 10 ? widget.value * 0.85 : 0.0;
        _replayToken++;
        _lastVisitReplayAt = now;
      } else {
        _lastVisitReplayAt ??= now;
      }
    }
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
      key: ValueKey(_replayToken),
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
