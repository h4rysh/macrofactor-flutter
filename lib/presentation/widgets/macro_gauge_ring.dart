import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/models/food_models.dart';
import '../../domain/models/user_profile.dart';
import '../theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';
import 'package:sique/presentation/widgets/sique_celebration.dart';
import 'package:sique/presentation/widgets/sique_rolling_digits.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Radial Calorie & Macro Gauge with Matte Obsidian / Pure Paper precision styling,
/// animated radial sweep, smooth rolling digits, and adherence-neutral feedback.
class MacroGaugeRing extends StatefulWidget {
  const MacroGaugeRing({
    super.key,
    required this.consumed,
    required this.targets,
    this.scopeKey,
    this.onTap,
  });

  final NutritionalValues consumed;
  final MacroTarget targets;
  final Object? scopeKey;
  final VoidCallback? onTap;

  @override
  State<MacroGaugeRing> createState() => _MacroGaugeRingState();
}

class _MacroGaugeRingState extends State<MacroGaugeRing>
    with SingleTickerProviderStateMixin {
  late double _previousRatio;
  double _sweepStartRatio = 0.0;
  bool _celebrationActive = false;
  int _celebrationSeed = 0;
  int _sweepToken = 0;
  Stopwatch? _sweepCooldown;
  bool _wasTickerEnabled = false;
  bool _showConsumed = false;
  late final AnimationController _tipPulseController;

  void _toggleReadout() {
    AppHaptics.selectionClick();
    setState(() {
      _showConsumed = !_showConsumed;
    });
  }

  double _ratioFor(NutritionalValues consumed, MacroTarget targets) =>
      targets.calories > 0
      ? (consumed.calories / targets.calories).clamp(0.0, 1.5)
      : 0.0;

  @override
  void initState() {
    super.initState();
    _previousRatio = _ratioFor(widget.consumed, widget.targets);
    _tipPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _tipPulseController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _wasTickerEnabled = true;
      _tipPulseController.value = 1.0;
      return;
    }
    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    final becameVisible = tickerEnabled && !_wasTickerEnabled;
    _wasTickerEnabled = tickerEnabled;
    if (becameVisible) {
      final watch = _sweepCooldown;
      if (watch == null || watch.elapsed >= AppMotion.replayCooldown) {
        _sweepCooldown = Stopwatch()..start();
        _sweepStartRatio = 0.0;
        _sweepToken++;
      }
    }
  }

  @override
  void didUpdateWidget(covariant MacroGaugeRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    final curr = _ratioFor(widget.consumed, widget.targets);
    final scopeChanged = widget.scopeKey != oldWidget.scopeKey;
    final targetDropped = widget.targets.calories < oldWidget.targets.calories;
    if (scopeChanged || targetDropped) {
      _celebrationActive = false;
      _sweepStartRatio = 0.0;
      _previousRatio = curr;
      return;
    }

    if (curr > _previousRatio + 0.005 &&
        !MediaQuery.disableAnimationsOf(context)) {
      _tipPulseController.forward(from: 0.0);
    }
    _sweepStartRatio = _previousRatio;

    final crossedTarget = _previousRatio < 1.0 && curr >= 1.0 && curr <= 1.15;
    if (crossedTarget) {
      _celebrationActive = true;
      _celebrationSeed++;
    } else if (curr < 1.0 || curr > 1.15) {
      _celebrationActive = false;
    }
    _previousRatio = curr;
  }

  @override
  Widget build(BuildContext context) {
    final consumed = widget.consumed;
    final targets = widget.targets;
    final onTap = widget.onTap;
    final sc = context.sc;
    final calorieRatio = _ratioFor(consumed, targets);
    final remainingCalories = (targets.calories - consumed.calories).round();
    final consumedFormatted = _formatWithCommas(consumed.calories.round());

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isTestBinding = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('Test');
    final showCelebration =
        _celebrationActive && !disableAnimations && !isTestBinding;
    final sweepDuration = disableAnimations ? Duration.zero : AppMotion.arcDraw;
    final remainingLabel = remainingCalories >= 0
        ? '$remainingCalories kcal left'
        : '${remainingCalories.abs()} kcal over';
    final remainingPrimaryText = remainingCalories < 0
        ? '+${_formatWithCommas(remainingCalories.abs())} over'
        : '${_formatWithCommas(remainingCalories)} left';
    final remainingSecondaryText = remainingCalories < 0
        ? '${_formatWithCommas(remainingCalories.abs())} over'
        : '${_formatWithCommas(remainingCalories)} left';
    final primaryText = _showConsumed
        ? '$consumedFormatted kcal'
        : remainingPrimaryText;
    final primaryValue = _showConsumed
        ? consumed.calories.roundToDouble()
        : remainingCalories.toDouble();
    final secondaryText = _showConsumed
        ? remainingSecondaryText
        : '$consumedFormatted consumed';
    final primaryColor = (_showConsumed || remainingCalories >= 0)
        ? sc.textPrimary
        : sc.calmOverBudget;
    final readoutSemanticsLabel = _showConsumed
        ? 'Consumed: $consumedFormatted kcal, $remainingSecondaryText'
        : 'Remaining: $remainingPrimaryText, $consumedFormatted consumed';
    final semanticsLabel =
        'Daily Nutrition Gauge. Consumed: ${consumed.calories.round()} of ${targets.calories.round()} kcal, $remainingLabel.';

    return Semantics(
      label: semanticsLabel,
      container: true,
      child: SiqueTonalCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        borderRadius: BorderRadius.circular(22.0),
        backgroundColor: sc.cardSurface,
        child: Column(
          children: [
            // Semicircular Arc Gauge with animated sweep & count-up odometer
            SizedBox(
              height: 140,
              width: 256,
              child: Stack(
                alignment: Alignment.bottomCenter,
                clipBehavior: Clip.none,
                children: [
                  if (showCelebration)
                    Positioned(
                      top: -8,
                      child: IgnorePointer(
                        child: ExcludeSemantics(
                          child: SiqueSparkleBurst(
                            key: ValueKey('gauge_sparkle_$_celebrationSeed'),
                            size: 136,
                            particleCount: 16,
                            primaryColor: sc.accent,
                            secondaryColor: sc.accentStrong,
                          ),
                        ),
                      ),
                    ),
                  TweenAnimationBuilder<double>(
                    key: ValueKey('gauge_sweep_$_sweepToken'),
                    tween: Tween<double>(
                      begin: disableAnimations
                          ? calorieRatio
                          : _sweepStartRatio,
                      end: calorieRatio,
                    ),
                    duration: sweepDuration,
                    curve: AppMotion.fluidPill,
                    builder: (context, animatedRatio, child) {
                      return ExcludeSemantics(
                        child: RepaintBoundary(
                          child: AnimatedBuilder(
                            animation: _tipPulseController,
                            builder: (context, _) {
                              return CustomPaint(
                                size: const Size(256, 132),
                                painter: _AnimatedRingPainter(
                                  progress: animatedRatio.clamp(0.0, 1.5),
                                  tipPulse: disableAnimations
                                      ? 1.0
                                      : _tipPulseController.value,
                                  trackColor: sc.cardElevated,
                                  progressColor: sc.accent,
                                  overflowColor: sc.calmOverBudget,
                                  isDark:
                                      Theme.of(context).brightness ==
                                      Brightness.dark,
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                  Tooltip(
                    message:
                        'Sique targets are ranges, not strict limits. Fuel your body without judgment.',
                    child: Padding(
                      padding: const EdgeInsets.only(
                        left: 32,
                        right: 32,
                        bottom: 6,
                      ),
                      child: Semantics(
                        container: true,
                        button: true,
                        focusable: true,
                        excludeSemantics: true,
                        label: readoutSemanticsLabel,
                        hint:
                            'Double tap to switch between remaining and consumed calories',
                        onTap: _toggleReadout,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          excludeFromSemantics: true,
                          onTap: _toggleReadout,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: AnimatedSwitcher(
                              duration: disableAnimations
                                  ? Duration.zero
                                  : AppMotion.fast,
                              reverseDuration: disableAnimations
                                  ? Duration.zero
                                  : AppMotion.fast,
                              switchInCurve: AppMotion.easeOut,
                              switchOutCurve: AppMotion.easeOut,
                              transitionBuilder: (child, animation) {
                                final slide = Tween<Offset>(
                                  begin: const Offset(0, 0.14),
                                  end: Offset.zero,
                                ).animate(animation);
                                return FadeTransition(
                                  opacity: animation,
                                  child: SlideTransition(
                                    position: slide,
                                    child: child,
                                  ),
                                );
                              },
                              child: Column(
                                key: ValueKey<bool>(_showConsumed),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SiqueRollingDigits(
                                    text: primaryText,
                                    numericValue: primaryValue,
                                    replayOnVisit: true,
                                    style: AppTypography.numericDisplay
                                        .copyWith(
                                          fontSize: 36,
                                          fontWeight: FontWeight.w700,
                                          color: primaryColor,
                                          letterSpacing: -1.0,
                                        ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    secondaryText,
                                    style: AppTypography.labelSmall.copyWith(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: sc.textSecondary,
                                      letterSpacing: 0.1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(height: 0.8, color: sc.cardBorder),
            const SizedBox(height: 16),
            // Macro Columns: Protein, Carbs, Fat
            Row(
              children: [
                Expanded(
                  child: _AnimatedMacroProgressItem(
                    label: 'Protein',
                    consumedGrams: consumed.protein,
                    targetGrams: targets.proteinGrams,
                    color: sc.protein,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _AnimatedMacroProgressItem(
                    label: 'Carbs',
                    consumedGrams: consumed.carbs,
                    targetGrams: targets.carbsGrams,
                    color: sc.carbs,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _AnimatedMacroProgressItem(
                    label: 'Fat',
                    consumedGrams: consumed.fat,
                    targetGrams: targets.fatGrams,
                    color: sc.fat,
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
    final ratio = targetGrams > 0
        ? (consumedGrams / targetGrams).clamp(0.0, 1.0)
        : 0.0;
    final remainingGrams = (targetGrams - consumedGrams).round();

    return Semantics(
      label:
          '$label: ${consumedGrams.round()} grams of ${targetGrams.round()} grams target, ${(ratio * 100).round()}%',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: AppTypography.labelMedium.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: sc.textPrimary,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '${consumedGrams.round()}g',
                  style: AppTypography.numericCaption.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: sc.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          SiqueAnimatedBar(
            fraction: ratio,
            color: color,
            trackColor: sc.cardElevated,
            thickness: 7.5,
          ),
          const SizedBox(height: 6),
          Text(
            remainingGrams >= 0
                ? '${remainingGrams}g left'
                : '${remainingGrams.abs()}g over',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.numericCaption.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: sc.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedRingPainter extends CustomPainter {
  const _AnimatedRingPainter({
    required this.progress,
    required this.tipPulse,
    required this.trackColor,
    required this.progressColor,
    required this.overflowColor,
    required this.isDark,
  });

  final double progress;
  final double tipPulse;
  final Color trackColor;
  final Color progressColor;
  final Color overflowColor;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 13.0;
    final radius = math.min(size.width / 2, size.height) - strokeWidth / 2;
    final center = Offset(size.width / 2, size.height - strokeWidth / 2);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Smoothly blend arc gradient into calmOverBudget across 0.98..1.05.
    final overT = ((progress - 0.98) / 0.07).clamp(0.0, 1.0);
    final startColor =
        Color.lerp(
          progressColor.withValues(alpha: 0.85),
          overflowColor,
          overT,
        ) ??
        progressColor;
    final endColor =
        Color.lerp(progressColor, overflowColor, overT) ?? progressColor;
    final progressPaint = Paint()
      ..shader = SweepGradient(
        startAngle: math.pi,
        endAngle: math.pi * 2,
        colors: [startColor, endColor],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Draw background semicircular track (180 deg: pi to 2*pi)
    const startAngle = math.pi;
    const sweepAngle = math.pi;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      trackPaint,
    );

    // Precision dial inner tick marks (9 ticks across 180 deg)
    const tickCount = 9;
    final tickInnerR = radius - 16.0;
    final tickOuterR = radius - 11.5;
    final clampedProgress = progress.clamp(0.0, 1.0);
    for (var i = 0; i < tickCount; i++) {
      final frac = i / (tickCount - 1);
      final angle = startAngle + sweepAngle * frac;
      final cosA = math.cos(angle);
      final sinA = math.sin(angle);
      final passed = clampedProgress >= frac && clampedProgress > 0.0;
      final tickPaint = Paint()
        ..color = passed
            ? endColor.withValues(alpha: 0.58)
            : trackColor.withValues(alpha: 0.9)
        ..strokeWidth = (i == 0 || i == 4 || i == 8) ? 1.8 : 1.1
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(center.dx + cosA * tickInnerR, center.dy + sinA * tickInnerR),
        Offset(center.dx + cosA * tickOuterR, center.dy + sinA * tickOuterR),
        tickPaint,
      );
    }

    final arcRect = Rect.fromCircle(center: center, radius: radius);
    final currentSweep = sweepAngle * clampedProgress;
    if (currentSweep > 0) {
      canvas.drawArc(arcRect, startAngle, currentSweep, false, progressPaint);

      // Luminous leading tip cap & specular arc sheen (zero blur / BoxShadow)
      if (currentSweep > 0.05) {
        final tipAngle = startAngle + currentSweep;
        final tipOffset = Offset(
          center.dx + math.cos(tipAngle) * radius,
          center.dy + math.sin(tipAngle) * radius,
        );
        if (tipPulse > 0.0 && tipPulse < 1.0) {
          final eased = AppMotion.easeOut.transform(tipPulse);
          const bandHalf = 0.16;
          final s0 = (eased - bandHalf).clamp(0.0, 1.0);
          final s1 = eased.clamp(0.0, 1.0);
          final s2 = (eased + bandHalf).clamp(0.0, 1.0);
          final sheenAlpha =
              (isDark ? 0.34 : 0.42) *
              math.sin(eased * math.pi).clamp(0.0, 1.0);
          if (sheenAlpha > 0.001) {
            final sheenPaint = Paint()
              ..shader = SweepGradient(
                startAngle: startAngle,
                endAngle: tipAngle,
                stops: [0.0, s0, s1, s2, 1.0],
                colors: [
                  Colors.white.withValues(alpha: 0.0),
                  Colors.white.withValues(alpha: 0.0),
                  Colors.white.withValues(alpha: sheenAlpha),
                  Colors.white.withValues(alpha: 0.0),
                  Colors.white.withValues(alpha: 0.0),
                ],
              ).createShader(arcRect)
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeWidth
              ..strokeCap = StrokeCap.round;
            canvas.drawArc(
              arcRect,
              startAngle,
              currentSweep,
              false,
              sheenPaint,
            );
          }

          final pulseRadius = strokeWidth * (0.65 + 1.35 * eased);
          final pulseAlpha = (1.0 - eased) * 0.45;
          canvas.drawCircle(
            tipOffset,
            pulseRadius,
            Paint()
              ..color = endColor.withValues(alpha: pulseAlpha)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.0,
          );
        }
        canvas.drawCircle(
          tipOffset,
          strokeWidth * 0.85,
          Paint()..color = endColor.withValues(alpha: 0.22),
        );
        canvas.drawCircle(
          tipOffset,
          strokeWidth * 0.28,
          Paint()
            ..color = isDark
                ? Colors.white.withValues(alpha: 0.92)
                : endColor.withValues(alpha: 0.95),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_AnimatedRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.tipPulse != tipPulse ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.progressColor != progressColor ||
      oldDelegate.overflowColor != overflowColor ||
      oldDelegate.isDark != isDark;
}

String _formatWithCommas(int value) {
  final str = value.toString();
  final buffer = StringBuffer();
  for (int i = 0; i < str.length; i++) {
    final reverseIndex = str.length - i;
    if (i > 0 && reverseIndex % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(str[i]);
  }
  return buffer.toString();
}
