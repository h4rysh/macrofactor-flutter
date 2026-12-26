import 'package:flutter/material.dart';
import '../../domain/models/food_models.dart';
import '../theme/app_theme.dart';
import 'food_svg_icon.dart';
import 'sique_tonal_card.dart';
import 'timeline_food_card.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

/// Hourly slot on the Sique timeline (e.g. 8 AM +, 12 PM +).
class TimelineHourSlot extends StatelessWidget {
  const TimelineHourSlot({
    super.key,
    required this.hour,
    required this.entries,
    required this.isCollapsed,
    required this.onAddTap,
    required this.onEntryTap,
    required this.onEntryDelete,
    this.onEntryDuplicate,
    this.yesterdayEntries = const [],
    this.onCopyYesterday,
    this.isFastingWindow = false,
    this.isMultiSelect = false,
    this.selectedIds = const {},
    this.freshEntryIds = const {},
    this.onArrivalHighlightComplete,
  });

  final int hour;
  final List<DailyFoodLogEntry> entries;
  final bool isCollapsed;
  final VoidCallback onAddTap;
  final ValueChanged<DailyFoodLogEntry> onEntryTap;
  final ValueChanged<DailyFoodLogEntry> onEntryDelete;
  final ValueChanged<DailyFoodLogEntry>? onEntryDuplicate;
  final bool isFastingWindow;
  final bool isMultiSelect;
  final Set<int> selectedIds;
  final Set<int> freshEntryIds;
  final ValueChanged<int>? onArrivalHighlightComplete;

  /// Entries from the same hour slot on the previous day, used for Copy Yesterday.
  final List<DailyFoodLogEntry> yesterdayEntries;

  /// Called when user taps "Copy Yesterday". Receives the list to be copied.
  final ValueChanged<List<DailyFoodLogEntry>>? onCopyYesterday;

  String _formatHour(int h) {
    if (h == 0) return '12 AM';
    if (h < 12) return '$h AM';
    if (h == 12) return '12 PM';
    return '${h - 12} PM';
  }

  @override
  Widget build(BuildContext context) {
    final totalCalories = entries.fold<double>(
      0,
      (sum, e) => sum + e.effectiveCalories,
    );
    final totalProtein = entries.fold<double>(
      0,
      (sum, e) => sum + e.effectiveProtein,
    );

    final bool showCopyYesterday =
        entries.isEmpty &&
        yesterdayEntries.isNotEmpty &&
        onCopyYesterday != null;
    final bool isEmptySlot = entries.isEmpty && !showCopyYesterday;

    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: isEmptySlot ? 2 : 8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hour Header Row: [ 9 AM  (480 kcal) (32g P) ] .......... [ (+) ]
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Left: Clean hour rail + subtle soft pill chips
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      _formatHour(hour),
                      style: TextStyle(
                        fontSize: isEmptySlot ? 12 : 13,
                        fontWeight: isEmptySlot
                            ? FontWeight.w600
                            : FontWeight.w700,
                        color: isEmptySlot
                            ? context.sc.textSecondary
                            : context.sc.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (entries.isEmpty && isFastingWindow)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: context.sc.trendWeight.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                        ),
                        child: Text(
                          'Fasting Window',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: context.sc.trendWeight,
                          ),
                        ),
                      ),
                    if (entries.isNotEmpty) ...[
                      _HourStatChip(
                        label: '${totalCalories.round()} kcal',
                        textColor: context.sc.textPrimary,
                      ),
                      _HourStatChip(
                        label: '${totalProtein.round()}g P',
                        textColor: context.sc.accent,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Right: Circular + button
              Semantics(
                button: true,
                label: 'Add food at ${_formatHour(hour)}',
                child: SiqueBouncy(
                  scaleDown: 0.92,
                  onTap: onAddTap,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: isEmptySlot
                              ? context.sc.cardSurface.withAlpha(160)
                              : context.sc.chipBackground,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isEmptySlot
                                ? context.sc.cardBorder
                                : context.sc.cardBorder,
                            width: 0.8,
                          ),
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: isEmptySlot
                              ? context.sc.textSecondary
                              : context.sc.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          if (entries.isNotEmpty || showCopyYesterday)
            const SizedBox(height: 8),

          // Body: Animated expansion/collapse for icons, cards, or copy yesterday
          AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 250),
            curve: Curves.easeInOutCubicEmphasized,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (entries.isNotEmpty) ...[
                  if (isCollapsed)
                    // Collapsed mode: horizontal scroll of food icons
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 12,
                      ),
                      decoration: BoxDecoration(
                        color: context.sc.cardSurface.withAlpha(150),
                        borderRadius: AppRadii.mdBorderRadius,
                        border: Border.all(color: context.sc.cardBorder),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: entries.map((entry) {
                            final isSelected =
                                isMultiSelect &&
                                entry.id != null &&
                                selectedIds.contains(entry.id);
                            final iconWidget = FoodSvgIcon(
                              iconName: entry.food.iconName,
                              size: 26,
                            );
                            return Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: SiqueBouncy(
                                scaleDown: 0.90,
                                semanticLabel: entry.food.name,
                                onTap: () => onEntryTap(entry),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  child: Center(
                                    child: isMultiSelect
                                        ? Container(
                                            padding: const EdgeInsets.all(2),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: isSelected
                                                    ? context.sc.accent
                                                    : context.sc.textMuted
                                                          .withValues(
                                                            alpha: 0.4,
                                                          ),
                                                width: isSelected ? 2 : 1,
                                              ),
                                            ),
                                            child: iconWidget,
                                          )
                                        : iconWidget,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    )
                  else
                    // Detailed mode: single unified elevated card with hairline dividers
                    SiqueTonalCard(
                      padding: EdgeInsets.zero,
                      borderRadius: BorderRadius.circular(20),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (int i = 0; i < entries.length; i++) ...[
                              if (i > 0)
                                Divider(
                                  height: 1,
                                  thickness: 0.7,
                                  indent: isMultiSelect ? 44 : 54,
                                  endIndent: 14,
                                  color: context.sc.cardBorder,
                                ),
                              Builder(
                                key: ValueKey(
                                  entries[i].id ??
                                      '${entries[i].foodId}_${entries[i].loggedAt.microsecondsSinceEpoch}',
                                ),
                                builder: (context) {
                                  final entry = entries[i];
                                  final isSelected =
                                      isMultiSelect &&
                                      entry.id != null &&
                                      selectedIds.contains(entry.id);
                                  final row = TimelineFoodCard(
                                    entry: entry,
                                    isGrouped: true,
                                    isFreshArrival:
                                        entry.id != null &&
                                        freshEntryIds.contains(entry.id),
                                    onArrivalHighlightComplete:
                                        entry.id != null &&
                                            onArrivalHighlightComplete != null
                                        ? () => onArrivalHighlightComplete!(
                                            entry.id!,
                                          )
                                        : null,
                                    onTap: () => onEntryTap(entry),
                                    onDelete: () => onEntryDelete(entry),
                                    onDuplicate: onEntryDuplicate != null
                                        ? () => onEntryDuplicate!(entry)
                                        : null,
                                  );
                                  if (!isMultiSelect) return row;
                                  return Container(
                                    color: isSelected
                                        ? context.sc.accent.withValues(
                                            alpha: 0.10,
                                          )
                                        : Colors.transparent,
                                    child: Row(
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            left: 12,
                                            right: 2,
                                          ),
                                          child: Icon(
                                            isSelected
                                                ? Icons.check_circle_rounded
                                                : Icons
                                                      .radio_button_unchecked_rounded,
                                            size: 20,
                                            color: isSelected
                                                ? context.sc.accent
                                                : context.sc.textMuted,
                                          ),
                                        ),
                                        Expanded(child: row),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ] else ...[
                  if (showCopyYesterday)
                    // "Copy Yesterday" subtle action button
                    _CopyYesterdayButton(
                      count: yesterdayEntries.length,
                      onTap: () {
                        AppHaptics.mediumImpact();
                        onCopyYesterday!(yesterdayEntries);
                      },
                    )
                  else
                    // Compact hairline for continuous 24h timeline
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      height: 0.6,
                      color: context.sc.cardBorder,
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Subtle tactile "Copy Yesterday (N items)" button for empty hour slots.
class _CopyYesterdayButton extends StatelessWidget {
  const _CopyYesterdayButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SiqueBouncy(
      semanticLabel:
          'Copy $count ${count == 1 ? 'item' : 'items'} from yesterday',
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: context.sc.activeBlue.withAlpha(18),
          borderRadius: AppRadii.mdBorderRadius,
          border: Border.all(
            color: context.sc.activeBlue.withAlpha(60),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.content_copy_rounded,
              size: 13,
              color: context.sc.activeBlueText,
            ),
            const SizedBox(width: 6),
            Text(
              'Copy Yesterday ($count ${count == 1 ? 'item' : 'items'})',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: context.sc.activeBlueText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HourStatChip extends StatelessWidget {
  const _HourStatChip({required this.label, required this.textColor});

  final String label;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: context.sc.chipBackground,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: textColor,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
