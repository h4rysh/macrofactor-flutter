import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Refined 3-layer geometric micro-particle burst for Peak-End celebrations:
/// radiating crisp ticks/dashes + rotated 4-point diamond stars + trailing
/// micro-dots with gravity deceleration.
///
/// Honors [MediaQuery.disableAnimationsOf] by returning [SizedBox.shrink].
class SiqueSparkleBurst extends StatefulWidget {
  const SiqueSparkleBurst({
    super.key,
    this.size = 72,
    this.duration = const Duration(milliseconds: 850),
    this.particleCount = 12,
    this.primaryColor,
    this.secondaryColor,
  });

  final double size;
  final Duration duration;
  final int particleCount;
  final Color? primaryColor;
  final Color? secondaryColor;

  @override
  State<SiqueSparkleBurst> createState() => _SiqueSparkleBurstState();
}

class _SiqueSparkleBurstState extends State<SiqueSparkleBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
  }

  @override
  void didUpdateWidget(covariant SiqueSparkleBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
    } else if (TickerMode.valuesOf(context).enabled &&
        !_controller.isAnimating &&
        _controller.value == 0.0) {
      _controller.forward();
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
      return const SizedBox.shrink();
    }
    final sc = context.sc;
    final primary = widget.primaryColor ?? sc.success;
    final secondary = widget.secondaryColor ?? sc.activeBlue;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _SiqueSparkleBurstPainter(
                progress: Curves.easeOutCubic.transform(_controller.value),
                particleCount: widget.particleCount,
                primaryColor: primary,
                secondaryColor: secondary,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SiqueSparkleBurstPainter extends CustomPainter {
  const _SiqueSparkleBurstPainter({
    required this.progress,
    required this.particleCount,
    required this.primaryColor,
    required this.secondaryColor,
  });

  final double progress;
  final int particleCount;
  final Color primaryColor;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.shortestSide * 0.46;
    final opacity = progress < 0.65
        ? 1.0
        : (1.0 - ((progress - 0.65) / 0.35)).clamp(0.0, 1.0);
    final gravityY = progress * progress * (size.shortestSide * 0.07);

    for (var i = 0; i < particleCount; i++) {
      final angle = (2 * math.pi * i) / particleCount - math.pi / 2;
      final layer = i % 3;
      final color = (i.isEven ? primaryColor : secondaryColor)
          .withValues(alpha: opacity * (layer == 0 ? 0.9 : 0.78));

      final cosA = math.cos(angle);
      final sinA = math.sin(angle);

      if (layer == 0) {
        // Layer 1: Radiating crisp tick/dash
        final innerDist = maxRadius * (0.30 + 0.56 * progress);
        final outerDist =
            innerDist + (maxRadius * 0.14 * (1.0 - progress * 0.5));
        final p1 = Offset(
          center.dx + cosA * innerDist,
          center.dy + sinA * innerDist + gravityY * 0.6,
        );
        final p2 = Offset(
          center.dx + cosA * outerDist,
          center.dy + sinA * outerDist + gravityY * 0.6,
        );
        final dashPaint = Paint()
          ..color = color
          ..strokeWidth = 2.0 * (1.0 - progress * 0.35)
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(p1, p2, dashPaint);
      } else if (layer == 1) {
        // Layer 2: Rotated 4-point diamond star
        final dist = maxRadius * (0.34 + 0.62 * progress);
        final pos = Offset(
          center.dx + cosA * dist,
          center.dy + sinA * dist + gravityY,
        );
        final r = 3.2 * (1.0 - progress * 0.32);
        final rot = progress * math.pi * 0.5;
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(rot);
        final path = Path()
          ..moveTo(0, -r)
          ..lineTo(r * 0.36, -r * 0.36)
          ..lineTo(r, 0)
          ..lineTo(r * 0.36, r * 0.36)
          ..lineTo(0, r)
          ..lineTo(-r * 0.36, r * 0.36)
          ..lineTo(-r, 0)
          ..lineTo(-r * 0.36, -r * 0.36)
          ..close();
        canvas.drawPath(path, Paint()..color = color);
        canvas.restore();
      } else {
        // Layer 3: Trailing micro-dot
        final dist = maxRadius * (0.24 + 0.52 * progress);
        final pos = Offset(
          center.dx + cosA * dist,
          center.dy + sinA * dist + gravityY * 1.15,
        );
        final dotRadius = (2.2 * (1.0 - progress * 0.4)).clamp(0.7, 2.6);
        canvas.drawCircle(pos, dotRadius, Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SiqueSparkleBurstPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.particleCount != particleCount ||
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.secondaryColor != secondaryColor;
}

/// Vector checkmark with circular ring pop (`0.78 -> 1.06 -> 1.0`) and
/// stroke-draw animation via `PathMetric.extractPath`.
class SiqueAnimatedCheckmark extends StatefulWidget {
  const SiqueAnimatedCheckmark({
    super.key,
    this.size = 24,
    this.color,
    this.strokeWidth = 2.2,
    this.duration = AppMotion.checkmarkDraw,
  });

  final double size;
  final Color? color;
  final double strokeWidth;
  final Duration duration;

  @override
  State<SiqueAnimatedCheckmark> createState() => _SiqueAnimatedCheckmarkState();
}

class _SiqueAnimatedCheckmarkState extends State<SiqueAnimatedCheckmark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
    } else if (TickerMode.valuesOf(context).enabled &&
        !_controller.isAnimating &&
        _controller.value == 0.0) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant SiqueAnimatedCheckmark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.sc.success;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: CustomPaint(
          painter: _AnimatedCheckmarkPainter(
            progress: 1.0,
            color: color,
            strokeWidth: widget.strokeWidth,
          ),
        ),
      );
    }

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            final scaleT = AppMotion.expressiveOvershoot.transform(
              (t / 0.65).clamp(0.0, 1.0),
            );
            final scale = 0.78 + (1.0 - 0.78) * scaleT;
            return Transform.scale(
              scale: scale,
              child: CustomPaint(
                painter: _AnimatedCheckmarkPainter(
                  progress: AppMotion.stitchEaseOut.transform(t),
                  color: color,
                  strokeWidth: widget.strokeWidth,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AnimatedCheckmarkPainter extends CustomPainter {
  const _AnimatedCheckmarkPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  });

  final double progress;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.22, h * 0.52)
      ..lineTo(w * 0.42, h * 0.72)
      ..lineTo(w * 0.78, h * 0.30);

    final metrics = path.computeMetrics();
    final extracted = Path();
    for (final metric in metrics) {
      final length = metric.length * progress.clamp(0.0, 1.0);
      if (length > 0) {
        extracted.addPath(metric.extractPath(0, length), Offset.zero);
      }
    }

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(extracted, paint);
  }

  @override
  bool shouldRepaint(covariant _AnimatedCheckmarkPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// Non-blocking celebratory pill overlay shown above the bottom dock when a
/// food item or staged plate is logged.
///
/// Immediately no-ops under reduced motion, inside widget tests, or when no
/// [Overlay] is available.
void showSiqueLogCelebration(BuildContext context, {String? label}) {
  if (MediaQuery.disableAnimationsOf(context)) return;
  if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (overlayContext) => _SiqueLogCelebrationOverlay(
      label: label ?? 'Logged',
      onComplete: () {
        if (entry.mounted) {
          entry.remove();
        }
        entry.dispose();
      },
    ),
  );
  overlay.insert(entry);
}

class _SiqueLogCelebrationOverlay extends StatefulWidget {
  const _SiqueLogCelebrationOverlay({
    required this.label,
    required this.onComplete,
  });

  final String label;
  final VoidCallback onComplete;

  @override
  State<_SiqueLogCelebrationOverlay> createState() =>
      _SiqueLogCelebrationOverlayState();
}

class _SiqueLogCelebrationOverlayState
    extends State<_SiqueLogCelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onComplete();
        }
      });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 164,
      child: IgnorePointer(
        child: Center(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final v = _controller.value;
                final enterT = (v / 0.30).clamp(0.0, 1.0);
                final exitT = ((v - 0.72) / 0.28).clamp(0.0, 1.0);
                final easedEnter =
                    AppMotion.expressiveOvershoot.transform(enterT);
                final translateY = 18.0 * (1.0 - easedEnter) - (8.0 * exitT);
                final scale = (0.85 + 0.15 * easedEnter) * (1.0 - 0.08 * exitT);
                final opacity = (enterT * (1.0 - exitT)).clamp(0.0, 1.0);

                return Opacity(
                  opacity: opacity,
                  child: Transform.translate(
                    offset: Offset(0, translateY),
                    child: Transform.scale(
                      scale: scale,
                      child: child,
                    ),
                  ),
                );
              },
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  SiqueSparkleBurst(
                    size: 92,
                    duration: const Duration(milliseconds: 600),
                    particleCount: 12,
                    primaryColor: sc.success,
                    secondaryColor: sc.accent,
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: sc.cardElevated,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: sc.success.withValues(alpha: 0.4),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: sc.cardShadow,
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SiqueAnimatedCheckmark(
                          size: 18,
                          color: sc.success,
                          strokeWidth: 2.3,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          widget.label,
                          style: AppTypography.labelMedium.copyWith(
                            color: sc.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Calm, adherence-neutral end-of-day wrap summary card affirming daily
/// continuity with tabular metrics and an animated checkmark draw.
class SiqueEndOfDayWrapCard extends StatelessWidget {
  const SiqueEndOfDayWrapCard({
    super.key,
    required this.consumedCalories,
    required this.targetCalories,
    required this.consumedProtein,
    required this.targetProtein,
  });

  final double consumedCalories;
  final double targetCalories;
  final double consumedProtein;
  final double targetProtein;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final calPct = targetCalories > 0
        ? ((consumedCalories / targetCalories) * 100).round()
        : 0;
    final proPct = targetProtein > 0
        ? ((consumedProtein / targetProtein) * 100).round()
        : 0;

    return SiqueTonalCard(
      borderColor: sc.success.withValues(alpha: 0.28),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: sc.success.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: SiqueAnimatedCheckmark(
              color: sc.success,
              size: 20,
              strokeWidth: 2.3,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Day logged with consistency',
                  style: AppTypography.titleSmall.copyWith(
                    fontWeight: FontWeight.w700,
                    color: sc.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${consumedCalories.round()} kcal ($calPct%) · ${consumedProtein.round()}g protein ($proPct%)',
                  style: AppTypography.bodySmall.copyWith(
                    color: sc.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bounded geometric confetti burst for rare Peak-End milestones (3/3 weekly
/// challenges, goal-weight reached). Uses a single 1100ms animation with zero
/// repeating loops and returns [SizedBox.shrink] under reduced motion.
class SiqueCelebrationConfetti extends StatefulWidget {
  const SiqueCelebrationConfetti({
    super.key,
    this.width = 220,
    this.height = 140,
    this.particleCount = 24,
    this.duration = const Duration(milliseconds: 1100),
  });

  final double width;
  final double height;
  final int particleCount;
  final Duration duration;

  @override
  State<SiqueCelebrationConfetti> createState() =>
      _SiqueCelebrationConfettiState();
}

class _SiqueCelebrationConfettiState extends State<SiqueCelebrationConfetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
  }

  @override
  void didUpdateWidget(covariant SiqueCelebrationConfetti oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
    } else if (TickerMode.valuesOf(context).enabled &&
        !_controller.isAnimating &&
        _controller.value == 0.0) {
      _controller.forward();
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
      return const SizedBox.shrink();
    }
    final sc = context.sc;
    final palette = <Color>[
      sc.accent,
      sc.accentStrong,
      sc.success,
      sc.textPrimary.withValues(alpha: 0.85),
    ];

    return IgnorePointer(
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return CustomPaint(
                painter: _ConfettiPainter(
                  progress: _controller.value,
                  particleCount: widget.particleCount,
                  palette: palette,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({
    required this.progress,
    required this.particleCount,
    required this.palette,
  });

  final double progress;
  final int particleCount;
  final List<Color> palette;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 || progress >= 1.0) return;
    final t = Curves.easeOutCubic.transform(progress);
    final fade = (1.0 - math.pow(progress, 2.2)).clamp(0.0, 1.0).toDouble();
    final origin = Offset(size.width / 2, size.height * 0.42);

    for (var i = 0; i < particleCount; i++) {
      final seed = (i + 1) * 1.6180339;
      final frac = i / particleCount;
      final angle =
          -math.pi * 0.92 + frac * math.pi * 0.84 + math.sin(seed) * 0.14;
      final speed = 0.55 + (seed % 0.55);
      final maxDist = math.min(size.width, size.height) * 0.88 * speed;
      final x = origin.dx + math.cos(angle) * maxDist * t;
      final gravity = 34.0 * progress * progress;
      final y = origin.dy + math.sin(angle) * maxDist * t + gravity;
      final color = palette[i % palette.length].withValues(alpha: fade * 0.92);
      final paint = Paint()..color = color;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(seed + progress * 4.5 * (i.isEven ? 1 : -1));
      if (i % 3 == 0) {
        canvas.drawCircle(Offset.zero, 2.6, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4.0, -1.8, 8.0, 3.6),
            const Radius.circular(1.2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) =>
      old.progress != progress || old.particleCount != particleCount;
}
