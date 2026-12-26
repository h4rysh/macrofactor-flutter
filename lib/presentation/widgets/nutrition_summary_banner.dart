import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/food_models.dart';
import '../../domain/models/user_profile.dart';
import '../providers/logging_streak_provider.dart';
import '../theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';
import 'animated_primitives.dart';
import 'food/micronutrient_breakdown_sheet.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Authentic Sique Nutrition Summary Banner right below the Date Carousel.
/// Shows consumed vs target for Calories, Protein (P), Carbs (C), and Fat (F).
/// Adherence-neutral: displays weekly data coverage instead of streaks.
class NutritionSummaryBanner extends ConsumerStatefulWidget {
  const NutritionSummaryBanner({
    super.key,
    required this.consumed,
    required this.targets,
  });

  final DailyNutritionAggregate consumed;
  final MacroTargets targets;

  @override
  ConsumerState<NutritionSummaryBanner> createState() =>
      _NutritionSummaryBannerState();
}

class _NutritionSummaryBannerState
    extends ConsumerState<NutritionSummaryBanner> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final consumed = widget.consumed;
    final targets = widget.targets;
    final coverage = ref.watch(weeklyDataCoverageProvider);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final totalMacroKcal =
        (consumed.totalProtein * 4.0) +
        (consumed.totalCarbs * 4.0) +
        (consumed.totalFat * 9.0);
    final proteinPct = totalMacroKcal > 0
        ? ((consumed.totalProtein * 4.0) / totalMacroKcal * 100).round()
        : 0;
    final carbsPct = totalMacroKcal > 0
        ? ((consumed.totalCarbs * 4.0) / totalMacroKcal * 100).round()
        : 0;
    final fatPct = totalMacroKcal > 0
        ? ((consumed.totalFat * 9.0) / totalMacroKcal * 100).round()
        : 0;

    final proteinProgress = targets.targetProteinGrams > 0
        ? (consumed.totalProtein / targets.targetProteinGrams).clamp(0.0, 1.0)
        : 0.0;
    final fatProgress = targets.targetFatGrams > 0
        ? (consumed.totalFat / targets.targetFatGrams).clamp(0.0, 1.0)
        : 0.0;
    final carbsProgress = targets.targetCarbsGrams > 0
        ? (consumed.totalCarbs / targets.targetCarbsGrams).clamp(0.0, 1.0)
        : 0.0;

    final remainingCalories = (targets.targetCalories - consumed.totalCalories)
        .round();
    final isOverTarget = remainingCalories < 0;
    final calorieProgress = targets.targetCalories > 0
        ? (consumed.totalCalories / targets.targetCalories).clamp(0.0, 1.0)
        : 0.0;
    final calorieTextColor = isOverTarget
        ? context.sc.calmOverBudget
        : context.sc.textPrimary;

    final remainingPhrase = isOverTarget
        ? '${remainingCalories.abs()} calories over'
        : '$remainingCalories calories remaining';
    final semanticsLabel =
        'Daily Nutrition: ${consumed.totalCalories.round()} of ${targets.targetCalories.round()} calories consumed, '
        '$remainingPhrase. '
        'Protein: ${consumed.totalProtein.round()}g of ${targets.targetProteinGrams.round()}g. '
        'Carbs: ${consumed.totalCarbs.round()}g of ${targets.targetCarbsGrams.round()}g. '
        'Fat: ${consumed.totalFat.round()}g of ${targets.targetFatGrams.round()}g. '
        'Weekly data coverage: $coverage of 7 days logged. '
        '${_expanded ? 'Expanded. Energy split: $proteinPct percent protein, $carbsPct percent carbs, $fatPct percent fat.' : 'Double tap for macro energy split.'}';

    return Semantics(
      label: semanticsLabel,
      expanded: _expanded,
      container: true,
      child: SiqueTonalCard(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        onTap: () => setState(() => _expanded = !_expanded),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Row: Bold "1,420 left" + "Micros ›"
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: AnimatedCountText(
                      value: remainingCalories.toDouble(),
                      duration: AppMotion.data,
                      formatter: (v) {
                        final r = v.round();
                        return r < 0
                            ? '${_formatInt(r.abs())} over'
                            : '${_formatInt(r)} left';
                      },
                      style: AppTypography.numericMedium.copyWith(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: calorieTextColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                SiqueBouncy(
                  semanticLabel: 'View micronutrient breakdown',
                  onTap: () => MicronutrientBreakdownSheet.show(context),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Micros',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: context.sc.textSecondary,
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: context.sc.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 6),

            // Full-width rounded calorie progress bar
            SiqueAnimatedBar(
              fraction: calorieProgress,
              color: isOverTarget
                  ? context.sc.calmOverBudget
                  : context.sc.accent,
              trackColor: context.sc.cardElevated,
              thickness: 7.0,
            ),

            const SizedBox(height: 14),

            // 3 concise tonal macro columns: Protein, Carbs, Fat (canonical order)
            Row(
              children: [
                Expanded(
                  child: _buildMacroColumn(
                    context,
                    label: 'Protein',
                    consumed: consumed.totalProtein.round(),
                    target: targets.targetProteinGrams.round(),
                    progress: proteinProgress,
                    color: context.sc.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMacroColumn(
                    context,
                    label: 'Carbs',
                    consumed: consumed.totalCarbs.round(),
                    target: targets.targetCarbsGrams.round(),
                    progress: carbsProgress,
                    color: context.sc.carbs,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMacroColumn(
                    context,
                    label: 'Fat',
                    consumed: consumed.totalFat.round(),
                    target: targets.targetFatGrams.round(),
                    progress: fatProgress,
                    color: context.sc.fat,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ExcludeSemantics(
              child: RepaintBoundary(
                child: Builder(
                  builder: (context) {
                    final disableAnimations = MediaQuery.disableAnimationsOf(
                      context,
                    );
                    return Row(
                      children: [
                        for (var i = 0; i < 7; i++)
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(
                              begin: disableAnimations ? 1.0 : 0.0,
                              end: 1.0,
                            ),
                            duration: disableAnimations
                                ? Duration.zero
                                : AppMotion.fast +
                                      Duration(milliseconds: i * 35),
                            curve: AppMotion.stitchEaseOut,
                            builder: (context, t, _) {
                              final scale = 0.85 + 0.15 * t;
                              final baseColor = i < coverage
                                  ? context.sc.accent.withValues(alpha: 0.85)
                                  : context.sc.textMuted.withValues(
                                      alpha: 0.45,
                                    );
                              return Transform.scale(
                                scale: scale,
                                child: Container(
                                  width: 6,
                                  height: 6,
                                  margin: const EdgeInsets.only(right: 4),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: baseColor.withValues(
                                      alpha: baseColor.a * t.clamp(0.0, 1.0),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '$coverage / 7 days logged',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelSmall.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: context.sc.textMuted,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            AnimatedSize(
              duration: disableAnimations
                  ? Duration.zero
                  : AppMotion.inlineSize,
              curve: AppMotion.easeOut,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: context.sc.cardElevated,
                          borderRadius: AppRadii.concentricBorderRadius(
                            22.0,
                            const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            min: 8.0,
                          ),
                          border: Border.all(
                            color: context.sc.cardBorder,
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                'Logged ${_formatInt(consumed.totalCalories.round())} / ${_formatInt(targets.targetCalories.round())} kcal',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.numericCaption.copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: context.sc.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${proteinPct}P · ${carbsPct}C · ${fatPct}F',
                              style: AppTypography.numericCaption.copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: context.sc.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  String _formatInt(int value) {
    final s = value.toString();
    if (s.length <= 3) return s;
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) {
        buf.write(',');
      }
      buf.write(s[i]);
    }
    return buf.toString();
  }

  Widget _buildMacroColumn(
    BuildContext context, {
    required String label,
    required int consumed,
    required int target,
    required double progress,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            style: AppTypography.labelSmall.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: context.sc.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 4),
        SiqueAnimatedBar(
          fraction: progress,
          color: color,
          trackColor: context.sc.cardElevated,
          thickness: 4.0,
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: AnimatedCountText(
            value: consumed.toDouble(),
            duration: AppMotion.data,
            formatter: (v) => '${v.round()}/${target}g',
            style: AppTypography.numericCaption.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: context.sc.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
