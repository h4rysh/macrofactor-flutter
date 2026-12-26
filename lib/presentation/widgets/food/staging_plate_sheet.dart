import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/oil_modifier_display.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/providers/plate_staging_provider.dart';
import 'package:sique/presentation/screens/plate_serving_sheet.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/animated_primitives.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';
import 'package:sique/presentation/widgets/sique_dialog_helper.dart';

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
    return showSiqueSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 640),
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
    final rawFood = item.food.id != 0 ? db.getFoodById(item.food.id) : null;
    final sheetFood = rawFood ?? item.food;
    final portionUnits = rawFood != null
        ? db.getPortionUnits(rawFood.id)
        : [item.portionUnit];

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
      defaultPortionPreference: db.getSetting(
        'default_portion_unit',
        'Smart (Food Default)',
      ),
      isVegan: OilModifierDisplay.isVegan(profile.dietType),
      remainingCaloriesToday: macroTargets.targetCalories - summary.calories,
      onDetailedConfirm:
          ({
            required FoodItem food,
            required PortionUnit unit,
            required double quantity,
            required OilModifier oilModifier,
            required MealType mealType,
            required DateTime loggedAt,
          }) {
            ref
                .read(plateStagingProvider.notifier)
                .updateItem(
                  item.id,
                  food: food,
                  portionUnit: unit,
                  quantity: quantity,
                  oilModifier: oilModifier,
                );
          },
      onLogConfirmed:
          ({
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
      final confirmed = await showSiqueDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (dialogCtx, setDialogState) => AlertDialog(
            backgroundColor: context.sc.cardSurface,
            title: Text(
              'Save Plate as Custom Recipe',
              style: TextStyle(color: context.sc.textPrimary, fontSize: 17),
            ),
            content: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    autofocus: true,
                    inputFormatters: [LengthLimitingTextInputFormatter(80)],
                    style: TextStyle(color: context.sc.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'Recipe Name (e.g. Paneer Tikka Bowl)',
                      labelStyle: TextStyle(color: context.sc.textSecondary),
                      errorText: nameError,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: servingsController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    style: TextStyle(color: context.sc.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'Total Servings Yielded',
                      labelStyle: TextStyle(color: context.sc.textSecondary),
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
                  backgroundColor: context.sc.activeBlue,
                  foregroundColor: context.sc.buttonForeground,
                ),
                child: const Text('Save Recipe'),
              ),
            ],
          ),
        ),
      );

      if (confirmed == true && mounted) {
        final rawServings = int.tryParse(servingsController.text.trim()) ?? 1;
        final servings = rawServings.clamp(1, 100);
        final recipe = ref
            .read(plateStagingProvider.notifier)
            .saveAsCustomRecipe(name: nameController.text, servings: servings);
        if (recipe != null && mounted) {
          AppFeedback.playPair(
            haptic: SiqueHaptic.success,
            sound: SiqueSound.logFood,
          );
          showSiqueSnackBar(
            context,
            'Saved recipe "${recipe.name}" (${recipe.safeServings} servings)',
            aboveDock: true,
            backgroundColor: context.sc.cardElevated,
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

    final totalCals = items
        .fold(0.0, (sum, i) => sum + i.nutrition.calories)
        .round();
    final totalP = items.fold(0.0, (sum, i) => sum + i.nutrition.protein);
    final totalC = items.fold(0.0, (sum, i) => sum + i.nutrition.carbs);
    final totalF = items.fold(0.0, (sum, i) => sum + i.nutrition.fat);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: context.sc.cardBorder, width: 0.8),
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
                  Expanded(
                    child: Text(
                      'Staging Plate',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: context.sc.textPrimary,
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
                      icon: Icon(
                        Icons.delete_sweep_outlined,
                        color: context.sc.textSecondary,
                      ),
                      onPressed: () {
                        AppHaptics.lightImpact();
                        final snapshot = List<StagedPlateItem>.of(items);
                        final accentColor = context.sc.activeBlueText;
                        final navigator = Navigator.of(context);
                        notifier.clear();
                        navigator.pop();
                        if (navigator.context.mounted) {
                          showSiqueSnackBar(
                            navigator.context,
                            'Cleared ${snapshot.length} staged item${snapshot.length == 1 ? '' : 's'}',
                            aboveDock: true,
                            duration: const Duration(seconds: 5),
                            overlay: navigator.overlay,
                            action: SnackBarAction(
                              label: 'Undo',
                              textColor: accentColor,
                              onPressed: () {
                                for (var i = 0; i < snapshot.length; i++) {
                                  notifier.restoreItem(snapshot[i], index: i);
                                }
                              },
                            ),
                          );
                        }
                      },
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: context.sc.cardElevated,
                  borderRadius: AppRadii.mdBorderRadius,
                  border: Border.all(color: context.sc.cardBorder, width: 0.8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _MacroStat(
                      label: 'Calories',
                      numericValue: totalCals.toDouble(),
                      formatter: (v) => '${v.round()}',
                      color: context.sc.calories,
                    ),
                    _MacroStat(
                      label: 'Protein',
                      numericValue: totalP,
                      formatter: (v) => '${v.toStringAsFixed(1)}g',
                      color: context.sc.protein,
                    ),
                    _MacroStat(
                      label: 'Carbs',
                      numericValue: totalC,
                      formatter: (v) => '${v.toStringAsFixed(1)}g',
                      color: context.sc.carbs,
                    ),
                    _MacroStat(
                      label: 'Fat',
                      numericValue: totalF,
                      formatter: (v) => '${v.toStringAsFixed(1)}g',
                      color: context.sc.fat,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Text(
                    'Tap + on any food to stage multiple items before logging.',
                    style: TextStyle(color: context.sc.textSecondary),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final nutrition = item.nutrition;
                      final isGrams = _isGramUnit(item.portionUnit);
                      final step = isGrams ? 10.0 : 0.5;
                      return Dismissible(
                        key: ValueKey('staged_item_${item.id}'),
                        direction: DismissDirection.endToStart,
                        onUpdate: (details) {
                          if (details.reached && !details.previousReached) {
                            AppHaptics.selectionClick();
                          }
                        },
                        onDismissed: (_) {
                          AppFeedback.playPair(
                            haptic: SiqueHaptic.warning,
                            sound: SiqueSound.errorKnock,
                          );
                          notifier.removeItem(item.id);
                          _recordRemovedForUndo(item, index);
                        },
                        background: const SizedBox.shrink(),
                        secondaryBackground: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          decoration: BoxDecoration(
                            color: context.sc.errorText.withValues(alpha: 0.16),
                            borderRadius: AppRadii.mdBorderRadius,
                          ),
                          child: Icon(
                            Icons.delete_outline_rounded,
                            color: context.sc.errorText,
                          ),
                        ),
                        child: Semantics(
                          customSemanticsActions: {
                            const CustomSemanticsAction(
                              label: 'Remove item from plate',
                            ): () {
                              AppFeedback.playPair(
                                haptic: SiqueHaptic.warning,
                                sound: SiqueSound.errorKnock,
                              );
                              notifier.removeItem(item.id);
                              _recordRemovedForUndo(item, index);
                            },
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: context.sc.cardElevated,
                              borderRadius: AppRadii.mdBorderRadius,
                              border: Border.all(
                                color: context.sc.cardBorder,
                                width: 0.7,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Semantics(
                                    button: true,
                                    label: 'Edit ${item.food.name} portion',
                                    onTap: () {
                                      AppHaptics.selectionClick();
                                      _editStagedItem(item);
                                    },
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        AppHaptics.selectionClick();
                                        _editStagedItem(item);
                                      },
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.food.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: context.sc.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Builder(
                                            builder: (_) {
                                              final rawUnit = item
                                                  .portionUnit
                                                  .unitName
                                                  .trim();
                                              final cleanedUnit =
                                                  rawUnit.startsWith('1 ')
                                                  ? rawUnit.substring(2).trim()
                                                  : rawUnit;
                                              final qtyStr = item.quantity
                                                  .toStringAsFixed(
                                                    item.quantity ==
                                                            item.quantity
                                                                .roundToDouble()
                                                        ? 0
                                                        : 1,
                                                  );
                                              return Text(
                                                '$qtyStr × $cleanedUnit · ${nutrition.calories.round()} kcal · ${nutrition.protein.toStringAsFixed(1)}g P',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      context.sc.textSecondary,
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Tooltip(
                                  message: 'Decrease quantity',
                                  child: Semantics(
                                    button: true,
                                    label: 'Decrease quantity',
                                    child: SiqueBouncy(
                                      scaleDown: 0.90,
                                      haptic: SiqueHaptic.light,
                                      onTap: () {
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
                                          notifier.updateQuantity(
                                            item.id,
                                            nextQty,
                                          );
                                        }
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: Icon(
                                          Icons.remove_circle_outline_rounded,
                                          size: 20,
                                          color: context.sc.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Tooltip(
                                  message: 'Increase quantity',
                                  child: Semantics(
                                    button: true,
                                    label: 'Increase quantity',
                                    child: SiqueBouncy(
                                      scaleDown: 0.90,
                                      haptic: SiqueHaptic.light,
                                      onTap: () => notifier.updateQuantity(
                                        item.id,
                                        item.quantity + step,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: Icon(
                                          Icons.add_circle_outline_rounded,
                                          size: 20,
                                          color: context.sc.activeBlue,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 12),
              AnimatedSize(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppMotion.inlineSize,
                curve: AppMotion.stitchEaseOut,
                child: _lastRemovedItem == null
                    ? const SizedBox.shrink()
                    : Container(
                        key: const Key('staging_plate_undo_banner'),
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: context.sc.cardElevated,
                          borderRadius: AppRadii.mdBorderRadius,
                          border: Border.all(color: context.sc.cardBorder),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Removed ${_lastRemovedItem!.food.name} from plate',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.sc.textPrimary,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _undoLastRemoval(notifier),
                              child: Text(
                                'Undo',
                                style: TextStyle(
                                  color: context.sc.activeBlueText,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: 50,
                ),
                child: ElevatedButton(
                  onPressed: items.isEmpty
                      ? null
                      : () {
                          AppFeedback.playPair(
                            haptic: SiqueHaptic.success,
                            sound: SiqueSound.logFood,
                          );
                          final count = notifier.commitToLog(
                            mealType: widget.mealType,
                            loggedAt: widget.loggedAt,
                          );
                          Navigator.of(context).pop();
                          widget.onCommitted?.call(count);
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.sc.buttonBackground,
                    foregroundColor: context.sc.buttonText,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadii.lgBorderRadius,
                    ),
                  ),
                  child: Text(
                    'Log ${items.length} ${items.length == 1 ? 'Item' : 'Items'} ($totalCals kcal)',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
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
    required this.numericValue,
    required this.formatter,
    required this.color,
  });

  final String label;
  final double numericValue;
  final String Function(double) formatter;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedCountText(
          value: numericValue,
          duration: AppMotion.micro,
          formatter: formatter,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: context.sc.textSecondary),
        ),
      ],
    );
  }
}
