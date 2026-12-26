import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

/// MacroFactor-parity Quick-Add Macros sheet (direct P/C/F/kcal entry without creating a food).
class QuickAddMacrosSheet extends ConsumerStatefulWidget {
  const QuickAddMacrosSheet({
    super.key,
    required this.date,
    required this.mealType,
    required this.loggedAt,
  });

  final DateTime date;
  final MealType mealType;
  final DateTime loggedAt;

  static Future<void> show(
    BuildContext context, {
    required DateTime date,
    MealType mealType = MealType.snacks,
    DateTime? loggedAt,
  }) {
    return showSiqueSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 640),
      backgroundColor: context.sc.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => QuickAddMacrosSheet(
        date: date,
        mealType: mealType,
        loggedAt: loggedAt ?? clock.now(),
      ),
    );
  }

  @override
  ConsumerState<QuickAddMacrosSheet> createState() =>
      _QuickAddMacrosSheetState();
}

class _QuickAddMacrosSheetState extends ConsumerState<QuickAddMacrosSheet> {
  final _nameCtrl = TextEditingController();
  final _kcalCtrl = TextEditingController();
  final _protCtrl = TextEditingController();
  final _carbCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();
  late MealType _selectedMeal;
  bool _userEditedCalories = false;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _selectedMeal = widget.mealType;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _kcalCtrl.dispose();
    _protCtrl.dispose();
    _carbCtrl.dispose();
    _fatCtrl.dispose();
    super.dispose();
  }

  double? _parseNum(String raw) =>
      double.tryParse(raw.trim().replaceAll(',', '.'));

  void _recalcKcalIfAuto() {
    if (!_userEditedCalories) {
      final p = _parseNum(_protCtrl.text) ?? 0;
      final c = _parseNum(_carbCtrl.text) ?? 0;
      final f = _parseNum(_fatCtrl.text) ?? 0;
      final est = (p * 4) + (c * 4) + (f * 9);
      if (est > 0) {
        _kcalCtrl.text = est.round().toString();
      } else {
        _kcalCtrl.clear();
      }
    }
    setState(() {});
  }

  String? get _macroMismatchWarning {
    final p = _parseNum(_protCtrl.text) ?? 0.0;
    final c = _parseNum(_carbCtrl.text) ?? 0.0;
    final f = _parseNum(_fatCtrl.text) ?? 0.0;
    final kcal = _parseNum(_kcalCtrl.text);
    if (kcal == null || kcal <= 0 || p < 0 || c < 0 || f < 0) return null;
    final macroKcal = (p * 4) + (c * 4) + (f * 9);
    if (macroKcal <= 0) return null;
    final diff = (kcal - macroKcal).abs();
    if (diff > 25 && (diff / macroKcal) > 0.20) {
      return 'Entered kcal differs from macros (~${macroKcal.round()} kcal). You can still log it.';
    }
    return null;
  }

  void _submit() {
    final p = _parseNum(_protCtrl.text) ?? 0.0;
    final c = _parseNum(_carbCtrl.text) ?? 0.0;
    final f = _parseNum(_fatCtrl.text) ?? 0.0;
    final kcal = _parseNum(_kcalCtrl.text) ?? ((p * 4) + (c * 4) + (f * 9));
    if (kcal < 0 || p < 0 || c < 0 || f < 0) {
      setState(() {
        _validationError = 'Calories and macros cannot be negative.';
      });
      return;
    }
    if (kcal <= 0 && p <= 0 && c <= 0 && f <= 0) {
      AppSounds.errorKnock();
      setState(() {
        _validationError =
            'Enter at least one positive value for calories or macros.';
      });
      return;
    }
    if (kcal > 10000 || p > 1000 || c > 1000 || f > 1000) {
      AppSounds.errorKnock();
      setState(() {
        _validationError =
            'Enter realistic values (max 10,000 kcal and 1,000g per macro).';
      });
      return;
    }
    if (_validationError != null) {
      setState(() => _validationError = null);
    }

    final label = _nameCtrl.text.trim().isEmpty
        ? 'Quick Add Macros'
        : _nameCtrl.text.trim();
    final nowMs = ref.read(clockProvider)().millisecondsSinceEpoch;
    final id = -nowMs;
    final virtualFood = FoodItem(
      id: id,
      uuid: 'quick_$nowMs',
      name: label,
      category: 'Quick Add',
      region: 'Custom',
      caloriesPer100g: kcal,
      proteinPer100g: p,
      carbsPer100g: c,
      fatPer100g: f,
      fiberPer100g: 0.0,
      iconSvg: 'i2.svg',
      source: 'QUICK_ADD',
      aliases: 'quick add',
    );
    final unit = PortionUnit(
      id: 0,
      foodId: id,
      unitName: 'serving',
      gramsPerUnit: 100.0,
      isDefault: true,
    );
    ref.read(dailyFoodLogsProvider.notifier).addEntry(
          food: virtualFood,
          portionUnit: unit,
          quantity: 1.0,
          mealType: _selectedMeal,
          oilModifier: OilModifier.none,
          loggedAt: widget.loggedAt,
        );
    AppFeedback.playPair(
      haptic: SiqueHaptic.success,
      sound: SiqueSound.logFood,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(20, 10, 20, bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 10)),
              Text(
                'Quick Add Macros',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textPrimary,
                ),
              ),
              if (_validationError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _validationError!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: context.sc.errorText,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: MealType.values.map((meal) {
                    final selected = _selectedMeal == meal;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        key: Key('quick_add_meal_${meal.name}'),
                        label: Text(meal.displayName),
                        selected: selected,
                        checkmarkColor: context.sc.buttonText,
                        labelStyle: TextStyle(
                          color: selected
                              ? context.sc.buttonText
                              : context.sc.textPrimary,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                        onSelected: (_) {
                          AppHaptics.selectionClick();
                          setState(() => _selectedMeal = meal);
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('quick_add_name_field'),
                controller: _nameCtrl,
                inputFormatters: [LengthLimitingTextInputFormatter(80)],
                decoration: const InputDecoration(
                  labelText: 'Label (optional)',
                  hintText: 'e.g., Chicken Shawarma',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _protCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [LengthLimitingTextInputFormatter(6)],
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Protein',
                        suffixText: 'g',
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      ),
                      onChanged: (_) => _recalcKcalIfAuto(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _carbCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [LengthLimitingTextInputFormatter(6)],
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Carbs',
                        suffixText: 'g',
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      ),
                      onChanged: (_) => _recalcKcalIfAuto(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _fatCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [LengthLimitingTextInputFormatter(6)],
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Fat',
                        suffixText: 'g',
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      ),
                      onChanged: (_) => _recalcKcalIfAuto(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('quick_add_kcal_field'),
                controller: _kcalCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [LengthLimitingTextInputFormatter(7)],
                style: const TextStyle(
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
                decoration: const InputDecoration(labelText: 'Calories (kcal)'),
                onChanged: (val) {
                  setState(() {
                    _userEditedCalories = val.trim().isNotEmpty;
                  });
                },
              ),
              if (_macroMismatchWarning case final warning?) ...[
                const SizedBox(height: 8),
                Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(
                    warning,
                    key: const Key('quick_add_macro_mismatch_warning'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: context.sc.warning,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.sc.buttonBackground,
                  foregroundColor: context.sc.buttonText,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text(
                  'Log Macros',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
