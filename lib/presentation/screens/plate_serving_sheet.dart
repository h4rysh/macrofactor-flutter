import 'dart:math' as math;
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import '../../domain/models/food_models.dart';
import '../../domain/models/user_profile.dart';
import '../../domain/nutrition/portion_conversion_service.dart';
import '../theme/app_theme.dart';
import '../utils/quantity_parser.dart';
import '../widgets/food/plate_serving_sections.dart';
import '../widgets/food/sique_math_keyboard.dart';
import '../widgets/indian_serving_controls.dart';
import '../widgets/plate_metric_dials.dart';
import '../widgets/sique_frosted_chrome.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

typedef PlateLogCallback = void Function({
  required PortionUnit unit,
  required double quantity,
  required OilModifier oilModifier,
  required DateTime loggedAt,
});

typedef PlateDetailedLogCallback = void Function({
  required FoodItem food,
  required PortionUnit unit,
  required double quantity,
  required OilModifier oilModifier,
  required MealType mealType,
  required DateTime loggedAt,
});

/// Authentic Sique Plate Serving Selector Bottom Sheet.
/// Implements portion sizing, weight calculations, and macro target delta preview.
class PlateServingSheet extends StatefulWidget {
  const PlateServingSheet({
    super.key,
    required this.food,
    required this.portionUnits,
    required this.macroTargets,
    required this.initialLoggedAt,
    this.initialMealType = MealType.lunch,
    this.initialQuantity = 1.0,
    this.initialUnit,
    this.initialOilModifier,
    this.defaultPortionPreference,
    this.isVegan = false,
    this.remainingCaloriesToday,
    this.onMealChanged,
    this.onDetailedConfirm,
    required this.onLogConfirmed,
  });

  final FoodItem food;
  final List<PortionUnit> portionUnits;
  final MacroTargets macroTargets;
  final DateTime initialLoggedAt;
  final MealType initialMealType;
  final double initialQuantity;
  final PortionUnit? initialUnit;
  final OilModifier? initialOilModifier;
  final String? defaultPortionPreference;
  final bool isVegan;
  final double? remainingCaloriesToday;
  final ValueChanged<MealType>? onMealChanged;
  final PlateDetailedLogCallback? onDetailedConfirm;
  final PlateLogCallback onLogConfirmed;

  static Future<void> show({
    required BuildContext context,
    required FoodItem food,
    required List<PortionUnit> portionUnits,
    required MacroTargets macroTargets,
    DateTime? initialLoggedAt,
    MealType initialMealType = MealType.lunch,
    double initialQuantity = 1.0,
    PortionUnit? initialUnit,
    OilModifier? initialOilModifier,
    String? defaultPortionPreference,
    bool isVegan = false,
    double? remainingCaloriesToday,
    ValueChanged<MealType>? onMealChanged,
    PlateDetailedLogCallback? onDetailedConfirm,
    required PlateLogCallback onLogConfirmed,
  }) {
    return showSiqueSheet(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 640),
      backgroundColor: Colors.transparent,
      builder: (ctx) => PlateServingSheet(
        food: food,
        portionUnits: portionUnits,
        macroTargets: macroTargets,
        initialLoggedAt: initialLoggedAt ?? clock.now(),
        initialMealType: initialMealType,
        initialQuantity: initialQuantity,
        initialUnit: initialUnit,
        initialOilModifier: initialOilModifier,
        defaultPortionPreference: defaultPortionPreference,
        isVegan: isVegan,
        remainingCaloriesToday: remainingCaloriesToday,
        onMealChanged: onMealChanged,
        onDetailedConfirm: onDetailedConfirm,
        onLogConfirmed: onLogConfirmed,
      ),
    );
  }

  @override
  State<PlateServingSheet> createState() => _PlateServingSheetState();
}

class _PlateServingSheetState extends State<PlateServingSheet> {
  late PortionUnit _selectedUnit;
  late MealType _selectedMeal;
  double _quantity = 1.0;
  OilModifier _selectedOil = OilModifier.none;
  late DateTime _loggedAt;
  late TextEditingController _quantityController;
  late FocusNode _quantityFocusNode;
  bool _isSubmitting = false;
  bool _isRaw = false;

  bool get _isGrainOrLentil =>
      PortionConversionService.isEligibleForRawGrainToggle(widget.food);

  bool get _isOilEligible =>
      PortionConversionService.isEligibleForOilModifier(widget.food);

  List<PortionUnit> get _effectiveUnits =>
      PortionConversionService.buildEffectiveUnits(
        widget.food,
        widget.portionUnits,
      );

  static double? _parseQuantity(String text) => QuantityParser.parse(text);
  String _formatQuantity(double q) => QuantityParser.format(q);

  FoodItem get _confirmedFood =>
      PortionConversionService.applyRawConversion(widget.food, isRaw: _isRaw);

  void _onConfirmLog() {
    if (_isSubmitting) return;
    final latestParsed = _parseQuantity(_quantityController.text);
    if (latestParsed != null && latestParsed > 0) {
      _quantity = latestParsed;
    }
    _isSubmitting = true;
    AppHaptics.mediumImpact();
    Navigator.of(context).pop();
    widget.onMealChanged?.call(_selectedMeal);
    if (widget.onDetailedConfirm != null) {
      widget.onDetailedConfirm!(
        food: _confirmedFood,
        unit: _selectedUnit,
        quantity: _quantity,
        oilModifier: _selectedOil,
        mealType: _selectedMeal,
        loggedAt: _loggedAt,
      );
      return;
    }
    widget.onLogConfirmed(
      unit: _selectedUnit,
      quantity: _quantity,
      oilModifier: _selectedOil,
      loggedAt: _loggedAt,
    );
  }

  PortionUnit _resolveInitialUnit() =>
      PortionConversionService.resolveInitialUnit(
        effectiveUnits: _effectiveUnits,
        initialUnit: widget.initialUnit,
        defaultPortionPreference: widget.defaultPortionPreference,
      );

  static const double _maxTotalGrams = 5000.0;

  bool _isGramUnit(PortionUnit unit) =>
      unit.unitName.toLowerCase().contains('gram') || unit.gramsPerUnit <= 1.0;

  double _maxQuantityFor(PortionUnit unit) {
    final g = unit.gramsPerUnit > 0 ? unit.gramsPerUnit : 1.0;
    return (_maxTotalGrams / g).clamp(1.0, _maxTotalGrams);
  }

  double _clampQuantity(double q, PortionUnit unit) {
    final bounded = q.clamp(0.01, _maxQuantityFor(unit));
    return (bounded * 100).roundToDouble() / 100.0;
  }

  void _selectUnit(PortionUnit newUnit) {
    final wasGrams = _isGramUnit(_selectedUnit);
    final nowGrams = _isGramUnit(newUnit);
    double nextQty = _quantity;
    if (wasGrams && !nowGrams) {
      nextQty = 1.0;
    } else if (!wasGrams && nowGrams) {
      nextQty = (_quantity * _selectedUnit.gramsPerUnit).roundToDouble();
    }
    final clamped = _clampQuantity(nextQty, newUnit);
    setState(() {
      _selectedUnit = newUnit;
      _quantity = clamped;
      _quantityController.text = _formatQuantity(_quantity);
    });
  }

  @override
  void initState() {
    super.initState();
    _selectedUnit = _resolveInitialUnit();
    _selectedMeal = widget.initialMealType;
    final rawInitial =
        widget.initialQuantity > 0 ? widget.initialQuantity : 1.0;
    final smartInitial = (widget.initialUnit == null &&
            rawInitial == 1.0 &&
            _isGramUnit(_selectedUnit))
        ? 100.0
        : rawInitial;
    _quantity = _clampQuantity(smartInitial, _selectedUnit);
    _selectedOil = _isOilEligible
        ? (widget.initialOilModifier ?? OilModifier.standard)
        : OilModifier.none;
    _loggedAt = widget.initialLoggedAt;
    _quantityController = TextEditingController(
      text: _formatQuantity(_quantity),
    );
    _quantityFocusNode = FocusNode();
    _quantityFocusNode.addListener(() {
      if (_quantityFocusNode.hasFocus) {
        _quantityController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _quantityController.text.length,
        );
      } else {
        final parsed = _parseQuantity(_quantityController.text);
        if (parsed == null || parsed <= 0) {
          _quantityController.text = _formatQuantity(_quantity);
        } else {
          _quantity = _clampQuantity(parsed, _selectedUnit);
          _quantityController.text = _formatQuantity(_quantity);
        }
      }
    });
  }

  @override
  void dispose() {
    _quantityFocusNode.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  void _setQuantity(double newQ) {
    if (newQ > 0) {
      setState(() {
        _quantity = _clampQuantity(newQ, _selectedUnit);
        _quantityController.text = _formatQuantity(_quantity);
      });
    }
  }

  NutritionalValues get _nutrition =>
      PortionConversionService.calculateAdjustedNutrition(
        food: widget.food,
        unit: _selectedUnit,
        quantity: _quantity,
        oilModifier: _selectedOil,
        isRaw: _isRaw,
      );

  double get _effectiveCalories => math.max(0.0, _nutrition.calories);
  double get _effectiveProtein => math.max(0.0, _nutrition.protein);
  double get _effectiveFat => math.max(0.0, _nutrition.fat);
  double get _effectiveCarbs => math.max(0.0, _nutrition.carbs);

  @override
  Widget build(BuildContext context) {
    final timeStr =
        '${_loggedAt.hour % 12 == 0 ? 12 : _loggedAt.hour % 12}:${_loggedAt.minute.toString().padLeft(2, '0')} ${_loggedAt.hour >= 12 ? 'PM' : 'AM'}';

    // Calculate caloric percentage macro contribution (4P, 4C, 9F)
    final proteinKcal = _effectiveProtein * 4.0;
    final carbsKcal = _effectiveCarbs * 4.0;
    final fatKcal = _effectiveFat * 9.0;
    final totalMacroKcal = proteinKcal + carbsKcal + fatKcal;
    final proteinPct = totalMacroKcal > 0
        ? ((proteinKcal / totalMacroKcal) * 100).round()
        : 0;
    final carbsPct = totalMacroKcal > 0
        ? ((carbsKcal / totalMacroKcal) * 100).round()
        : 0;
    final fatPct = totalMacroKcal > 0
        ? ((fatKcal / totalMacroKcal) * 100).round()
        : 0;

    // Target Impact percentages
    final targetCalPct = widget.macroTargets.targetCalories > 0
        ? ((_effectiveCalories / widget.macroTargets.targetCalories) * 100)
            .round()
        : 0;
    final targetProteinPct = widget.macroTargets.targetProteinGrams > 0
        ? ((_effectiveProtein / widget.macroTargets.targetProteinGrams) * 100)
            .round()
        : 0;
    final targetFatPct = widget.macroTargets.targetFatGrams > 0
        ? ((_effectiveFat / widget.macroTargets.targetFatGrams) * 100).round()
        : 0;
    final targetCarbsPct = widget.macroTargets.targetCarbsGrams > 0
        ? ((_effectiveCarbs / widget.macroTargets.targetCarbsGrams) * 100)
            .round()
        : 0;

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final remainingKcal = widget.remainingCaloriesToday != null
        ? (widget.remainingCaloriesToday! - _effectiveCalories)
        : (widget.macroTargets.targetCalories - _effectiveCalories);
    final isOverBudget = remainingKcal < 0;
    final budgetText = isOverBudget
        ? '+${(-remainingKcal).round()} kcal over today'
        : '${remainingKcal.round()} kcal left today';
    final budgetColor =
        isOverBudget ? context.sc.calmOverBudget : context.sc.textSecondary;

    final isGrams = _selectedUnit.unitName.toLowerCase().contains('gram') ||
        _selectedUnit.gramsPerUnit == 1.0;
    final presets = isGrams
        ? const [50.0, 100.0, 150.0, 200.0]
        : const [0.5, 1.0, 1.5, 2.0];

    return Container(
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: context.sc.cardBorder, width: 0.8),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight:
                  ((MediaQuery.sizeOf(context).height - bottomInset) * 0.90)
                      .clamp(240.0, MediaQuery.sizeOf(context).height * 0.88),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top Bar: Drag Pill, Close X, Timestamp, Meal Selector
                        const SiqueSheetGrabber(
                            margin: EdgeInsets.only(bottom: 8)),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              tooltip: 'Close',
                              icon: const Icon(Icons.close_rounded, size: 24),
                              color: context.sc.textSecondary,
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              onPressed: () => Navigator.pop(context),
                            ),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  timeStr,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: context.sc.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: PopupMenuButton<MealType>(
                                  initialValue: _selectedMeal,
                                  tooltip: 'Select meal',
                                  color: context.sc.cardElevated,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppRadii.lgBorderRadius,
                                    side: BorderSide(
                                        color: context.sc.cardBorder),
                                  ),
                                  onSelected: (meal) {
                                    AppHaptics.selectionClick();
                                    setState(() => _selectedMeal = meal);
                                  },
                                  itemBuilder: (context) =>
                                      MealType.values.map((meal) {
                                    return PopupMenuItem(
                                      value: meal,
                                      child: Text(
                                        meal.displayName,
                                        style: TextStyle(
                                          color: _selectedMeal == meal
                                              ? context.sc.textPrimary
                                              : context.sc.textSecondary,
                                          fontWeight: _selectedMeal == meal
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                  child: Semantics(
                                    button: true,
                                    hint:
                                        'Double tap to change meal slot, currently set to ${_selectedMeal.displayName}',
                                    child: Container(
                                      constraints:
                                          const BoxConstraints(minHeight: 48),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: context.sc.cardElevated,
                                        borderRadius: AppRadii.mdBorderRadius,
                                        border: Border.all(
                                            color: context.sc.cardBorder,
                                            width: 0.8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            _selectedMeal.displayName,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: context.sc.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.arrow_drop_down_rounded,
                                            size: 18,
                                            color: context.sc.textSecondary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 8),

                        // Food Header Summary
                        PlateHeaderSummary(
                          food: widget.food,
                          effectiveCalories: _effectiveCalories,
                          budgetText: budgetText,
                          budgetColor: budgetColor,
                        ),

                        const SizedBox(height: 16),

                        // Macro Percentage Badges (Protein · Carbs · Fat)
                        Row(
                          children: [
                            Expanded(
                                child: PlateMacroPill(
                                    label: 'Protein',
                                    grams: _effectiveProtein,
                                    percentage: proteinPct,
                                    color: context.sc.protein)),
                            const SizedBox(width: 8),
                            Expanded(
                                child: PlateMacroPill(
                                    label: 'Carbs',
                                    grams: _effectiveCarbs,
                                    percentage: carbsPct,
                                    color: context.sc.carbs)),
                            const SizedBox(width: 8),
                            Expanded(
                                child: PlateMacroPill(
                                    label: 'Fat',
                                    grams: _effectiveFat,
                                    percentage: fatPct,
                                    color: context.sc.fat)),
                          ],
                        ),

                        const SizedBox(height: 20),
                        Divider(color: context.sc.cardBorder),
                        const SizedBox(height: 16),

                        // Quantity & Portion Unit Selector
                        Text(
                          'SERVING SIZE',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: context.sc.textSecondary,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 12),

                        IndianServingChips(
                          selectedUnit: _selectedUnit,
                          availableUnits: _effectiveUnits,
                          onUnitSelected: _selectUnit,
                        ),

                        // 1-Tap Preset Quantity Pills
                        PlatePresetRow(
                          presets: presets,
                          currentQuantity: _quantity,
                          isGrams: isGrams,
                          onSelect: _setQuantity,
                        ),
                        const SizedBox(height: 12),

                        PlateQuantityAndUnitRow(
                          quantity: _quantity,
                          quantityController: _quantityController,
                          quantityFocusNode: _quantityFocusNode,
                          selectedUnit: _selectedUnit,
                          effectiveUnits: _effectiveUnits,
                          onSetQuantity: _setQuantity,
                          onParsedQuantity: (val) => setState(
                            () =>
                                _quantity = _clampQuantity(val, _selectedUnit),
                          ),
                          onUnitChanged: _selectUnit,
                        ),
                        const SizedBox(height: 12),
                        SiqueMathKeyboardBar(
                          controller: _quantityController,
                          onEvaluated: (val) => _setQuantity(val),
                        ),
                        if (_isGrainOrLentil || _isOilEligible) ...[
                          const SizedBox(height: 20),
                          Divider(color: context.sc.cardBorder),
                          const SizedBox(height: 16),

                          // Secondary Modifiers (Prep State & Oil Modifier)
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: context.sc.cardElevated,
                              borderRadius: AppRadii.mdBorderRadius,
                              border: Border.all(
                                color: context.sc.cardBorder,
                                width: 0.8,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_isGrainOrLentil) ...[
                                  PreparationStateSelector(
                                    isRaw: _isRaw,
                                    onChanged: (raw) =>
                                        setState(() => _isRaw = raw),
                                  ),
                                  if (_isOilEligible)
                                    const SizedBox(height: 12),
                                ],
                                if (_isOilEligible)
                                  PlateOilModifierSelector(
                                    selectedOil: _selectedOil,
                                    isVegan: widget.isVegan,
                                    onSelected: (oil) =>
                                        setState(() => _selectedOil = oil),
                                  ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),
                        Divider(color: context.sc.cardBorder),
                        const SizedBox(height: 14),

                        PlateTargetImpactSection(
                          targetCalPct: targetCalPct,
                          targetProteinPct: targetProteinPct,
                          targetFatPct: targetFatPct,
                          targetCarbsPct: targetCarbsPct,
                        ),

                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),

                // Sticky Bottom CTA Bar
                SiqueFrostedChrome(
                  showTopBorder: true,
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: SiqueBouncy(
                      scaleDown: 0.97,
                      onTap: _onConfirmLog,
                      child: Semantics(
                        button: true,
                        label:
                            'Add to Plate, ${_effectiveCalories.round()} calories to ${_selectedMeal.displayName}',
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: context.sc.buttonBackground,
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Add to Plate',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: context.sc.buttonText,
                                  ),
                                ),
                                Text(
                                  '${_effectiveCalories.round()} kcal to ${_selectedMeal.displayName}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: context.sc.buttonText
                                        .withValues(alpha: 0.78),
                                  ),
                                ),
                              ],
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
        ),
      ),
    );
  }
}
