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
    this.curve = AppMotion.stitchEaseOut,
    this.offsetY = 14.0,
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
  CurvedAnimation? _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  bool _hasPlayed = false;

  @override
  bool get wantKeepAlive => true;

  void _configureAnimations() {
    final clampedIndex = widget.index.clamp(0, 6);
    final delayMs = widget.interval.inMilliseconds * clampedIndex;
    final durMs = widget.duration.inMilliseconds.clamp(1, 5000);
    final totalMs = delayMs + durMs;
    final begin = (delayMs / totalMs).clamp(0.0, 0.99);

    _fadeAnimation?.dispose();
    _controller.duration = Duration(milliseconds: totalMs);
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, 1.0, curve: widget.curve),
    );
    _fadeAnimation = curved;
    _slideAnimation = Tween<Offset>(
      begin: Offset(0, widget.offsetY),
      end: Offset.zero,
    ).animate(curved);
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

  bool _wasTickerEnabled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _hasPlayed = true;
      _wasTickerEnabled = true;
      _controller.value = 1.0;
      return;
    }

    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    if (tickerEnabled && (!_hasPlayed || !_wasTickerEnabled)) {
      _hasPlayed = true;
      _controller.forward(from: 0.0);
    } else if (!tickerEnabled && _wasTickerEnabled) {
      // Keep settled cards visible during the 220ms tab exit fade; re-entry
      // restarts cleanly via `_controller.forward(from: 0.0)` above.
      _controller.stop();
    }
    _wasTickerEnabled = tickerEnabled;
  }

  @override
  void dispose() {
    _fadeAnimation?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }

    final fade = _fadeAnimation;
    if (fade == null) return widget.child;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          return Opacity(
            opacity: fade.value.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: _slideAnimation.value,
              child: child,
            ),
          );
        },
      ),
    );
  }
}
