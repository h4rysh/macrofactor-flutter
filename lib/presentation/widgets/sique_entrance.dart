import 'dart:async';
import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';

/// Snappy entrance animation for cards, list items, and modal reveals.
///
/// Features:
/// - Smooth fade and slide up with [Curves.easeOutCubic], capped at <= 200ms by default.
/// - Index-based delay stagger (default 30ms interval).
/// - Single-play guard and keep-alive so scrolling does not re-trigger jarring replays.
/// - Respects [MediaQuery.disableAnimationsOf] for accessibility.
class SiqueEntrance extends StatefulWidget {
  const SiqueEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.interval = const Duration(milliseconds: 30),
    this.duration = const Duration(milliseconds: 200),
    this.curve = AppMotion.decelerated,
    this.offsetY = 12.0,
  });

  final Widget child;
  final int index;
  final Duration interval;
  final Duration duration;
  final Curve curve;
  final double offsetY;

  @override
  State<SiqueEntrance> createState() => _SiqueEntranceState();
}

class _SiqueEntranceState extends State<SiqueEntrance>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  Timer? _delayTimer;
  bool _hasPlayed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: widget.curve,
    );

    _slideAnimation = Tween<Offset>(
      begin: Offset(0, widget.offsetY),
      end: Offset.zero,
    ).animate(_fadeAnimation);

    final delay = widget.interval * widget.index;
    if (delay == Duration.zero) {
      _hasPlayed = true;
      _controller.forward();
    } else {
      _delayTimer = Timer(delay, () {
        if (mounted && !_hasPlayed && !_controller.isCompleted) {
          _hasPlayed = true;
          _controller.forward();
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _delayTimer?.cancel();
      _hasPlayed = true;
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      return widget.child;
    }

    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        return Opacity(
          opacity: _fadeAnimation.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: _slideAnimation.value,
            child: child,
          ),
        );
      },
    );
  }
}
