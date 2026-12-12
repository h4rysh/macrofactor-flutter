import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/oil_modifier_display.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/providers/plate_staging_provider.dart';
import 'package:sique/presentation/screens/plate_serving_sheet.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';

/// Expandable review & batch-commit modal sheet for the Multi-Add Staging Plate.
class StagingPlateSheet extends ConsumerStatefulWidget {
  const StagingPlateSheet({
    super.key,
    required this.mealType,
    required this.loggedAt,
    this.onCommitted,
  });

  final MealType mealType;
  final DateTime loggedAt;
  final ValueChanged<int>? onCommitted;

  static Future<void> show(
    BuildContext context, {
    required MealType mealType,
    required DateTime loggedAt,
    ValueChanged<int>? onCommitted,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StagingPlateSheet(
        mealType: mealType,
        loggedAt: loggedAt,
        onCommitted: onCommitted,
      ),
    );
  }

  @override
  ConsumerState<StagingPlateSheet> createState() => _StagingPlateSheetState();
}

class _StagingPlateSheetState extends ConsumerState<StagingPlateSheet> {
  StagedPlateItem? _lastRemovedItem;
  int? _lastRemovedIndex;
  Timer? _undoTimer;

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  void _recordRemovedForUndo(StagedPlateItem item, int index) {
    _undoTimer?.cancel();
    setState(() {
      _lastRemovedItem = item;
      _lastRemovedIndex = index;
    });
    _undoTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      setState(() {
        _lastRemovedItem = null;
        _lastRemovedIndex = null;
      });
    });
  }

  void _undoLastRemoval(PlateStagingNotifier notifier) {
    final removed = _lastRemovedItem;
    if (removed == null) return;
    final idx = _lastRemovedIndex;
    _undoTimer?.cancel();
    setState(() {
      _lastRemovedItem = null;
      _lastRemovedIndex = null;
    });
    notifier.restoreItem(removed, index: idx);
  }

  bool _isGramUnit(PortionUnit unit) =>
      unit.unitName.toLowerCase().contains('gram') || unit.gramsPerUnit == 1.0;

  void _editStagedItem(StagedPlateItem item) {
    final db = ref.read(databaseProvider);
    final profile = ref.read(userProfileProvider);
    final macroTargets = ref.read(macroTargetProvider);
    final summary = ref.read(dailyNutritionSummaryProvider);
    final rawFood = item.food.id > 0 ? db.getFoodById(item.food.id) : null;
    final sheetFood = rawFood ?? item.food;
    final portionUnits =
        rawFood != null ? db.getPortionUnits(rawFood.id) : [item.portionUnit];

    PlateServingSheet.show(
      context: context,
      food: sheetFood,
      portionUnits: portionUnits,
      macroTargets: macroTargets,
      initialLoggedAt: widget.loggedAt,
      initialMealType: widget.mealType,
      initialQuantity: item.quantity,
      initialUnit: item.portionUnit,
      initialOilModifier: item.oilModifier,
      defaultPortionPreference:
          db.getSetting('default_portion_unit', 'Grams (g)'),
      isVegan: OilModifierDisplay.isVegan(profile.dietType),
      remainingCaloriesToday: macroTargets.targetCalories - summary.calories,
      onDetailedConfirm: ({
        required FoodItem food,
        required PortionUnit unit,
        required double quantity,
        required OilModifier oilModifier,
        required MealType mealType,
        required DateTime loggedAt,
      }) {
        ref.read(plateStagingProvider.notifier).updateItem(
              item.id,
              food: food,
              portionUnit: unit,
              quantity: quantity,
              oilModifier: oilModifier,
            );
      },
      onLogConfirmed: ({
        required PortionUnit unit,
        required double quantity,
        required OilModifier oilModifier,
        required DateTime loggedAt,
      }) {},
    );
  }

  Future<void> _promptSaveRecipe() async {
    final nameController = TextEditingController();
    final servingsController = TextEditingController(text: '1');
    String? nameError;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (dialogCtx, setDialogState) => AlertDialog(
            backgroundColor: AppTheme.cardSurface,
            title: const Text(
              'Save Plate as Custom Recipe',
              style: TextStyle(color: AppTheme.textPrimary, fontSize: 17),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    autofocus: true,
                    style: const TextStyle(color: AppTheme.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'Recipe Name (e.g. Post-Workout Shake)',
                      labelStyle:
                          const TextStyle(color: AppTheme.textSecondary),
                      errorText: nameError,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: servingsController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: AppTheme.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Total Servings Yielded',
                      labelStyle: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (nameController.text.trim().isEmpty) {
                    setDialogState(() {
                      nameError = 'Please enter a recipe name';
                    });
                    return;
                  }
                  Navigator.of(ctx).pop(true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.activeBlue,
                  foregroundColor: AppTheme.buttonForeground,
                ),
                child: const Text('Save Recipe'),
              ),
            ],
          ),
        ),
      );

      if (confirmed == true && mounted) {
        final servings = int.tryParse(servingsController.text.trim()) ?? 1;
        final recipe = ref
            .read(plateStagingProvider.notifier)
            .saveAsCustomRecipe(name: nameController.text, servings: servings);
        if (recipe != null && mounted) {
          AppHaptics.successFeedback();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Saved recipe "${recipe.name}" (${recipe.safeServings} servings)'),
              backgroundColor: AppTheme.cardElevated,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } finally {
      nameController.dispose();
      servingsController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(plateStagingProvider);
    final notifier = ref.read(plateStagingProvider.notifier);

    final totalCals =
        items.fold(0.0, (sum, i) => sum + i.nutrition.calories).round();
    final totalP = items.fold(0.0, (sum, i) => sum + i.nutrition.protein);
    final totalC = items.fold(0.0, (sum, i) => sum + i.nutrition.carbs);
    final totalF = items.fold(0.0, (sum, i) => sum + i.nutrition.fat);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.82,
      ),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: AppTheme.cardBorder, width: 0.8),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 10)),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Staging Plate',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  if (items.isNotEmpty)
                    TextButton.icon(
                      onPressed: _promptSaveRecipe,
                      icon: const Icon(Icons.menu_book_rounded, size: 16),
                      label: const Text('Save Recipe'),
                    ),
                  if (items.isNotEmpty)
                    IconButton(
                      tooltip: 'Clear Plate',
                      icon: const Icon(
                        Icons.delete_sweep_outlined,
                        color: AppTheme.textSecondary,
                      ),
                      onPressed: () async {
                        AppHaptics.lightImpact();
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: AppTheme.cardSurface,
                            title: const Text('Clear staging plate?'),
                            content: Text(
                              'Remove all ${items.length} staged item${items.length == 1 ? '' : 's'} without logging?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: const Text('Keep'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: const Text('Clear'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true && context.mounted) {
                          notifier.clear();
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: AppRadii.mdBorderRadius,
                  border: Border.all(color: AppTheme.cardBorder, width: 0.8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _MacroStat(
                      label: 'Calories',
                      value: '$totalCals',
                      color: AppTheme.calories,
                    ),
                    _MacroStat(
                      label: 'Protein',
                      value: '${totalP.toStringAsFixed(1)}g',
                      color: AppTheme.protein,
                    ),
                    _MacroStat(
                      label: 'Carbs',
                      value: '${totalC.toStringAsFixed(1)}g',
                      color: AppTheme.carbs,
                    ),
                    _MacroStat(
                      label: 'Fat',
                      value: '${totalF.toStringAsFixed(1)}g',
                      color: AppTheme.fat,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Text(
                    'Tap + on any food to stage multiple items before logging.',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final nutrition = item.nutrition;
                      final isGrams = _isGramUnit(item.portionUnit);
                      final step = isGrams ? 10.0 : 0.5;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: AppRadii.mdBorderRadius,
                          border: Border.all(
                            color: AppTheme.cardBorder,
                            width: 0.7,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  AppHaptics.selectionClick();
                                  _editStagedItem(item);
                                },
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.food.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${item.quantity.toStringAsFixed(item.quantity == item.quantity.roundToDouble() ? 0 : 1)} × ${item.portionUnit.unitName} · ${nutrition.calories.round()} kcal · ${nutrition.protein.toStringAsFixed(1)}g P',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Decrease quantity',
                              icon: const Icon(
                                Icons.remove_circle_outline_rounded,
                                size: 20,
                                color: AppTheme.textSecondary,
                              ),
                              onPressed: () {
                                AppHaptics.lightImpact();
                                final nextQty = item.quantity - step;
                                if (nextQty <= 0) {
                                  final removedItem = item;
                                  final removedIndex = index;
                                  notifier.removeItem(item.id);
                                  _recordRemovedForUndo(
                                    removedItem,
                                    removedIndex,
                                  );
                                } else {
                                  notifier.updateQuantity(item.id, nextQty);
                                }
                              },
                            ),
                            IconButton(
                              tooltip: 'Increase quantity',
                              icon: const Icon(
                                Icons.add_circle_outline_rounded,
                                size: 20,
                                color: AppTheme.activeBlue,
                              ),
                              onPressed: () {
                                AppHaptics.lightImpact();
                                notifier.updateQuantity(
                                  item.id,
                                  item.quantity + step,
                                );
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 12),
              if (_lastRemovedItem != null) ...[
                Container(
                  key: const Key('staging_plate_undo_banner'),
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.cardElevated,
                    borderRadius: AppRadii.mdBorderRadius,
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Removed ${_lastRemovedItem!.food.name} from plate',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _undoLastRemoval(notifier),
                        child: const Text(
                          'Undo',
                          style: TextStyle(
                            color: AppTheme.activeBlue,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: items.isEmpty
                      ? null
                      : () {
                          AppHaptics.successFeedback();
                          final count = notifier.commitToLog(
                            mealType: widget.mealType,
                            loggedAt: widget.loggedAt,
                          );
                          Navigator.of(context).pop();
                          widget.onCommitted?.call(count);
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.buttonBackground,
                    foregroundColor: AppTheme.buttonText,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadii.lgBorderRadius,
                    ),
                  ),
                  child: Text(
                    'Log ${items.length} ${items.length == 1 ? 'Item' : 'Items'} ($totalCals kcal)',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MacroStat extends StatelessWidget {
  const _MacroStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}
