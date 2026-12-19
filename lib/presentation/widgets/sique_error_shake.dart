import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Damped sinusoidal horizontal error shake (`±8px`, 3 cycles, `360ms`).
///
/// Increment [shakeTrigger] to replay the shake. Honors
/// [MediaQuery.disableAnimationsOf] by skipping translation completely.
class SiqueErrorShake extends StatefulWidget {
  const SiqueErrorShake({
    super.key,
    required this.shakeTrigger,
    required this.child,
    this.amplitude = 8.0,
    this.cycles = 3,
    this.duration = const Duration(milliseconds: 360),
  });

  final int shakeTrigger;
  final Widget child;
  final double amplitude;
  final int cycles;
  final Duration duration;

  @override
  State<SiqueErrorShake> createState() => _SiqueErrorShakeState();
}

class _SiqueErrorShakeState extends State<SiqueErrorShake>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didUpdateWidget(covariant SiqueErrorShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.shakeTrigger != widget.shakeTrigger &&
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
          final t = _controller.value;
          final dx = _controller.isAnimating
              ? math.sin(t * math.pi * 2 * widget.cycles) *
                  (1.0 - t) *
                  widget.amplitude
              : 0.0;
          return Transform.translate(
            offset: Offset(dx, 0.0),
            child: child,
          );
        },
      ),
    );
  }
}
