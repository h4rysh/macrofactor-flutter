import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/dao/diary_tools_dao.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/providers/ui_query_providers.dart';
import 'package:sique/presentation/screens/quick_actions_sheet.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_dialog_helper.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

/// Compact Diary Strip showing Day Notes & 1-tap Pending Repeat Items for [date].
class DayNoteAndRepeatsBanner extends ConsumerWidget {
  const DayNoteAndRepeatsBanner({super.key, required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    final note = ref.watch(dayNoteProvider(dateStr));
    final repeats = ref.watch(pendingRepeatItemsProvider(dateStr));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ActionChip(
                  avatar: Icon(
                    Icons.add_rounded,
                    size: 14,
                    color: context.sc.textSecondary,
                  ),
                  label: Text(
                    'Repeat',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: context.sc.textSecondary,
                    ),
                  ),
                  backgroundColor: context.sc.cardSurface,
                  side: BorderSide(color: context.sc.cardBorder),
                  onPressed: () {
                    AppHaptics.selectionClick();
                    _pickRepeatFood(context, ref, date);
                  },
                ),
                for (final r in repeats) ...[
                  const SizedBox(width: 8),
                  InputChip(
                    avatar: Icon(
                      Icons.repeat_rounded,
                      size: 14,
                      color: context.sc.activeBlueText,
                    ),
                    label: Text(
                      '${r.foodName} (${r.calories.round()})',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: context.sc.textPrimary,
                      ),
                    ),
                    backgroundColor: context.sc.cardSurface,
                    side: BorderSide(
                      color: context.sc.activeBlue.withValues(alpha: 0.4),
                    ),
                    onDeleted: () async {
                      AppHaptics.selectionClick();
                      final confirmed = await showSiqueDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: context.sc.cardSurface,
                          title: const Text('Remove repeat item?'),
                          content: Text(
                            'Stop showing "${r.foodName}" as a daily repeat suggestion?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(true),
                              style: TextButton.styleFrom(
                                foregroundColor: context.sc.errorText,
                              ),
                              child: const Text('Remove'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true && context.mounted) {
                        db.diaryToolsDao.deleteRepeatItem(r.id);
                        ref
                            .read(cloudSyncStateProvider.notifier)
                            .deleteRepeatItem(r.id);
                        ref.read(foodLogsRevisionProvider.notifier).bump();
                      }
                    },
                    onPressed: () {
                      final meal = MealType.values.firstWhere(
                        (m) => m.name == r.mealType,
                        orElse: () => MealType.breakfast,
                      );
                      final g = r.gramWeight > 0 ? r.gramWeight : 100.0;
                      final factor = 100.0 / g;
                      final catalogFood = r.foodId != 0
                          ? db.getFoodById(r.foodId)
                          : null;
                      final resolvedIcon = catalogFood?.iconSvg ?? 'i2.svg';
                      final virtualFood = FoodItem(
                        id: r.foodId,
                        uuid: catalogFood?.uuid ?? 'repeat_${r.id}',
                        name: r.foodName,
                        category: catalogFood?.category ?? 'Repeat',
                        region: catalogFood?.region ?? 'Custom',
                        caloriesPer100g: r.calories * factor,
                        proteinPer100g: r.protein * factor,
                        carbsPer100g: r.carbs * factor,
                        fatPer100g: r.fat * factor,
                        fiberPer100g: r.fiber * factor,
                        iconSvg: resolvedIcon,
                        source: catalogFood?.source ?? 'REPEAT',
                        aliases: catalogFood?.aliases ?? r.foodName,
                      );
                      final unit = PortionUnit(
                        id: 0,
                        foodId: r.foodId,
                        unitName: r.unitName,
                        gramsPerUnit:
                            g /
                            (r.servingQuantity > 0 ? r.servingQuantity : 1.0),
                        isDefault: true,
                      );
                      db.diaryToolsDao.markRepeatItemLogged(r.id, dateStr);
                      ref
                          .read(dailyFoodLogsProvider.notifier)
                          .addEntry(
                            food: virtualFood,
                            portionUnit: unit,
                            quantity: r.servingQuantity,
                            mealType: meal,
                            oilModifier: OilModifier.none,
                            loggedAt: DateTime(
                              date.year,
                              date.month,
                              date.day,
                              r.hour,
                              0,
                            ),
                          );
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          SiqueBouncy(
            semanticLabel: note != null && note.isNotEmpty
                ? 'Edit day note: $note'
                : 'Add day note',
            onTap: () => _editNote(context, dateStr),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: context.sc.cardSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.sc.cardBorder),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.edit_note_rounded,
                    size: 16,
                    color: note != null && note.isNotEmpty
                        ? context.sc.calories
                        : context.sc.textMuted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      note != null && note.isNotEmpty
                          ? note
                          : 'Add day note (digestion, sleep, social event...)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: note != null && note.isNotEmpty
                            ? context.sc.textPrimary
                            : context.sc.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editNote(BuildContext context, String dateStr) {
    return showSiqueSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => DayNoteSheet(date: dateStr),
    );
  }

  void _pickRepeatFood(BuildContext context, WidgetRef ref, DateTime date) {
    final recent = ref.read(recentLoggedFoodsProvider);
    final db = ref.read(databaseProvider);
    showSiqueSheet<void>(
      context: context,
      backgroundColor: context.sc.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (ctx) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.65,
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              Text(
                'Pin Daily Repeat Item',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              if (recent.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Log a food once and it will appear here for 1-tap daily repeats.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: context.sc.textSecondary,
                    ),
                  ),
                )
              else
                for (final food in recent.take(8))
                  Builder(
                    builder: (_) {
                      final units = food.id > 0
                          ? db.getPortionUnits(food.id)
                          : const <PortionUnit>[];
                      final naturalUnit =
                          units.where((u) => u.isDefault).firstOrNull ??
                          units
                              .where(
                                (u) =>
                                    !u.unitName.toLowerCase().contains(
                                      'gram',
                                    ) &&
                                    u.gramsPerUnit > 1.0,
                              )
                              .firstOrNull;
                      final isGramFallback =
                          naturalUnit == null ||
                          naturalUnit.unitName.toLowerCase().contains('gram') ||
                          naturalUnit.gramsPerUnit <= 1.0;
                      final effectiveUnit = isGramFallback
                          ? PortionUnit(
                              id: 0,
                              foodId: food.id,
                              unitName: '100g',
                              gramsPerUnit: 100.0,
                              isDefault: true,
                            )
                          : naturalUnit;
                      final servingNutrition = food.calculateNutrition(
                        quantity: 1.0,
                        unit: effectiveUnit,
                      );
                      return ListTile(
                        title: Text(
                          food.name,
                          style: TextStyle(color: context.sc.textPrimary),
                        ),
                        subtitle: Text(
                          '${effectiveUnit.unitName} · ${servingNutrition.calories.round()} kcal',
                          style: TextStyle(color: context.sc.textSecondary),
                        ),
                        trailing: Icon(
                          Icons.repeat_rounded,
                          color: context.sc.activeBlueText,
                        ),
                        onTap: () {
                          final now = ref.read(clockProvider)();
                          final meal = MealType.forHour(now.hour);
                          final item = RepeatItemRecord(
                            id: 'rep_${food.id}_${now.millisecondsSinceEpoch}',
                            foodId: food.id,
                            foodName: food.name,
                            mealType: meal.name,
                            hour: now.hour,
                            servingQuantity: 1.0,
                            unitName: effectiveUnit.unitName,
                            gramWeight: servingNutrition.totalGrams,
                            calories: servingNutrition.calories,
                            protein: servingNutrition.protein,
                            carbs: servingNutrition.carbs,
                            fat: servingNutrition.fat,
                            fiber: servingNutrition.fiber,
                            createdAt: now.toIso8601String(),
                          );
                          db.diaryToolsDao.upsertRepeatItem(item);
                          ref.read(foodLogsRevisionProvider.notifier).bump();
                          ref
                              .read(cloudSyncStateProvider.notifier)
                              .syncRepeatItem(item);
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
