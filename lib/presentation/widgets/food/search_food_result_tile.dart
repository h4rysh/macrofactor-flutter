import 'package:flutter/material.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/food_search_highlight.dart';
import 'package:sique/presentation/widgets/food_svg_icon.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

/// Result row card rendered in [FoodSearchScreen] displaying one clean tabular
/// macro line, optional verified micro-tag, and tactile stage/quantity badge.
class SearchFoodResultTile extends StatelessWidget {
  const SearchFoodResultTile({
    super.key,
    required this.food,
    required this.searchQuery,
    required this.index,
    required this.totalCount,
    required this.isStaged,
    this.stagedCount = 0,
    required this.onTap,
    required this.onQuickStage,
    this.onStagedTap,
  });

  final FoodItem food;
  final String searchQuery;
  final int index;
  final int totalCount;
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
    final defaultNutrition = food.calculateNutrition(
      quantity: isGramUnit ? 100.0 : 1.0,
      unit: defaultUnit,
    );
    final servingLabel = isGramUnit ? '100g' : defaultUnit.unitName;
    final effectiveStagedCount = stagedCount > 0
        ? stagedCount
        : (isStaged ? 1 : 0);
    final staged = effectiveStagedCount > 0;
    final macroLine =
        '$servingLabel · ${defaultNutrition.calories.round()} kcal · ${defaultNutrition.protein.round()}P · ${defaultNutrition.carbs.round()}C · ${defaultNutrition.fat.round()}F';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: context.sc.cardBorder, width: 0.8),
      ),
      child: Row(
        children: [
          Expanded(
            child: SiqueBouncy(
              scaleDown: 0.985,
              semanticLabel:
                  '${food.name}, ${defaultNutrition.calories.round()} calories, ${defaultNutrition.protein.toStringAsFixed(1)} grams protein, item ${index + 1} of $totalCount',
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: ExcludeSemantics(
                  child: Row(
                    children: [
                      FoodSvgIcon(iconName: food.iconName, size: 34),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: FoodSearchHighlight(
                                    name: food.name,
                                    query: searchQuery,
                                  ),
                                ),
                                if (food.isVerified) ...[
                                  const SizedBox(width: 6),
                                  Tooltip(
                                    message: 'Verified catalog entry',
                                    child: Icon(
                                      Icons.verified_rounded,
                                      size: 14,
                                      color: context.sc.activeBlue,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              macroLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: context.sc.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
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
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: staged
                ? '${food.name} staged ($effectiveStagedCount×). Tap to review plate'
                : 'Stage ${food.name} on plate',
            child: SizedBox(
              width: 48,
              height: 48,
              child: ExcludeSemantics(
                child: SiqueBouncy(
                  scaleDown: 0.92,
                  haptic: SiqueHaptic.medium,
                  onTap: staged ? (onStagedTap ?? onQuickStage) : onQuickStage,
                  child: Center(
                    child: SiquePopBadge(
                      triggerKey: effectiveStagedCount,
                      animateOnMount: false,
                      child: AnimatedSwitcher(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : AppMotion.fast,
                        child: staged
                            ? Container(
                                key: ValueKey('staged_$effectiveStagedCount'),
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: context.sc.activeBlue.withValues(
                                    alpha: 0.2,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: context.sc.activeBlue,
                                    width: 1.2,
                                  ),
                                ),
                                child: effectiveStagedCount > 1
                                    ? Text(
                                        '$effectiveStagedCount×',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: context.sc.activeBlueText,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      )
                                    : Icon(
                                        Icons.check_rounded,
                                        size: 18,
                                        color: context.sc.activeBlue,
                                      ),
                              )
                            : Container(
                                key: const ValueKey('plus'),
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: context.sc.cardElevated,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: context.sc.cardBorder,
                                    width: 0.8,
                                  ),
                                ),
                                child: Icon(
                                  Icons.add_rounded,
                                  size: 18,
                                  color: context.sc.textPrimary,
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
}
