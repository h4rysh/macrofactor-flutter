import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/onboarding/strategy_setup_wizard.dart';
import 'package:sique/presentation/theme/tokens/app_colors.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_spacing.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';
import 'package:sique/presentation/widgets/strategy/checkin_review_sheet.dart';
import 'package:sique/presentation/widgets/strategy/metabolic_analytics_sheet.dart';
import 'package:sique/utils/unit_formatter.dart';

/// Card 1 of the minimal 3-card Strategy Hub: Goal summary + live Metabolic TDEE,
/// trajectory progress, ETA, excluded-day signal pill, analytics sheet opener,
/// edit-goal callback, and weekly check-in status CTA.
class GoalAndMetabolicHeroCard extends ConsumerWidget {
  const GoalAndMetabolicHeroCard({
    super.key,
    this.onViewAnalytics,
    this.onEditGoal,
    this.onCheckInTap,
  });

  final VoidCallback? onViewAnalytics;
  final VoidCallback? onEditGoal;
  final VoidCallback? onCheckInTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    final exp = ref.watch(expenditureStateProvider);
    final eta = ref.watch(goalEtaProjectionProvider);
    final checkIn = ref.watch(checkInRecommendationV2Provider);
    final driverSummary = ref.watch(expenditureDriverSummaryProvider);
    final trendSeries = ref.watch(weightTrendSeriesProvider);
    final useImperial = ref.watch(useImperialUnitsProvider);
    ref.watch(biometricsRevisionProvider);
    final db = ref.watch(databaseProvider);
    final now = ref.watch(clockProvider)();

    final confPct = (exp.confidence * 100).round();
    final trendKg =
        exp.trendWeightKg > 0 ? exp.trendWeightKg : profile.currentWeightKg;
    final startKg = trendSeries.isNotEmpty
        ? trendSeries.first.trendWeightKg
        : profile.currentWeightKg;
    final targetKg = profile.targetWeightKg;

    final deltaToTarget = targetKg - startKg;
    final progress = deltaToTarget.abs() < 0.1
        ? (eta.atGoal ? 1.0 : 0.0)
        : ((trendKg - startKg) / deltaToTarget).clamp(0.0, 1.0);

    final start7Str = DateFormat('yyyy-MM-dd')
        .format(DateTime(now.year, now.month, now.day - 7));
    final endStr = DateFormat('yyyy-MM-dd').format(now);
    final recentSteps = db.biometricsDao
        .getStepsRange(start7Str, endStr)
        .where((e) => e.steps != null && e.steps! > 0)
        .toList();
    final avgSteps7 = recentSteps.isEmpty
        ? null
        : (recentSteps.fold<int>(0, (s, e) => s + e.steps!) /
                recentSteps.length)
            .round();

    final goalColor = switch (profile.goalType) {
      GoalType.fatLoss => AppColors.caloriesSecondary,
      GoalType.muscleGain => AppColors.carbs,
      GoalType.maintenance => AppColors.expenditure,
    };

    final rateLabel = profile.goalType == GoalType.maintenance
        ? 'Maintain'
        : '${profile.weeklyRateOfChangePct > 0 ? '+' : ''}${profile.weeklyRateOfChangePct.toStringAsFixed(2)}%/wk';

    final burnDelta = driverSummary.expenditureDeltaTrendKcal;
    final burnDeltaLabel = (burnDelta != null && burnDelta.abs() >= 1.0)
        ? '${burnDelta >= 0 ? '+' : ''}${burnDelta.round()} kcal 7d'
        : null;

    final etaLabel = eta.expectedDate != null && !eta.isRecompMode
        ? '${eta.headlineLabel} · ${DateFormat('MMM d').format(eta.expectedDate!)}'
        : eta.headlineLabel;

    final openAnalytics =
        onViewAnalytics ?? () => MetabolicAnalyticsSheet.show(context);
    final triggerEditGoal = onEditGoal ??
        () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const StrategySetupWizard(),
              ),
            );
    final triggerCheckIn = onCheckInTap ??
        () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => const CheckinReviewSheet(),
            );

    return SiqueTonalCard(
      borderColor: checkIn.isDue
          ? AppColors.calories.withValues(alpha: 0.55)
          : AppColors.cardBorder,
      borderRadius: AppRadii.cardLarge,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Goal pill + rate + Edit Goal button
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _HeroBadge(
                      label: profile.goalType.displayName.toUpperCase(),
                      color: goalColor,
                    ),
                    _HeroBadge(
                      label: rateLabel,
                      color: AppColors.activeBlueText,
                    ),
                    if (eta.isRecompMode)
                      const _HeroBadge(
                        label: 'RECOMP',
                        color: AppColors.success,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              SiqueBouncy(
                key: const Key('hero_edit_goal_btn'),
                semanticLabel: 'Edit Goal',
                onTap: triggerEditGoal,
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
                    Icons.edit_note_rounded,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // 2. Live Metabolic TDEE + Confidence + Velocity + ETA
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'ADAPTIVE BURN',
                        style: AppTypography.labelSmall.copyWith(
                          letterSpacing: 0.8,
                        ),
                      ),
                      _HeroBadge(
                        label: '$confPct% conf',
                        color: AppColors.expenditure,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${exp.expenditureKcal.round()}',
                          style: AppTypography.numericLarge,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        const Text(
                          'kcal/day',
                          style: AppTypography.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  if (burnDeltaLabel != null) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      burnDeltaLabel,
                      style: AppTypography.numericCaption.copyWith(
                        color: AppColors.expenditure,
                      ),
                    ),
                  ],
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cardElevated,
                  borderRadius: AppRadii.mdBorderRadius,
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'GOAL ETA',
                      style: AppTypography.labelSmall.copyWith(
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      etaLabel,
                      style: AppTypography.titleSmall.copyWith(
                        color: eta.isRecompMode
                            ? AppColors.success
                            : AppColors.activeBlueText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      UnitFormatter.formatWeeklyRate(
                        eta.velocityKgPerWeek,
                        useLbs: useImperial,
                      ),
                      style: AppTypography.bodySmall.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // 3. Trajectory Bar: Start -> Trend -> Target
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.cardElevated,
              borderRadius: AppRadii.mdBorderRadius,
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      'Start ${UnitFormatter.formatWeight(startKg, useLbs: useImperial)}',
                      style: AppTypography.bodySmall.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      'Trend ${UnitFormatter.formatWeight(trendKg, useLbs: useImperial)}',
                      style: AppTypography.numericCaption.copyWith(
                        color: AppColors.trendWeight,
                      ),
                    ),
                    Text(
                      'Target ${UnitFormatter.formatWeight(targetKg, useLbs: useImperial)}',
                      style: AppTypography.bodySmall.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: AppRadii.pillShape,
                  child: LinearProgressIndicator(
                    value: math.max(0.04, progress),
                    minHeight: 6,
                    backgroundColor: AppColors.surface,
                    valueColor: AlwaysStoppedAnimation<Color>(goalColor),
                  ),
                ),
              ],
            ),
          ),

          // 4. Excluded-day & step signal pills
          if (driverSummary.excludedPartialDays.isNotEmpty ||
              avgSteps7 != null) ...[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                if (driverSummary.excludedPartialDays.isNotEmpty)
                  SiqueBouncy(
                    semanticLabel:
                        '${driverSummary.excludedDaysLabel}. Tap to inspect in analytics.',
                    onTap: openAnalytics,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.14),
                        borderRadius: AppRadii.smBorderRadius,
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.filter_alt_outlined,
                            size: 15,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Flexible(
                            child: Text(
                              driverSummary.excludedDaysLabel,
                              style: AppTypography.labelMedium.copyWith(
                                color: AppColors.warning,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (avgSteps7 != null)
                  Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.activeBlue.withValues(alpha: 0.12),
                      borderRadius: AppRadii.smBorderRadius,
                      border: Border.all(
                        color: AppColors.activeBlue.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.directions_walk_rounded,
                          size: 15,
                          color: AppColors.activeBlueText,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            '${NumberFormat('#,###').format(avgSteps7)} steps/d',
                            style: AppTypography.labelMedium.copyWith(
                              color: AppColors.activeBlueText,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),

          // 5. View Analytics button (>= 44dp)
          SiqueBouncy(
            key: const Key('hero_view_analytics_btn'),
            semanticLabel: 'View Metabolic Analytics',
            onTap: openAnalytics,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.cardElevated,
                borderRadius: AppRadii.mdBorderRadius,
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.insights_rounded,
                    size: 18,
                    color: AppColors.expenditure,
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      'View Analytics',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLarge,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // 6. Dedicated Check-In Status CTA (>= 44dp)
          SiqueBouncy(
            key: const Key('hero_checkin_cta_btn'),
            enableHaptics: false,
            semanticLabel: checkIn.isDue
                ? 'Weekly Check-In Ready. Tap to Review.'
                : 'Next check-in in ${checkIn.daysUntilNextCheckIn} days. Tap to Preview.',
            onTap: () {
              AppHaptics.mediumImpact();
              triggerCheckIn();
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.md,
              ),
              decoration: BoxDecoration(
                color:
                    checkIn.isDue ? AppColors.calories : AppColors.cardElevated,
                borderRadius: AppRadii.mdBorderRadius,
                border: Border.all(
                  color:
                      checkIn.isDue ? AppColors.calories : AppColors.cardBorder,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    checkIn.isDue
                        ? Icons.auto_awesome_rounded
                        : Icons.event_available_rounded,
                    size: 18,
                    color: checkIn.isDue
                        ? AppColors.buttonForeground
                        : AppColors.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      checkIn.isDue
                          ? 'Weekly Check-In Ready · Review'
                          : 'Next Check-In in ${checkIn.daysUntilNextCheckIn}d · Preview',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppTypography.labelLarge.copyWith(
                        color: checkIn.isDue
                            ? AppColors.buttonForeground
                            : AppColors.textPrimary,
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

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.smBorderRadius,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: AppTypography.labelSmall.copyWith(
          color: color,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
