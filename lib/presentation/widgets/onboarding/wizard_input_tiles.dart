import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Reusable selection card for onboarding wizard.
class WizardSelectionCard extends StatelessWidget {
  const WizardSelectionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SiqueTonalCard(
      onTap: () {
        AppHaptics.selectionClick();
        onTap();
      },
      backgroundColor: selected
          ? accentColor.withValues(alpha: 0.12)
          : context.sc.cardSurface,
      border: Border.all(
        color: selected ? accentColor : context.sc.cardBorder,
        width: selected ? 1.5 : 1,
      ),
      borderRadius: BorderRadius.circular(16),
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: selected
                  ? accentColor.withValues(alpha: 0.25)
                  : context.sc.cardElevated,
              borderRadius: AppRadii.mdBorderRadius,
            ),
            child: Icon(
              icon,
              color: selected ? accentColor : context.sc.textSecondary,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: selected ? accentColor : context.sc.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: context.sc.textSecondary,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          if (selected)
            Icon(Icons.check_circle_rounded, color: accentColor, size: 20),
        ],
      ),
    );
  }
}

/// Slider tile with live value preview for physical metrics and pacing.
class WizardSliderTile extends StatelessWidget {
  const WizardSliderTile({
    super.key,
    required this.title,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    this.hapticStep = 1.0,
    required this.onChanged,
  });

  final String title;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final double hapticStep;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: context.sc.cardBorder, width: 1),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: context.sc.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    valueText,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.sc.calories,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            activeColor: context.sc.calories,
            inactiveColor: context.sc.cardBorder,
            onChanged: (newVal) {
              if ((newVal / hapticStep).round() !=
                  (value / hapticStep).round()) {
                AppHaptics.selectionClick();
              }
              onChanged(newVal);
            },
          ),
        ],
      ),
    );
  }
}

/// Large choice chip for binary selections like Sex.
class WizardChoiceChip extends StatelessWidget {
  const WizardChoiceChip({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: () {
        AppHaptics.selectionClick();
        onTap();
      },
      child: GestureDetector(
        onTap: () {
          AppHaptics.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: selected
                ? context.sc.calories.withValues(alpha: 0.15)
                : context.sc.cardSurface,
            borderRadius: AppRadii.lgBorderRadius,
            border: Border.all(
              color: selected ? context.sc.calories : context.sc.cardBorder,
              width: 1.5,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    color: selected
                        ? context.sc.calories
                        : context.sc.textSecondary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? context.sc.calories
                          : context.sc.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact choice chip for multi-option categories like dietary preference.
class WizardSmallChoiceChip extends StatelessWidget {
  const WizardSmallChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: () {
        AppHaptics.selectionClick();
        onTap();
      },
      child: GestureDetector(
        onTap: () {
          AppHaptics.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? context.sc.calories.withValues(alpha: 0.15)
                : context.sc.cardSurface,
            borderRadius: AppRadii.mdBorderRadius,
            border: Border.all(
              color: selected ? context.sc.calories : context.sc.cardBorder,
              width: 1,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color:
                    selected ? context.sc.calories : context.sc.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Macro badge tile displaying macro breakdown with subtle border.
class WizardMacroBadge extends StatelessWidget {
  const WizardMacroBadge({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.sc.cardElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.sc.cardBorder, width: 1),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: context.sc.textSecondary,
          ),
        ),
      ),
    );
  }
}
