import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/models/food_models.dart';
import '../../domain/models/user_profile.dart';
import '../theme/app_theme.dart';
import 'animated_primitives.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Radial Calorie & Macro Gauge with Apple Liquid Glass aesthetic,
/// animated radial sweep, smooth numeric odometers, and adherence-neutral feedback.
class MacroGaugeRing extends StatelessWidget {
  const MacroGaugeRing({
    super.key,
    required this.consumed,
    required this.targets,
    this.onTap,
  });

  final NutritionalValues consumed;
  final MacroTarget targets;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final mc = context.macroColors;
    final calorieRatio = targets.calories > 0
        ? (consumed.calories / targets.calories).clamp(0.0, 1.5)
        : 0.0;
    final remainingCalories = (targets.calories - consumed.calories).round();
    final isTargetAchieved =
        remainingCalories.abs() <= 50 && targets.calories > 0;

    final semanticsLabel =
        'Daily Nutrition Gauge. Consumed: ${consumed.calories.round()} of ${targets.calories.round()} kcal. '
        'Protein: ${consumed.protein.round()}g of ${targets.proteinGrams.round()}g. '
        'Carbs: ${consumed.carbs.round()}g of ${targets.carbsGrams.round()}g. '
        'Fat: ${consumed.fat.round()}g of ${targets.fatGrams.round()}g.';

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final sweepDuration =
        disableAnimations ? Duration.zero : const Duration(milliseconds: 450);

    return Semantics(
      label: semanticsLabel,
      container: true,
      child: SiqueTonalCard(
        onTap: onTap,
        padding: const EdgeInsets.all(20.0),
        borderRadius: BorderRadius.circular(22.0),
        backgroundColor: sc.cardSurface,
        child: Column(
          children: [
            // Circular Ring Gauge with animated sweep & count-up odometer
            SizedBox(
              height: 184,
              width: 184,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (isTargetAchieved ||
                      (targets.proteinGrams > 0 &&
                          consumed.protein >= targets.proteinGrams))
                    Container(
                      width: 156,
                      height: 156,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: mc.calories.withValues(alpha: 0.14),
                            blurRadius: 28,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0.0, end: calorieRatio),
                    duration: sweepDuration,
                    curve: Curves.easeOutCubic,
                    builder: (context, animatedRatio, child) {
                      return Semantics(
                        value:
                            '${consumed.calories.round()} of ${targets.calories.round()} kcal consumed, ${remainingCalories >= 0 ? "$remainingCalories left" : "${remainingCalories.abs()} over"}',
                        child: CustomPaint(
                          size: const Size(184, 184),
                          painter: _AnimatedRingPainter(
                            progress: animatedRatio,
                            trackColor: sc.cardBorder.withValues(alpha: 0.7),
                            progressColor: mc.calories,
                            overflowColor: sc.calmOverBudget,
                          ),
                        ),
                      );
                    },
                  ),
                  Tooltip(
                    message:
                        'Sique targets are ranges, not strict limits. Fuel your body without judgment.',
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedCountText(
                              value: consumed.calories,
                              style: AppTypography.numericDisplay.copyWith(
                                fontSize: 36,
                                fontWeight: FontWeight.w900,
                                color: sc.textPrimary,
                                letterSpacing: -1.0,
                              ),
                            ),
                            Text(
                              'Calories consumed',
                              style: AppTypography.labelSmall.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: sc.textSecondary,
                                letterSpacing: 0.1,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: sc.surface,
                                borderRadius: AppRadii.mdBorderRadius,
                                border: Border.all(
                                  color: isTargetAchieved
                                      ? sc.calmOverBudget.withValues(alpha: 0.8)
                                      : sc.cardBorder.withValues(alpha: 0.8),
                                  width: isTargetAchieved ? 1.4 : 0.8,
                                ),
                                boxShadow: isTargetAchieved
                                    ? [
                                        BoxShadow(
                                          color: sc.calmOverBudget
                                              .withValues(alpha: 0.25),
                                          blurRadius: 10,
                                          spreadRadius: 1,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Text(
                                remainingCalories >= 0
                                    ? '$remainingCalories left'
                                    : '+${remainingCalories.abs()} kcal · Adapts automatically',
                                style: AppTypography.numericSmall.copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: remainingCalories >= 0
                                      ? sc.caloriesSecondary
                                      : sc.calmOverBudget,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            // Macro Bars: Protein, Fat, Carbs with animated fill and glowing caps
            Row(
              children: [
                Expanded(
                  child: _AnimatedMacroProgressItem(
                    label: 'PROTEIN',
                    consumedGrams: consumed.protein,
                    targetGrams: targets.proteinGrams,
                    color: mc.protein,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _AnimatedMacroProgressItem(
                    label: 'FAT',
                    consumedGrams: consumed.fat,
                    targetGrams: targets.fatGrams,
                    color: mc.fat,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _AnimatedMacroProgressItem(
                    label: 'CARBS',
                    consumedGrams: consumed.carbs,
                    targetGrams: targets.carbsGrams,
                    color: mc.carbs,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedMacroProgressItem extends StatelessWidget {
  const _AnimatedMacroProgressItem({
    required this.label,
    required this.consumedGrams,
    required this.targetGrams,
    required this.color,
  });

  final String label;
  final double consumedGrams;
  final double targetGrams;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final ratio =
        targetGrams > 0 ? (consumedGrams / targetGrams).clamp(0.0, 1.0) : 0.0;

    return Semantics(
      label:
          '$label: ${consumedGrams.round()} grams of ${targetGrams.round()} grams target, ${(ratio * 100).round()}%',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  label,
                  style: AppTypography.labelMedium.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: color,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(width: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedCountText(
                      value: consumedGrams,
                      style: AppTypography.numericCaption.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: sc.textSecondary,
                      ),
                    ),
                    Text(
                      '/${targetGrams.round()}g',
                      style: AppTypography.numericCaption.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: sc.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          AnimatedMacroBar(
            ratio: ratio,
            color: color,
            backgroundColor: sc.cardElevated,
            height: 6.5,
          ),
        ],
      ),
    );
  }
}

class _AnimatedRingPainter extends CustomPainter {
  const _AnimatedRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
    required this.overflowColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;
  final Color overflowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 18) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;

    final progressPaint = Paint()
      ..shader = SweepGradient(
        startAngle: -math.pi * 1.25,
        endAngle: math.pi * 0.25,
        colors: [
          progressColor.withValues(alpha: 0.85),
          progressColor,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;

    // Draw background track (-225 deg to +45 deg)
    const startAngle = -math.pi * 1.25;
    const sweepAngle = math.pi * 1.5;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      trackPaint,
    );

    // Draw progress arc
    final currentSweep = sweepAngle * progress.clamp(0.0, 1.0);
    if (currentSweep > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        currentSweep,
        false,
        progressPaint,
      );
    }

    // If over target, draw an overflow accent arc
    if (progress > 1.0) {
      final overflowSweep = sweepAngle * (progress - 1.0).clamp(0.0, 0.5);
      final overflowPaint = Paint()
        ..color = overflowColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        overflowSweep,
        false,
        overflowPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_AnimatedRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.progressColor != progressColor ||
      oldDelegate.overflowColor != overflowColor;
}
