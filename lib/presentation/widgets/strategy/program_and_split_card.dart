import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/algorithms/macro_allocation_service.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/onboarding/strategy_setup_wizard.dart';
import 'package:sique/presentation/theme/tokens/app_colors.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_spacing.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';
import 'package:sique/presentation/widgets/strategy/collaborative_macro_editor_sheet.dart';
import 'package:sique/presentation/widgets/strategy/seven_day_distribution_chart.dart';
import 'package:sique/presentation/widgets/strategy/strategy_preferences_sheet.dart';

/// Card 2 of the minimal 3-card Strategy Hub: displays current daily macro split
/// (P/C/F/kcal), embedded Planned-vs-Logged [SevenDayDistributionChart] with
/// wildcard-safe `Rebalance Week`, active Diet & Allergies summary, and edit/reset
/// triggers.
class ProgramAndSplitCard extends ConsumerWidget {
  const ProgramAndSplitCard({
    super.key,
    this.onEditSplit,
    this.onEditDietAndAllergies,
  });

  final VoidCallback? onEditSplit;
  final VoidCallback? onEditDietAndAllergies;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final program = ref.watch(weeklyMacroProgramProvider);
    final expenditure = ref.watch(expenditureStateProvider);
    final profile = ref.watch(userProfileProvider);

    final daysCount = program.days.isNotEmpty ? program.days.length : 1;
    final fallbackMacros = program.days.isEmpty
        ? MacroAllocationService.computeFallbackMacros(
            calories: program.dailyAverageCalories,
            weightKg: profile.currentWeightKg,
            style: program.style,
            proteinPref: profile.proteinPreference,
          )
        : null;
    final avgProtein = program.days.isNotEmpty
        ? program.days.fold<double>(0.0, (s, d) => s + d.proteinGrams) /
            daysCount
        : fallbackMacros!.proteinGrams;
    final avgFat = program.days.isNotEmpty
        ? program.days.fold<double>(0.0, (s, d) => s + d.fatGrams) / daysCount
        : fallbackMacros!.fatGrams;
    final avgCarbs = program.days.isNotEmpty
        ? program.days.fold<double>(0.0, (s, d) => s + d.carbsGrams) / daysCount
        : fallbackMacros!.carbsGrams;

    final deficitSurplus =
        program.dailyAverageCalories - expenditure.expenditureKcal;
    final isDeficit = deficitSurplus < -15;
    final isSurplus = deficitSurplus > 15;

    final deficitText = isDeficit
        ? '${deficitSurplus.abs().round()} kcal deficit'
        : isSurplus
            ? '+${deficitSurplus.round()} kcal surplus'
            : 'Energy balance';

    final openEditSplit = onEditSplit ??
        () {
          if (program.mode == ProgramMode.coached) {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const StrategySetupWizard()),
            );
          } else {
            CollaborativeMacroEditorSheet.show(context, mode: program.mode);
          }
        };

    final openDietAndAllergies =
        onEditDietAndAllergies ?? () => StrategyPreferencesSheet.show(context);

    final sortedAllergies = profile.allergies.toList()..sort();

    return SiqueTonalCard(
      borderRadius: AppRadii.cardLarge,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Mode / Style Badges + Edit Split Action
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _ProgramBadge(
                      label: program.mode.displayName.toUpperCase(),
                      color: AppColors.caloriesSecondary,
                    ),
                    _ProgramBadge(
                      label: program.style.displayName.toUpperCase(),
                      color: AppColors.activeBlueText,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              SiqueBouncy(
                key: const Key('program_edit_split_btn'),
                semanticLabel: 'Edit Macro Split',
                onTap: openEditSplit,
                child: Container(
                  constraints:
                      const BoxConstraints(minWidth: 44, minHeight: 44),
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.cardElevated,
                    borderRadius: AppRadii.mdBorderRadius,
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.tune_rounded,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // 2. Daily Average Calorie Target + Deficit/Surplus Chip
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${program.dailyAverageCalories.round()}',
                      style: AppTypography.numericDisplay.copyWith(
                        color: AppColors.calories,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const Text(
                      'kcal / day avg',
                      style: AppTypography.bodyMedium,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: isDeficit
                      ? AppColors.calories.withValues(alpha: 0.14)
                      : isSurplus
                          ? AppColors.carbs.withValues(alpha: 0.14)
                          : AppColors.cardElevated,
                  borderRadius: AppRadii.smBorderRadius,
                ),
                child: Text(
                  deficitText,
                  style: AppTypography.labelMedium.copyWith(
                    color: isDeficit
                        ? AppColors.caloriesSecondary
                        : isSurplus
                            ? AppColors.carbs
                            : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // 3. Macro Split Pills (P / F / C)
          Row(
            children: [
              _MacroPill(
                label: 'PROTEIN',
                grams: '${avgProtein.round()}g',
                color: AppColors.protein,
              ),
              const SizedBox(width: AppSpacing.sm),
              _MacroPill(
                label: 'FAT',
                grams: '${avgFat.round()}g',
                color: AppColors.fat,
              ),
              const SizedBox(width: AppSpacing.sm),
              _MacroPill(
                label: 'CARBS',
                grams: '${avgCarbs.round()}g',
                color: AppColors.carbs,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          const Divider(color: AppColors.cardBorder, height: 1),
          const SizedBox(height: AppSpacing.lg),

          // 4. Embedded 7-Day Planned-vs-Logged Chart with Rebalance Week
          const SevenDayDistributionChart(embedded: true),
          const SizedBox(height: AppSpacing.lg),
          const Divider(color: AppColors.cardBorder, height: 1),
          const SizedBox(height: AppSpacing.md),

          // 5. Active Diet & Allergies Summary + Edit Diet & Allergies / Preferences CTA
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _ProgramBadge(
                label: StrategyPreferencesSection.dietDisplayName(
                    profile.dietType),
                color: AppColors.expenditure,
              ),
              if (sortedAllergies.isEmpty)
                const _ProgramBadge(
                  label: 'No Allergies',
                  color: AppColors.textMuted,
                )
              else
                for (final allergen in sortedAllergies)
                  _ProgramBadge(
                    label:
                        'No ${AllergyFilterChips.labelForAllergen(allergen)}',
                    color: AppColors.protein,
                  ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SiqueBouncy(
            key: const Key('program_edit_diet_allergies_btn'),
            semanticLabel: 'Edit Diet and Allergies',
            onTap: openDietAndAllergies,
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: AppColors.cardElevated,
                borderRadius: AppRadii.mdBorderRadius,
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.restaurant_menu_rounded,
                    size: 16,
                    color: AppColors.activeBlueText,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      'Edit Diet & Allergies',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLarge.copyWith(
                        fontSize: 13,
                        color: AppColors.textPrimary,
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
}

class _ProgramBadge extends StatelessWidget {
  const _ProgramBadge({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadii.smBorderRadius,
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Text(
        label,
        style: AppTypography.labelSmall.copyWith(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _MacroPill extends StatelessWidget {
  const _MacroPill({
    required this.label,
    required this.grams,
    required this.color,
  });

  final String label;
  final String grams;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.sm + 2,
          horizontal: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: AppRadii.mdBorderRadius,
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Text(
                label,
                style: AppTypography.labelSmall.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                grams,
                style: AppTypography.numericSmall.copyWith(
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
