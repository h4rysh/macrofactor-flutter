import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/utils/quantity_parser.dart';
import 'package:sique/presentation/widgets/food/sique_math_keyboard.dart';
import 'package:sique/presentation/widgets/plate_metric_dials.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

/// Quantity stepper, numeric input field, and portion unit dropdown row
/// extracted from [PlateServingSheet].
class PlateQuantityAndUnitRow extends StatelessWidget {
  const PlateQuantityAndUnitRow({
    super.key,
    required this.quantity,
    required this.quantityController,
    required this.quantityFocusNode,
    required this.selectedUnit,
    required this.effectiveUnits,
    required this.onSetQuantity,
    required this.onParsedQuantity,
    required this.onUnitChanged,
  });

  final double quantity;
  final TextEditingController quantityController;
  final FocusNode quantityFocusNode;
  final PortionUnit selectedUnit;
  final List<PortionUnit> effectiveUnits;
  final ValueChanged<double> onSetQuantity;
  final ValueChanged<double> onParsedQuantity;
  final ValueChanged<PortionUnit> onUnitChanged;

  @override
  Widget build(BuildContext context) {
    final isGrams =
        selectedUnit.unitName.toLowerCase().contains('gram') ||
        selectedUnit.gramsPerUnit == 1.0;
    final step = isGrams ? 10.0 : 0.5;
    final minQty = isGrams ? 5.0 : 0.25;
    final stepLabel = isGrams ? '10' : '0.5';

    return Row(
      children: [
        Container(
          decoration: BoxDecoration(
            color: context.sc.cardElevated,
            borderRadius: AppRadii.lgBorderRadius,
            border: Border.all(color: context.sc.cardBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                button: true,
                label: 'Decrease quantity by $stepLabel',
                child: SiqueBouncy(
                  key: const Key('plate_serving_decrement_btn'),
                  scaleDown: 0.88,
                  onTap: () {
                    final current =
                        QuantityParser.parse(quantityController.text) ??
                        quantity;
                    final next = current - step;
                    if (next >= minQty) {
                      onSetQuantity(next);
                    } else if (current > minQty) {
                      onSetQuantity(minQty);
                    }
                  },
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.remove,
                      size: 18,
                      color: context.sc.textPrimary,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 72,
                child: Semantics(
                  label: 'Serving quantity',
                  hint: 'Enter quantity or serving amount',
                  child: TextFormField(
                    key: const Key('plate_serving_numeric_field'),
                    focusNode: quantityFocusNode,
                    controller: quantityController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.done,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.sc.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'[\d.,+\-*/ ]'),
                      ),
                      LengthLimitingTextInputFormatter(12),
                    ],
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'Qty',
                      constraints: BoxConstraints(minHeight: 48),
                      contentPadding: EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 6,
                      ),
                      border: InputBorder.none,
                    ),
                    onChanged: (val) {
                      final parsed =
                          QuantityParser.parse(val) ??
                          SiqueMathEvaluator.evaluate(val);
                      if (parsed != null && parsed > 0) {
                        onParsedQuantity(parsed);
                      }
                    },
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: 'Increase quantity by $stepLabel',
                child: SiqueBouncy(
                  key: const Key('plate_serving_increment_btn'),
                  scaleDown: 0.88,
                  onTap: () {
                    final current =
                        QuantityParser.parse(quantityController.text) ??
                        quantity;
                    onSetQuantity(current + step);
                  },
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.add,
                      size: 18,
                      color: context.sc.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: context.sc.cardElevated,
              borderRadius: AppRadii.lgBorderRadius,
              border: Border.all(color: context.sc.cardBorder),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<PortionUnit>(
                value: effectiveUnits.contains(selectedUnit)
                    ? selectedUnit
                    : effectiveUnits.first,
                dropdownColor: context.sc.cardSurface,
                isExpanded: true,
                icon: Icon(
                  Icons.arrow_drop_down_rounded,
                  color: context.sc.textSecondary,
                ),
                items: effectiveUnits.map((u) {
                  final unitName = u.unitName;
                  final isGramUnit =
                      unitName.toLowerCase() == 'grams' ||
                      u.gramsPerUnit <= 1.0;
                  final hasInlineWeight = RegExp(
                    r'\(\s*\d+(?:\.\d+)?\s*(?:g|gm|gms|ml)\s*\)',
                    caseSensitive: false,
                  ).hasMatch(unitName);
                  final displayLabel = (isGramUnit || hasInlineWeight)
                      ? unitName
                      : '$unitName (${u.gramsPerUnit.round()}g)';
                  return DropdownMenuItem(
                    value: u,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        displayLabel,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: context.sc.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (u) {
                  if (u != null) {
                    AppHaptics.selectionClick();
                    onUnitChanged(u);
                  }
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Four-dial daily macro target impact section for [PlateServingSheet].
class PlateTargetImpactSection extends StatelessWidget {
  const PlateTargetImpactSection({
    super.key,
    required this.targetCalPct,
    required this.targetProteinPct,
    required this.targetFatPct,
    required this.targetCarbsPct,
  });

  final int targetCalPct;
  final int targetProteinPct;
  final int targetFatPct;
  final int targetCarbsPct;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'IMPACT ON TARGETS',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: context.sc.textSecondary,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Expanded(
              child: PlateTargetDial(
                label: 'Calories',
                percentage: targetCalPct,
                color: context.sc.calories,
              ),
            ),
            Expanded(
              child: PlateTargetDial(
                label: 'Protein',
                percentage: targetProteinPct,
                color: context.sc.protein,
              ),
            ),
            Expanded(
              child: PlateTargetDial(
                label: 'Carbs',
                percentage: targetCarbsPct,
                color: context.sc.carbs,
              ),
            ),
            Expanded(
              child: PlateTargetDial(
                label: 'Fat',
                percentage: targetFatPct,
                color: context.sc.fat,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
