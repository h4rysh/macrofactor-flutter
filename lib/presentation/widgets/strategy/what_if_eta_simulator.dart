import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/algorithms/goal_eta_calculator.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/profile_providers.dart';
import 'package:sique/presentation/providers/weight_providers.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_spacing.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';
import 'package:sique/utils/unit_formatter.dart';

/// Shared read-only pace simulator showing projected weekly deficit/surplus
/// and Goal ETA without mutating [userProfileProvider].
class WhatIfEtaSimulator extends ConsumerStatefulWidget {
  const WhatIfEtaSimulator({
    super.key,
    required this.expenditureKcal,
    this.hideWhenMaintenanceOrAtGoal = false,
  });

  final double expenditureKcal;

  /// When `true` (e.g. inside compact check-in sheets), collapses completely
  /// for maintenance goals or when the user is already at goal weight.
  final bool hideWhenMaintenanceOrAtGoal;

  @override
  ConsumerState<WhatIfEtaSimulator> createState() => _WhatIfEtaSimulatorState();
}

class _WhatIfEtaSimulatorState extends ConsumerState<WhatIfEtaSimulator> {
  double? _pacePct;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final profile = ref.watch(userProfileProvider);
    final eta = ref.watch(goalEtaProjectionProvider);
    final useImperial = ref.watch(useImperialUnitsProvider);

    if (profile.goalType == GoalType.maintenance || eta.atGoal) {
      if (widget.hideWhenMaintenanceOrAtGoal) {
        return const SizedBox.shrink();
      }
      return SiqueTonalCard(
        isElevated: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'WHAT-IF ETA SIMULATOR',
                  style: AppTypography.labelSmall.copyWith(
                    color: sc.textMuted,
                    letterSpacing: 0.8,
                  ),
                ),
                const _PreviewOnlyBadge(),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              eta.atGoal
                  ? 'At goal weight. Adjust target to preview pace.'
                  : 'Switch to Fat Loss or Muscle Gain to preview.',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySmall.copyWith(color: sc.textSecondary),
            ),
          ],
        ),
      );
    }

    final pace =
        (_pacePct ?? profile.weeklyRateOfChangePct.abs()).clamp(0.25, 1.50);
    final wt = profile.currentWeightKg > 0 ? profile.currentWeightKg : 70.0;
    final linear = GoalEtaCalculator.estimateLinear(
      currentWeightKg: wt,
      targetWeightKg: profile.targetWeightKg,
      weeklyRatePct: pace,
      atGoalThresholdKg: 0.1,
      clampMinWeeklyKg: 0.10,
      clampMaxWeeklyKg: 1.50,
    );
    final simWeeks = linear.weeks ?? 0;
    final dailyDeltaKcal = linear.dailyKcalDelta;
    final isFatLoss = profile.goalType == GoalType.fatLoss;
    final simDailyKcal = isFatLoss
        ? math.max(
            profile.calorieFloor,
            widget.expenditureKcal - dailyDeltaKcal,
          )
        : math.max(
            profile.calorieFloor,
            widget.expenditureKcal + dailyDeltaKcal,
          );
    final signedRateKg =
        isFatLoss ? -linear.weeklyKgDelta : linear.weeklyKgDelta;

    return SiqueTonalCard(
      isElevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'WHAT-IF ETA SIMULATOR',
                    style: AppTypography.labelSmall.copyWith(
                      color: sc.textMuted,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const _PreviewOnlyBadge(),
                ],
              ),
              Text(
                '${pace.toStringAsFixed(2)}%/wk · ~$simWeeks wks',
                style: AppTypography.labelMedium.copyWith(
                  color: sc.accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Slider(
            value: pace,
            min: 0.25,
            max: 1.50,
            divisions: 5,
            activeColor: sc.accent,
            semanticFormatterCallback: (v) =>
                '${v.toStringAsFixed(2)} percent body weight per week',
            onChanged: (v) {
              AppHaptics.selectionClick();
              setState(() => _pacePct = v);
            },
          ),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              Text(
                isFatLoss
                    ? 'Est. deficit: -$dailyDeltaKcal kcal/day'
                    : 'Est. surplus: +$dailyDeltaKcal kcal/day',
                style: AppTypography.bodySmall.copyWith(
                  color: sc.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                '${simDailyKcal.round()} kcal/day (${UnitFormatter.formatWeeklyRate(signedRateKg, useLbs: useImperial)})',
                style: AppTypography.numericCaption.copyWith(
                  color: sc.textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PreviewOnlyBadge extends StatelessWidget {
  const _PreviewOnlyBadge();

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: AppRadii.smBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Text(
        'Preview only',
        style: AppTypography.labelSmall.copyWith(
          fontSize: 10,
          color: sc.textSecondary,
        ),
      ),
    );
  }
}
