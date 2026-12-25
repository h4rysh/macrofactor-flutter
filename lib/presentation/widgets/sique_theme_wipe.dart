import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';

/// Hosts a [RepaintBoundary] snapshot reveal when toggling Light ↔ Dark mode.
///
/// Captures the previous theme frame before switching, then reveals the new
/// theme with a circular `ClipPath` expanding from the toggle's tap position
/// over `420ms`. Falls back instantaneously when reduced motion is enabled or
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
        _disposeSnapshot();
      }
    });
  }

  void _disposeSnapshot() {
    final img = _snapshot;
    if (img != null) {
      _snapshot = null;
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

  /// Triggers a circular theme wipe from [origin] (global coordinates).
  /// Uses [AppMotion.replayCooldown] (800ms) so deliberate toggles always
  /// animate while rapid repeated taps swap immediately without frame lag.
  Future<void> triggerWipe({
    required Offset? origin,
    required VoidCallback onSwitchTheme,
  }) async {
    final watch = _cooldownWatch;
    final inCooldown =
        watch != null && watch.elapsed < AppMotion.replayCooldown;
    if (_isReducedMotion ||
        _isTestBinding ||
        _isCapturing ||
        _snapshot != null ||
        inCooldown) {
      onSwitchTheme();
      return;
    }

    final renderObject = _boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary || !renderObject.hasSize) {
      onSwitchTheme();
      return;
    }

    _isCapturing = true;
    var switched = false;
    try {
      final view = View.of(context);
      final dpr = view.devicePixelRatio.clamp(1.0, 2.0);
      final captured = await renderObject.toImage(pixelRatio: dpr);
      if (!mounted) {
        captured.dispose();
        return;
      }

      final localOrigin =
          origin != null ? renderObject.globalToLocal(origin) : null;
      setState(() {
        _snapshot = captured;
        _origin = localOrigin;
      });

      switched = true;
      onSwitchTheme();
      await _controller.forward(from: 0.0);
    } catch (_) {
      if (!switched) {
        onSwitchTheme();
      }
      _disposeSnapshot();
    } finally {
      _isCapturing = false;
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    _controller.dispose();
    _snapshot?.dispose();
    _snapshot = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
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
            child: AnimatedBuilder(
              animation: _progress,
              builder: (context, child) {
                return ClipPath(
                  clipper: _CircularRevealCutoutClipper(
                    origin: _origin,
                    progress: _progress.value,
                  ),
                  child: child,
                );
              },
              child: RawImage(
                image: snapshot,
                fit: BoxFit.cover,
              ),
            ),
          ),
      ],
    );
  }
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
    final maxRadius = math.max(
      math.max(
        (center - Offset.zero).distance,
        (center - Offset(size.width, 0)).distance,
      ),
      math.max(
        (center - Offset(0, size.height)).distance,
        (center - Offset(size.width, size.height)).distance,
      ),
    );
    final currentRadius = maxRadius * progress;
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(Rect.fromCircle(center: center, radius: currentRadius));
  }

  @override
  bool shouldReclip(_CircularRevealCutoutClipper oldClipper) =>
      oldClipper.progress != progress || oldClipper.origin != origin;
}
