import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Elastic obsidian pull-to-sync header overlay with Vitality Coral progress arc.
///
/// Supports both Android [ClampingScrollPhysics] (negative [OverscrollNotification])
/// and iOS/macOS [BouncingScrollPhysics] (negative `metrics.pixels` in
/// [ScrollUpdateNotification]). Ignores nested and horizontal scroll views.
class SiquePullToSync extends StatefulWidget {
  const SiquePullToSync({
    super.key,
    required this.onRefresh,
    required this.child,
    this.triggerDistance = 72.0,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final double triggerDistance;

  @override
  State<SiquePullToSync> createState() => _SiquePullToSyncState();
}

class _SiquePullToSyncState extends State<SiquePullToSync>
    with SingleTickerProviderStateMixin {
  static const double _capsuleHeight = 36.0;
  static const double _indicatorSize = 20.0;
  static const double _maxPullFactor = 1.6;
  static const double _topRevealOffset = 14.0;
  static const Duration _spinDuration = Duration(milliseconds: 900);

  late final AnimationController _spinController = AnimationController(
    vsync: this,
    duration: _spinDuration,
  );

  double _pullDistance = 0.0;
  bool _isDragging = false;
  bool _thresholdArmed = false;
  bool _isRefreshing = false;

  double get _maxPullDistance => widget.triggerDistance * _maxPullFactor;

  double get _progress => widget.triggerDistance <= 0
      ? 0.0
      : (_pullDistance / widget.triggerDistance).clamp(0.0, 1.0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) &&
        _spinController.isAnimating) {
      _spinController
        ..stop()
        ..reset();
    }
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  void _updatePullDistance(double nextDistance) {
    final clamped = nextDistance.clamp(0.0, _maxPullDistance);
    final nextArmed = clamped >= widget.triggerDistance;

    if (nextArmed && !_thresholdArmed) {
      AppHaptics.thresholdSnap();
      AppSounds.detent(rate: 1.15);
    }

    if ((clamped - _pullDistance).abs() < 0.01 &&
        nextArmed == _thresholdArmed) {
      return;
    }

    setState(() {
      _pullDistance = clamped;
      _thresholdArmed = nextArmed;
    });
  }

  Future<void> _triggerRefresh() async {
    if (_isRefreshing) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    setState(() {
      _isRefreshing = true;
      _isDragging = false;
      _thresholdArmed = false;
      _pullDistance = widget.triggerDistance;
    });

    if (!disableAnimations) {
      _spinController.repeat();
    }

    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        _spinController
          ..stop()
          ..reset();
        setState(() {
          _isRefreshing = false;
          _pullDistance = 0.0;
        });
      }
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical || notification.depth != 0) {
      return false;
    }
    if (_isRefreshing) {
      return false;
    }

    if (notification is ScrollStartNotification) {
      _isDragging = notification.dragDetails != null;
    } else if (notification is OverscrollNotification) {
      if (notification.dragDetails != null) {
        if (notification.overscroll < 0) {
          _isDragging = true;
          _updatePullDistance(_pullDistance - notification.overscroll);
        } else if (_pullDistance > 0) {
          _updatePullDistance(_pullDistance - notification.overscroll);
        }
      }
    } else if (notification is ScrollUpdateNotification) {
      final metrics = notification.metrics;
      final isActivelyDragging = notification.dragDetails != null;

      if (metrics.pixels < metrics.minScrollExtent) {
        if (isActivelyDragging) {
          _isDragging = true;
          _updatePullDistance(metrics.minScrollExtent - metrics.pixels);
        }
      } else if (isActivelyDragging && _pullDistance > 0) {
        final delta = notification.scrollDelta ?? 0.0;
        if (delta > 0) {
          _updatePullDistance(_pullDistance - delta);
        } else {
          _updatePullDistance(0.0);
        }
      }
    } else if (notification is ScrollEndNotification) {
      _isDragging = false;
      if (_thresholdArmed) {
        _triggerRefresh();
      } else if (_pullDistance > 0) {
        setState(() {
          _pullDistance = 0.0;
          _thresholdArmed = false;
        });
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final progress = _progress;
    final isVisible = _isRefreshing || progress > 0.0;
    final animDuration = (_isDragging || disableAnimations)
        ? Duration.zero
        : AppMotion.inlineSize;

    final topOffset = isVisible
        ? (progress * _topRevealOffset).clamp(0.0, _topRevealOffset)
        : -_capsuleHeight;
    final capsuleWidth = _isRefreshing
        ? _capsuleHeight
        : (_capsuleHeight * (0.65 + 0.35 * progress));
    final capsuleScale = isVisible
        ? (_isRefreshing ? 1.0 : (0.78 + 0.22 * progress))
        : (disableAnimations ? 1.0 : 0.72);
    final capsuleOpacity = isVisible
        ? (_isRefreshing ? 1.0 : (0.25 + 0.75 * progress).clamp(0.0, 1.0))
        : 0.0;

    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: Stack(
        children: [
          widget.child,
          AnimatedPositioned(
            duration: animDuration,
            curve: AppMotion.easeOut,
            top: topOffset,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: AnimatedOpacity(
                  duration: animDuration,
                  curve: AppMotion.easeOut,
                  opacity: capsuleOpacity,
                  child: AnimatedScale(
                    duration: animDuration,
                    curve: AppMotion.easeOut,
                    scale: capsuleScale,
                    child: AnimatedContainer(
                      duration: animDuration,
                      curve: AppMotion.easeOut,
                      height: _capsuleHeight,
                      width: capsuleWidth,
                      decoration: BoxDecoration(
                        color: sc.cardElevated,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        border: Border.all(
                          color: _thresholdArmed ? sc.accent : sc.cardBorder,
                          width: 1.0,
                        ),
                      ),
                      child: Center(
                        child: RepaintBoundary(
                          child: _buildIndicator(
                            sc: sc,
                            progress: progress,
                            disableAnimations: disableAnimations,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIndicator({
    required SiqueColors sc,
    required double progress,
    required bool disableAnimations,
  }) {
    final painter = _PullToSyncArcPainter(
      progress: _isRefreshing ? 0.75 : progress,
      trackColor: sc.cardBorder,
      accentColor: sc.accent,
    );

    final arc = SizedBox.square(
      dimension: _indicatorSize,
      child: CustomPaint(painter: painter),
    );

    if (_isRefreshing && !disableAnimations) {
      return RotationTransition(
        turns: _spinController,
        child: arc,
      );
    }

    return arc;
  }
}

class _PullToSyncArcPainter extends CustomPainter {
  const _PullToSyncArcPainter({
    required this.progress,
    required this.trackColor,
    required this.accentColor,
  });

  final double progress;
  final Color trackColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 2.25;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final clamped = progress.clamp(0.0, 1.0);
    if (clamped <= 0.0) return;

    final arcPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      clamped * math.pi * 2,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _PullToSyncArcPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.accentColor != accentColor;
  }
}
