import 'package:flutter/material.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/apple_tactile_card.dart';
import 'package:sique/presentation/widgets/food_svg_icon.dart';

/// Highlighted top-ranked food result card shown for non-empty search queries.
class BestMatchFoodCard extends StatelessWidget {
  const BestMatchFoodCard({
    super.key,
    required this.food,
    required this.isStaged,
    required this.onTap,
    required this.onQuickStage,
  });

  final FoodItem food;
  final bool isStaged;
  final VoidCallback onTap;
  final VoidCallback onQuickStage;

  @override
  Widget build(BuildContext context) {
    final nutrition = food.calculateNutrition(
      quantity: 1.0,
      unit: food.defaultPortionUnit,
    );

    return AppleBouncy(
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
              AppTheme.activeBlue.withValues(alpha: 0.16),
              AppTheme.cardSurface,
            ],
          ),
          borderRadius: AppRadii.xlBorderRadius,
          border: Border.all(
            color: AppTheme.activeBlue.withValues(alpha: 0.55),
            width: 1.2,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppTheme.cardElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.cardBorder),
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
                          color: AppTheme.activeBlue,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'BEST MATCH',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          food.defaultPortionUnit.unitName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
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
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        '${nutrition.calories.round()} kcal',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.calories,
                        ),
                      ),
                      Text(
                        '${nutrition.protein.toStringAsFixed(1)}P',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.protein,
                        ),
                      ),
                      Text(
                        '${nutrition.fat.toStringAsFixed(1)}F',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.fat,
                        ),
                      ),
                      Text(
                        '${nutrition.carbs.toStringAsFixed(1)}C',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.carbs,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Semantics(
              button: true,
              label: isStaged
                  ? '${food.name} staged on plate'
                  : 'Stage ${food.name} on plate',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onQuickStage,
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color:
                            isStaged ? AppTheme.success : AppTheme.activeBlue,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isStaged ? Icons.check_rounded : Icons.add_rounded,
                        color: Colors.white,
                        size: 20,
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
