import 'package:flutter/material.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:flutter/semantics.dart';
import '../../domain/models/food_models.dart';
import '../theme/app_theme.dart';
import 'food_svg_icon.dart';
import 'sique_origin_menu.dart';

/// Food card inside the Sique timeline slot.
class TimelineFoodCard extends StatelessWidget {
  const TimelineFoodCard({
    super.key,
    required this.entry,
    required this.onTap,
    required this.onDelete,
    this.onDuplicate,
    this.isGrouped = false,
  });

  final DailyFoodLogEntry entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback? onDuplicate;

  /// When true, renders as a flush row inside a parent grouped meal card
  /// (no outer card border, margin, or drop shadow — separated by dividers).
  final bool isGrouped;

  @override
  Widget build(BuildContext context) {
    final period = entry.loggedAt.hour < 12 ? 'AM' : 'PM';
    final timeStr =
        '${entry.loggedAt.hour % 12 == 0 ? 12 : entry.loggedAt.hour % 12}:${entry.loggedAt.minute.toString().padLeft(2, '0')} $period';

    return Dismissible(
      key: ValueKey(
        entry.id ?? '${entry.foodId}_${entry.loggedAt.microsecondsSinceEpoch}',
      ),
      direction: onDuplicate != null
          ? DismissDirection.horizontal
          : DismissDirection.endToStart,
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          onDuplicate?.call();
          return false;
        }
        return true;
      },
      onDismissed: (_) => onDelete(),
      onUpdate: (details) {
        if (details.reached && !details.previousReached) {
          AppHaptics.selectionClick();
        }
      },
      background: Container(
        margin: isGrouped ? EdgeInsets.zero : const EdgeInsets.only(bottom: 8),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        decoration: BoxDecoration(
          color: context.sc.activeBlue.withValues(alpha: 0.16),
          borderRadius: isGrouped ? BorderRadius.zero : AppRadii.lgBorderRadius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.copy_rounded,
                color: context.sc.activeBlueText, size: 20),
            const SizedBox(width: 8),
            Text(
              'Duplicate',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.sc.activeBlueText,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        margin: isGrouped ? EdgeInsets.zero : const EdgeInsets.only(bottom: 8),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: context.sc.errorText.withValues(alpha: 0.16),
          borderRadius: isGrouped ? BorderRadius.zero : AppRadii.lgBorderRadius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Delete',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.sc.errorText,
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.delete_outline_rounded,
                color: context.sc.errorText, size: 20),
          ],
        ),
      ),
      child: Semantics(
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Delete food item'): onDelete,
          if (onDuplicate != null)
            const CustomSemanticsAction(label: 'Duplicate food item'):
                onDuplicate!,
        },
        child: SiqueBouncy(
          scaleDown: isGrouped ? 0.992 : 0.985,
          enableHaptics: false,
          onTap: onTap,
          child: Container(
            margin:
                isGrouped ? EdgeInsets.zero : const EdgeInsets.only(bottom: 8),
            padding: isGrouped
                ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
                : const EdgeInsets.all(12),
            decoration: isGrouped
                ? const BoxDecoration(color: Colors.transparent)
                : BoxDecoration(
                    color: context.sc.cardSurface,
                    borderRadius: AppRadii.lgBorderRadius,
                    border: Border.all(color: context.sc.cardBorder, width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: context.sc.cardShadow,
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
            child: Row(
              children: [
                // Food Icon (concentric inner rounding inside card padding)
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.sc.cardElevated.withValues(alpha: 0.7),
                    borderRadius: AppRadii.concentricBorderRadius(
                      isGrouped ? AppRadii.xl : AppRadii.lg,
                      isGrouped
                          ? const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12)
                          : const EdgeInsets.all(12),
                      min: 8.0,
                    ),
                  ),
                  child: FoodSvgIcon(iconName: entry.food.iconName, size: 24),
                ),
                const SizedBox(width: 12),

                // Title, timestamp & macro subtitle
                Expanded(
                  child: AnimatedSize(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : AppMotion.fast,
                    curve: AppMotion.easeOut,
                    alignment: Alignment.topLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              timeStr,
                              style: AppTypography.numericCaption.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: context.sc.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                entry.food.name,
                                style: AppTypography.titleSmall.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: context.sc.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Builder(
                          builder: (_) {
                            final rawUnit = entry.portionUnit.unitName.trim();
                            final cleanedUnit = rawUnit.startsWith('1 ')
                                ? rawUnit.substring(2).trim()
                                : rawUnit;
                            final isWhole = entry.quantity ==
                                entry.quantity.roundToDouble();
                            final qtyStr = isWhole
                                ? entry.quantity.round().toString()
                                : entry.quantity.toStringAsFixed(1);
                            final servingText = '$qtyStr $cleanedUnit';
                            return Semantics(
                              label:
                                  '${entry.effectiveCalories.round()} calories, ${entry.effectiveProtein.toStringAsFixed(1)} grams protein, ${entry.effectiveCarbs.toStringAsFixed(1)} grams carbs, ${entry.effectiveFat.toStringAsFixed(1)} grams fat, $servingText',
                              child: Text(
                                '${entry.effectiveCalories.round()} kcal • ${entry.effectiveProtein.toStringAsFixed(1)}P • ${entry.effectiveCarbs.toStringAsFixed(1)}C • ${entry.effectiveFat.toStringAsFixed(1)}F • $servingText',
                                style: AppTypography.numericCaption.copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  color: context.sc.textSecondary,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                // Trailing ••• origin-aware menu
                SiqueOriginMenuButton<String>(
                  tooltip: 'Food options',
                  icon: Icon(
                    Icons.more_horiz_rounded,
                    color: context.sc.textSecondary,
                    size: 20,
                  ),
                  onSelected: (value) {
                    if (value == 'edit') {
                      onTap();
                    } else if (value == 'duplicate') {
                      onDuplicate?.call();
                    } else if (value == 'delete') {
                      onDelete();
                    }
                  },
                  items: [
                    const SiqueOriginMenuItem<String>(
                      value: 'edit',
                      label: 'Edit',
                      icon: Icons.edit_outlined,
                    ),
                    if (onDuplicate != null)
                      const SiqueOriginMenuItem<String>(
                        value: 'duplicate',
                        label: 'Duplicate',
                        icon: Icons.copy_rounded,
                      ),
                    const SiqueOriginMenuItem<String>(
                      value: 'delete',
                      label: 'Delete',
                      icon: Icons.delete_outline_rounded,
                      isDestructive: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
