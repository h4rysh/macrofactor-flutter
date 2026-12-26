import 'package:flutter/material.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/food_svg_icon.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

/// Highlighted top-ranked food result card shown for non-empty search queries.
class BestMatchFoodCard extends StatelessWidget {
  const BestMatchFoodCard({
    super.key,
    required this.food,
    required this.isStaged,
    this.stagedCount = 0,
    required this.onTap,
    required this.onQuickStage,
    this.onStagedTap,
  });

  final FoodItem food;
  final bool isStaged;
  final int stagedCount;
  final VoidCallback onTap;
  final VoidCallback onQuickStage;
  final VoidCallback? onStagedTap;

  @override
  Widget build(BuildContext context) {
    final defaultUnit = food.defaultPortionUnit;
    final isGramUnit =
        defaultUnit.unitName.toLowerCase().contains('gram') ||
        defaultUnit.gramsPerUnit <= 1.0;
    final nutrition = food.calculateNutrition(
      quantity: isGramUnit ? 100.0 : 1.0,
      unit: defaultUnit,
    );
    final servingLabel = isGramUnit ? '100g' : defaultUnit.unitName;

    final effectiveStagedCount = stagedCount > 0
        ? stagedCount
        : (isStaged ? 1 : 0);
    final staged = effectiveStagedCount > 0;

    return SiqueBouncy(
      scaleDown: 0.98,
      onTap: onTap,
      child: Container(
        key: const Key('food_search_best_match_card'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              context.sc.activeBlue.withValues(alpha: 0.16),
              context.sc.cardSurface,
            ],
          ),
          borderRadius: AppRadii.xlBorderRadius,
          border: Border.all(
            color: context.sc.activeBlue.withValues(alpha: 0.55),
            width: 1.2,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: context.sc.cardElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.sc.cardBorder),
              ),
              alignment: Alignment.center,
              child: FoodSvgIcon(iconName: food.iconName, size: 40),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: context.sc.activeBlue,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'BEST MATCH',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: context.sc.buttonText,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          servingLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: context.sc.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    food.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.sc.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        '${nutrition.calories.round()} kcal',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: context.sc.calories,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        '${nutrition.protein.toStringAsFixed(1)}P',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: context.sc.protein,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        '${nutrition.carbs.toStringAsFixed(1)}C',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: context.sc.carbs,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        '${nutrition.fat.toStringAsFixed(1)}F',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: context.sc.fat,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Semantics(
              container: true,
              explicitChildNodes: true,
              button: true,
              label: staged
                  ? '${food.name} staged ($effectiveStagedCount×). Tap to review plate'
                  : 'Stage ${food.name} on plate',
              onTap: staged ? (onStagedTap ?? onQuickStage) : onQuickStage,
              child: ExcludeSemantics(
                child: SiqueBouncy(
                  scaleDown: 0.94,
                  haptic: SiqueHaptic.medium,
                  onTap: staged ? (onStagedTap ?? onQuickStage) : onQuickStage,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: SiquePopBadge(
                        triggerKey: effectiveStagedCount,
                        animateOnMount: false,
                        child: AnimatedContainer(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 160),
                          constraints: const BoxConstraints(
                            minWidth: 38,
                            minHeight: 38,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: staged
                                ? context.sc.success
                                : context.sc.activeBlue,
                            borderRadius: BorderRadius.circular(19),
                          ),
                          child: staged && effectiveStagedCount > 1
                              ? Text(
                                  '$effectiveStagedCount×',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: context.sc.buttonText,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                )
                              : Icon(
                                  staged
                                      ? Icons.check_rounded
                                      : Icons.add_rounded,
                                  color: context.sc.buttonText,
                                  size: 20,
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
}
