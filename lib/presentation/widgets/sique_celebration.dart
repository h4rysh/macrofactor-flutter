import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Refined geometric micro-particle burst for Peak-End celebrations.
///
/// Honors [MediaQuery.disableAnimationsOf] by snapping to the completed state
/// without running the animation loop.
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
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
    } else if (!_controller.isAnimating && _controller.value == 0.0) {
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
    final sc = context.sc;
    final primary = widget.primaryColor ?? sc.success;
    final secondary = widget.secondaryColor ?? sc.activeBlue;

    return SizedBox(
      width: widget.size,
      height: widget.size,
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
    final opacity =
        progress < 0.7 ? 1.0 : (1.0 - ((progress - 0.7) / 0.3)).clamp(0.0, 1.0);

    for (var i = 0; i < particleCount; i++) {
      final angle = (2 * math.pi * i) / particleCount;
      final isEven = i.isEven;
      final distance =
          maxRadius * (0.35 + 0.65 * progress) * (isEven ? 1.0 : 0.78);
      final pos = Offset(
        center.dx + math.cos(angle) * distance,
        center.dy + math.sin(angle) * distance,
      );
      final color = (isEven ? primaryColor : secondaryColor)
          .withValues(alpha: opacity * 0.85);
      final dotRadius = (isEven ? 2.4 : 1.8) * (1.0 - progress * 0.35);

      canvas.drawCircle(pos, dotRadius.clamp(0.8, 3.0), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _SiqueSparkleBurstPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.particleCount != particleCount ||
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.secondaryColor != secondaryColor;
}

/// Calm, adherence-neutral end-of-day wrap summary card affirming daily
/// continuity with tabular metrics and subtle accent glow.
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
      boxShadow: [
        BoxShadow(
          color: sc.success.withValues(alpha: 0.08),
          blurRadius: 20,
          offset: const Offset(0, 6),
        ),
      ],
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: sc.success.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_rounded,
              color: sc.success,
              size: 20,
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
