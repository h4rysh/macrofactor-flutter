import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/profile_targets_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/utils/unit_formatter.dart';
import 'package:sique/presentation/widgets/sique_badge.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Section 5: Physical Stats & Targets overview card.
class PhysicalStatsSummaryCard extends ConsumerWidget {
  const PhysicalStatsSummaryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final profile = ref.watch(userProfileProvider);
    final macroTarget = ref.watch(dailyMacroTargetProvider);
    final useImperial = ref.watch(useImperialUnitsProvider);

    return SiqueTonalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.accessibility_new_rounded,
                    size: 18,
                    color: sc.trendWeight,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Physical Stats & Targets',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: sc.textPrimary,
                    ),
                  ),
                ],
              ),
              SiqueBouncy(
                key: const Key('physical_stats_edit_btn'),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ProfileTargetsScreen(),
                    ),
                  );
                },
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(minWidth: 44, minHeight: 44),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'Edit',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: sc.activeBlueText,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 11,
                        color: sc.activeBlueText,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildMetricCol(
                  sc,
                  'Current Weight',
                  UnitFormatter.formatWeight(
                    profile.currentWeightKg,
                    useLbs: useImperial,
                  ),
                ),
              ),
              Expanded(
                child: _buildMetricCol(
                  sc,
                  'Target Weight',
                  UnitFormatter.formatWeight(
                    profile.targetWeightKg,
                    useLbs: useImperial,
                  ),
                ),
              ),
              Expanded(
                child: _buildMetricCol(
                  sc,
                  'Height',
                  UnitFormatter.formatHeight(
                    profile.heightCm,
                    useImperial: useImperial,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              SiqueBadge(
                label: profile.goalType.displayName,
                color: sc.activeBlue,
              ),
              SiqueBadge(
                label:
                    '${profile.weeklyRateOfChangePct >= 0 ? "+" : ""}${profile.weeklyRateOfChangePct.toStringAsFixed(2)}% / wk',
                color: sc.trendWeight,
              ),
              SiqueBadge(
                label: profile.proteinPreference.displayName,
                color: sc.protein,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: sc.cardElevated,
              borderRadius: AppRadii.mdBorderRadius,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildMacroText(
                  sc,
                  'Calories',
                  '${macroTarget.calories.round()} kcal',
                  sc.calories,
                ),
                _buildMacroText(
                  sc,
                  'Protein',
                  '${macroTarget.proteinGrams.round()}g',
                  sc.protein,
                ),
                _buildMacroText(
                  sc,
                  'Fat',
                  '${macroTarget.fatGrams.round()}g',
                  sc.fat,
                ),
                _buildMacroText(
                  sc,
                  'Carbs',
                  '${macroTarget.carbsGrams.round()}g',
                  sc.carbs,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCol(SiqueColors sc, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: sc.textSecondary,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: sc.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildMacroText(
    SiqueColors sc,
    String label,
    String value,
    Color color,
  ) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: sc.textPrimary,
          ),
        ),
      ],
    );
  }
}
