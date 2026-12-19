import 'package:flutter/material.dart';
import '../../domain/models/food_models.dart';
import '../../domain/models/oil_modifier_display.dart';
import '../theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

/// Micro pill component displaying macro contribution grams and percentage.
class PlateMacroPill extends StatelessWidget {
  const PlateMacroPill({
    super.key,
    required this.label,
    required this.grams,
    required this.percentage,
    required this.color,
  });

  final String label;
  final double grams;
  final int percentage;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.sc.cardElevated,
        borderRadius: AppRadii.mdBorderRadius,
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: color.withAlpha(50),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '$percentage%',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${grams.toStringAsFixed(1)}g ${label.isNotEmpty ? label[0] : ''}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: context.sc.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Circular dial badge indicating a food's percentage impact on daily macro targets.
class PlateTargetDial extends StatelessWidget {
  const PlateTargetDial({
    super.key,
    required this.label,
    required this.percentage,
    required this.color,
  });

  final String label;
  final int percentage;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              ExcludeSemantics(
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: RepaintBoundary(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: MediaQuery.disableAnimationsOf(context)
                            ? (percentage / 100).clamp(0.0, 1.0)
                            : 0.0,
                        end: (percentage / 100).clamp(0.0, 1.0),
                      ),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : AppMotion.barFill,
                      curve: AppMotion.stitchEaseOut,
                      builder: (context, value, _) {
                        return CircularProgressIndicator(
                          value: value,
                          strokeWidth: 4,
                          strokeCap: StrokeCap.round,
                          backgroundColor: context.sc.cardBorder,
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                        );
                      },
                    ),
                  ),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$percentage%',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: context.sc.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: context.sc.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal preset quantity selector row for plate serving sheet.
class PlatePresetRow extends StatelessWidget {
  const PlatePresetRow({
    super.key,
    required this.presets,
    required this.currentQuantity,
    required this.isGrams,
    required this.onSelect,
  });

  final List<double> presets;
  final double currentQuantity;
  final bool isGrams;
  final ValueChanged<double> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: presets.map((preset) {
          final isSelected = (currentQuantity - preset).abs() < 0.05;
          final label = isGrams
              ? '${preset.toInt()}g'
              : (preset.truncateToDouble() == preset
                  ? preset.toInt().toString()
                  : preset.toString());
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SiqueBouncy(
              scaleDown: 0.92,
              haptic: SiqueHaptic.selection,
              onTap: () => onSelect(preset),
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppMotion.micro,
                curve: AppMotion.stitchEaseOut,
                constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                alignment: Alignment.center,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? context.sc.buttonBackground
                      : context.sc.cardElevated,
                  borderRadius: AppRadii.mdBorderRadius,
                  border: Border.all(
                    color: isSelected
                        ? context.sc.buttonBackground
                        : context.sc.cardBorder,
                    width: 0.8,
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isSelected
                        ? context.sc.buttonText
                        : context.sc.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Horizontal cooking oil / ghee modifier selector row.
class PlateOilModifierSelector extends StatelessWidget {
  const PlateOilModifierSelector({
    super.key,
    required this.selectedOil,
    required this.onSelected,
    this.isVegan = false,
  });

  final OilModifier selectedOil;
  final ValueChanged<OilModifier> onSelected;
  final bool isVegan;

  @override
  Widget build(BuildContext context) {
    final fatLabel = OilModifierDisplay.fatMedium(isVegan, capitalize: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isVegan ? '1-TAP OIL MODIFIER' : '1-TAP OIL / GHEE MODIFIER',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: context.sc.textSecondary,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          OilModifierDisplay.getTierSubtitle(selectedOil, isVegan: isVegan),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: context.sc.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: OilModifierDisplay.canonicalTiers.map((oil) {
              final isSelected = selectedOil == oil;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Semantics(
                  inMutuallyExclusiveGroup: true,
                  selected: isSelected,
                  button: true,
                  label:
                      '${OilModifierDisplay.getTierLabel(oil, isVegan: isVegan)} $fatLabel',
                  child: SiqueBouncy(
                    scaleDown: 0.94,
                    haptic: SiqueHaptic.selection,
                    onTap: () => onSelected(oil),
                    child: AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : AppMotion.normal,
                      curve: Curves.easeOutCubic,
                      constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? context.sc.activeBlue.withValues(alpha: 0.18)
                            : context.sc.cardElevated,
                        borderRadius: AppRadii.mdBorderRadius,
                        border: Border.all(
                          color: isSelected
                              ? context.sc.activeBlue
                              : context.sc.cardBorder,
                          width: isSelected ? 1.4 : 1.0,
                        ),
                      ),
                      child: Text(
                        OilModifierDisplay.getTierLabel(oil, isVegan: isVegan),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected
                              ? context.sc.textPrimary
                              : context.sc.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
