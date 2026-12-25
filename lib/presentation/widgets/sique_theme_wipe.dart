import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';

/// Hosts a [RepaintBoundary] snapshot reveal when toggling Light ↔ Dark mode
/// or committing milestone rituals (onboarding finish, weekly check-in).
///
/// Captures the previous frame before committing state, then reveals the new
/// frame with a circular `ClipPath` expanding from [origin]. Optionally paints
/// a crisp `1.8dp` anti-aliased perimeter ring that fades cleanly near
/// completion. Falls back instantaneously when reduced motion is enabled or
/// when running inside headless widget tests.
class SiqueThemeWipeHost extends StatefulWidget {
  const SiqueThemeWipeHost({
    super.key,
    required this.child,
  });

  final Widget child;

  static SiqueThemeWipeHostState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<SiqueThemeWipeHostState>();

  @override
  State<SiqueThemeWipeHost> createState() => SiqueThemeWipeHostState();
}

class SiqueThemeWipeHostState extends State<SiqueThemeWipeHost>
    with SingleTickerProviderStateMixin {
  final GlobalKey _boundaryKey = GlobalKey();
  late final AnimationController _controller;
  late final CurvedAnimation _progress;

  ui.Image? _snapshot;
  Offset? _origin;
  Color? _edgeTintColor;
  VoidCallback? _pendingOnComplete;
  bool _isCapturing = false;
  Stopwatch? _cooldownWatch;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubic,
    );
    _controller.addStatusListener((status) {
      // ONLY dispose on `completed` — calling `forward(from: 0.0)` from 1.0
      // transiently triggers `dismissed` on frame 0 and would kill the wipe!
      if (status == AnimationStatus.completed) {
        _cooldownWatch = Stopwatch()..start();
        final onComplete = _pendingOnComplete;
        _pendingOnComplete = null;
        _disposeSnapshot();
        onComplete?.call();
      }
    });
  }

  void _disposeSnapshot() {
    final img = _snapshot;
    if (img != null) {
      _snapshot = null;
      _edgeTintColor = null;
      img.dispose();
      if (mounted) {
        setState(() {});
      }
    }
  }

  bool get _isReducedMotion {
    final media = MediaQuery.maybeDisableAnimationsOf(context);
    if (media != null) return media;
    return WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations;
  }

  bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  /// Triggers a circular reveal from [origin] (global coordinates).
  /// Uses [AppMotion.replayCooldown] (800ms) so deliberate rituals always
  /// animate while rapid repeated taps commit immediately without frame lag.
  Future<void> triggerReveal({
    required Offset? origin,
    required VoidCallback onCommit,
    VoidCallback? onComplete,
    Color? edgeTintColor,
    Duration duration = const Duration(milliseconds: 460),
  }) async {
    if (_isCapturing) {
      return;
    }

    final watch = _cooldownWatch;
    final inCooldown =
        watch != null && watch.elapsed < AppMotion.replayCooldown;
    if (_isReducedMotion || _isTestBinding || _snapshot != null || inCooldown) {
      onCommit();
      onComplete?.call();
      return;
    }

    final renderObject = _boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary || !renderObject.hasSize) {
      onCommit();
      onComplete?.call();
      return;
    }

    _isCapturing = true;
    var completed = false;
    void fireComplete() {
      if (completed) return;
      completed = true;
      _pendingOnComplete = null;
      onComplete?.call();
    }

    ui.Image? captured;
    try {
      final view = View.of(context);
      final dpr = view.devicePixelRatio.clamp(1.0, 2.0);
      captured = await renderObject.toImage(pixelRatio: dpr);
    } catch (_) {
      _isCapturing = false;
      onCommit();
      fireComplete();
      return;
    }

    if (!mounted) {
      captured.dispose();
      _isCapturing = false;
      return;
    }

    final localOrigin =
        origin != null ? renderObject.globalToLocal(origin) : null;
    _controller.duration = duration;
    _pendingOnComplete = fireComplete;
    setState(() {
      _snapshot = captured;
      _origin = localOrigin;
      _edgeTintColor = edgeTintColor;
    });

    try {
      onCommit();
    } catch (_) {
      _pendingOnComplete = null;
      _disposeSnapshot();
      _isCapturing = false;
      rethrow;
    }

    try {
      await _controller.forward(from: 0.0);
    } catch (_) {
      _disposeSnapshot();
      fireComplete();
    } finally {
      _isCapturing = false;
    }
  }

  /// Triggers a circular theme wipe from [origin] (global coordinates).
  /// Kept backward-compatible by delegating to [triggerReveal].
  Future<void> triggerWipe({
    required Offset? origin,
    required VoidCallback onSwitchTheme,
  }) {
    return triggerReveal(
      origin: origin,
      onCommit: onSwitchTheme,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _pendingOnComplete = null;
    _progress.dispose();
    _controller.dispose();
    _snapshot?.dispose();
    _snapshot = null;
    _edgeTintColor = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final edgeTintColor = _edgeTintColor;
    return Stack(
      fit: StackFit.expand,
      textDirection: TextDirection.ltr,
      alignment: Alignment.topLeft,
      children: [
        RepaintBoundary(
          key: _boundaryKey,
          child: widget.child,
        ),
        if (snapshot != null)
          IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _progress,
                builder: (context, child) {
                  return Stack(
                    fit: StackFit.expand,
                    textDirection: TextDirection.ltr,
                    alignment: Alignment.topLeft,
                    children: [
                      ClipPath(
                        clipper: _CircularRevealCutoutClipper(
                          origin: _origin,
                          progress: _progress.value,
                        ),
                        child: child,
                      ),
                      if (edgeTintColor != null)
                        CustomPaint(
                          painter: _CircularRevealRingPainter(
                            origin: _origin,
                            progress: _progress.value,
                            color: edgeTintColor,
                          ),
                        ),
                    ],
                  );
                },
                child: RawImage(
                  image: snapshot,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

double _computeMaxRadius(Size size, Offset center) {
  return math.max(
    math.max(
      (center - Offset.zero).distance,
      (center - Offset(size.width, 0)).distance,
    ),
    math.max(
      (center - Offset(0, size.height)).distance,
      (center - Offset(size.width, size.height)).distance,
    ),
  );
}

class _CircularRevealCutoutClipper extends CustomClipper<Path> {
  const _CircularRevealCutoutClipper({
    required this.origin,
    required this.progress,
  });

  final Offset? origin;
  final double progress;

  @override
  Path getClip(Size size) {
    final center = origin ?? Offset(size.width / 2, size.height / 2);
    final currentRadius = _computeMaxRadius(size, center) * progress;
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(Rect.fromCircle(center: center, radius: currentRadius));
  }

  @override
  bool shouldReclip(_CircularRevealCutoutClipper oldClipper) =>
      oldClipper.progress != progress || oldClipper.origin != origin;
}

class _CircularRevealRingPainter extends CustomPainter {
  const _CircularRevealRingPainter({
    required this.origin,
    required this.progress,
    required this.color,
  });

  final Offset? origin;
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = origin ?? Offset(size.width / 2, size.height / 2);
    final currentRadius = _computeMaxRadius(size, center) * progress;
    if (currentRadius <= 0) return;

    final fadeOut = (1.0 - ((progress - 0.70) / 0.30)).clamp(0.0, 1.0);
    final alpha = 0.85 * fadeOut;
    if (alpha <= 0) return;

    final paint = Paint()
      ..color = color.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..isAntiAlias = true;

    canvas.drawCircle(center, currentRadius, paint);
  }

  @override
  bool shouldRepaint(_CircularRevealRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.origin != origin ||
      oldDelegate.color != color;
}
