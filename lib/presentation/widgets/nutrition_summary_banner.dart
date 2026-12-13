import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/food_models.dart';
import '../../domain/models/user_profile.dart';
import '../providers/logging_streak_provider.dart';
import '../theme/app_theme.dart';
import 'animated_primitives.dart';
import 'food/micronutrient_breakdown_sheet.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Authentic Sique Nutrition Summary Banner right below the Date Carousel.
/// Shows consumed vs target for Calories, Protein (P), Fat (F), and Carbs (C).
/// Adherence-neutral: displays weekly data coverage instead of streaks.
class NutritionSummaryBanner extends ConsumerWidget {
  const NutritionSummaryBanner({
    super.key,
    required this.consumed,
    required this.targets,
  });

  final DailyNutritionAggregate consumed;
  final MacroTargets targets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coverage = ref.watch(weeklyDataCoverageProvider);

    final proteinProgress = targets.targetProteinGrams > 0
        ? (consumed.totalProtein / targets.targetProteinGrams).clamp(0.0, 1.0)
        : 0.0;
    final fatProgress = targets.targetFatGrams > 0
        ? (consumed.totalFat / targets.targetFatGrams).clamp(0.0, 1.0)
        : 0.0;
    final carbsProgress = targets.targetCarbsGrams > 0
        ? (consumed.totalCarbs / targets.targetCarbsGrams).clamp(0.0, 1.0)
        : 0.0;

    final isOverTarget = consumed.totalCalories > targets.targetCalories;
    final calorieTextColor =
        isOverTarget ? context.sc.calmOverBudget : context.sc.textPrimary;

    final semanticsLabel =
        'Daily Nutrition: ${consumed.totalCalories.round()} of ${targets.targetCalories.round()} calories consumed, '
        '${(targets.targetCalories - consumed.totalCalories).round()} calories remaining. '
        'Protein: ${consumed.totalProtein.round()}g of ${targets.targetProteinGrams.round()}g. '
        'Carbs: ${consumed.totalCarbs.round()}g of ${targets.targetCarbsGrams.round()}g. '
        'Fat: ${consumed.totalFat.round()}g of ${targets.targetFatGrams.round()}g. '
        'Weekly data coverage: $coverage of 7 days logged.';

    return Semantics(
      label: semanticsLabel,
      container: true,
      child: SiqueTonalCard(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Single Sleek Horizontal Row: kcal | P | F | C | Weekly coverage
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // 1. Calories (Monochrome vector icon)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.local_fire_department_rounded,
                          size: 14,
                          color: context.sc.calories,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${consumed.totalCalories.round()} / ${targets.targetCalories.round()}',
                          style: AppTypography.numericSmall.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: calorieTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),

                // 2. Protein (P)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _buildMacroPill(
                      context,
                      label: 'P',
                      consumed: consumed.totalProtein.round(),
                      target: targets.targetProteinGrams.round(),
                      progress: proteinProgress,
                      color: context.sc.protein,
                    ),
                  ),
                ),
                const SizedBox(width: 4),

                // 3. Fat (F)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _buildMacroPill(
                      context,
                      label: 'F',
                      consumed: consumed.totalFat.round(),
                      target: targets.targetFatGrams.round(),
                      progress: fatProgress,
                      color: context.sc.fat,
                    ),
                  ),
                ),
                const SizedBox(width: 4),

                // 4. Carbs (C)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _buildMacroPill(
                      context,
                      label: 'C',
                      consumed: consumed.totalCarbs.round(),
                      target: targets.targetCarbsGrams.round(),
                      progress: carbsProgress,
                      color: context.sc.carbs,
                    ),
                  ),
                ),

                // 5. Weekly Coverage Badge (calm adherence-neutral)
                if (coverage > 0) ...[
                  const SizedBox(width: 6),
                  _WeeklyCoverageBadge(coverage: coverage),
                ],
              ],
            ),

            const SizedBox(height: 2),

            // Quick Micros pill (44dp accessible touch target)
            Align(
              alignment: Alignment.center,
              child: Semantics(
                button: true,
                label: 'View micronutrient breakdown',
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => MicronutrientBreakdownSheet.show(context),
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(minHeight: 44, minWidth: 88),
                    child: Center(
                      widthFactor: 1.0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: context.sc.activeBlue.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Micros ▸',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: context.sc.activeBlueText,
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
      ),
    );
  }

  Widget _buildMacroPill(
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
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTypography.labelSmall.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(width: 2),
            Text(
              '$consumed/$target',
              style: AppTypography.numericCaption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: context.sc.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        SizedBox(
          width: 46,
          child: AnimatedMacroBar(
            ratio: progress,
            color: color,
            height: 3.0,
          ),
        ),
      ],
    );
  }
}

/// Calm weekly data coverage pill badge.
class _WeeklyCoverageBadge extends StatelessWidget {
  const _WeeklyCoverageBadge({required this.coverage});

  final int coverage;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: context.sc.cardBorder,
          width: 0.8,
        ),
      ),
      child: Text(
        '$coverage/7d logged',
        style: AppTypography.labelSmall.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: context.sc.textSecondary,
        ),
      ),
    );
  }
}
