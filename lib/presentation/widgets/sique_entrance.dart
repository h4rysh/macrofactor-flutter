import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';

/// Snappy entrance animation for cards, list items, and modal reveals.
///
/// Uses a single [AnimationController] + [Interval] (zero Dart [Timer]s),
/// clamps [index] to `0..6`, and gates playback on [TickerMode.of(context)]
/// so hidden tabs never expire invisibly or stall at `opacity: 0.0`.
class SiqueEntrance extends StatefulWidget {
  const SiqueEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.interval = AppMotion.cardStagger,
    this.duration = AppMotion.cardReveal,
    this.curve = AppMotion.easeOut,
    this.offsetY = 24.0,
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
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  CurvedAnimation? _fadeAnimation;
  CurvedAnimation? _slideAnimationCurve;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _scaleAnimation;
  DateTime? _lastPlayedAt;
  bool _wasTickerEnabled = false;

  void _configureAnimations() {
    final clampedIndex = widget.index.clamp(0, 6);
    final delayMs = widget.interval.inMilliseconds * clampedIndex;
    final durMs = widget.duration.inMilliseconds.clamp(1, 5000);
    final totalMs = delayMs + durMs;
    final begin = (delayMs / totalMs).clamp(0.0, 0.99);

    _fadeAnimation?.dispose();
    _slideAnimationCurve?.dispose();
    _controller.duration = Duration(milliseconds: totalMs);
    final fadeCurved = CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, 1.0, curve: AppMotion.easeOut),
    );
    final CurvedAnimation? ownSlideCurved = widget.curve == AppMotion.easeOut
        ? null
        : CurvedAnimation(
            parent: _controller,
            curve: Interval(begin, 1.0, curve: widget.curve),
          );
    _fadeAnimation = fadeCurved;
    _slideAnimationCurve = ownSlideCurved;
    _slideAnimation = Tween<Offset>(
      begin: Offset(0, widget.offsetY),
      end: Offset.zero,
    ).animate(ownSlideCurved ?? fadeCurved);
    _scaleAnimation = Tween<double>(
      begin: 0.965,
      end: 1.0,
    ).animate(fadeCurved);
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    _configureAnimations();
  }

  @override
  void didUpdateWidget(covariant SiqueEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index ||
        oldWidget.interval != widget.interval ||
        oldWidget.duration != widget.duration ||
        oldWidget.curve != widget.curve ||
        oldWidget.offsetY != widget.offsetY) {
      _configureAnimations();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      _wasTickerEnabled = true;
      return;
    }

    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    final becameVisible = tickerEnabled && !_wasTickerEnabled;
    _wasTickerEnabled = tickerEnabled;

    if (becameVisible) {
      final now = DateTime.now();
      final last = _lastPlayedAt;
      final canReplay =
          last == null || now.difference(last) >= AppMotion.replayCooldown;
      if (canReplay) {
        _lastPlayedAt = now;
        _controller.forward(from: 0.0);
      } else {
        _controller.value = 1.0;
      }
    }
  }

  @override
  void dispose() {
    _fadeAnimation?.dispose();
    _slideAnimationCurve?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }

    final fade = _fadeAnimation;
    if (fade == null) return widget.child;

    return RepaintBoundary(
      child: FadeTransition(
        opacity: fade,
        child: AnimatedBuilder(
          animation: _controller,
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: widget.child,
          ),
          builder: (context, child) {
            return Transform.translate(
              offset: _slideAnimation.value,
              child: child,
            );
          },
        ),
      ),
    );
  }
}
