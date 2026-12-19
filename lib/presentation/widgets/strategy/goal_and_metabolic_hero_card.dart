import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_spacing.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';
import 'package:sique/presentation/widgets/charts/sique_sparkline.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';
import 'package:sique/presentation/widgets/strategy/checkin_review_sheet.dart';
import 'package:sique/presentation/widgets/strategy/metabolic_analytics_sheet.dart';
import 'package:sique/utils/unit_formatter.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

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
    final sc = context.sc;
    final profile = ref.watch(userProfileProvider);
    final exp = ref.watch(expenditureStateProvider);
    final expSeries = ref.watch(expenditureHistorySeriesProvider);
    final eta = ref.watch(goalEtaProjectionProvider);
    final checkIn = ref.watch(checkInRecommendationV2Provider);
    final program = ref.watch(weeklyMacroProgramProvider);
    final trendSeries = ref.watch(weightTrendSeriesProvider);
    final useImperial = ref.watch(useImperialUnitsProvider);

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

    final goalColor = switch (profile.goalType) {
      GoalType.fatLoss => sc.accent,
      GoalType.muscleGain => sc.accentStrong,
      GoalType.maintenance => sc.textPrimary,
    };

    final rateLabel = profile.goalType == GoalType.maintenance
        ? 'Maintain'
        : '${profile.weeklyRateOfChangePct > 0 ? '+' : ''}${profile.weeklyRateOfChangePct.toStringAsFixed(1)}%/wk';
    final modeShortLabel = switch (program.mode) {
      ProgramMode.coached => 'Coached',
      ProgramMode.collaborative => 'Collab',
      ProgramMode.manual => 'Manual',
    };
    final heroMetadataLine =
        '${profile.goalType.displayName} · $rateLabel · $modeShortLabel';

    final days = program.days;
    final avgKcal = days.isNotEmpty
        ? (program.weeklyTotalCalories / days.length).round()
        : exp.expenditureKcal.round();
    final avgP = days.isNotEmpty
        ? (days.fold<double>(0, (s, d) => s + d.proteinGrams) / days.length)
            .round()
        : 0;
    final avgF = days.isNotEmpty
        ? (days.fold<double>(0, (s, d) => s + d.fatGrams) / days.length).round()
        : 0;
    final avgC = days.isNotEmpty
        ? (days.fold<double>(0, (s, d) => s + d.carbsGrams) / days.length)
            .round()
        : 0;

    final openAnalytics =
        onViewAnalytics ?? () => MetabolicAnalyticsSheet.show(context);
    final triggerCheckIn = onCheckInTap ??
        () => showSiqueSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => const CheckinReviewSheet(),
            );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Hero Card ("Your Week")
        SiqueTonalCard(
          borderColor: checkIn.isDue ? sc.accent.withValues(alpha: 0.35) : null,
          borderRadius: AppRadii.cardLarge,
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    'Your Week',
                    style: AppTypography.titleSmall.copyWith(
                      fontWeight: FontWeight.w800,
                      color: sc.textPrimary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  SiquePulseDot(color: sc.accent, size: 6.5),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      heroMetadataLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                        color: sc.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _formatWithCommas(avgKcal),
                      style: AppTypography.numericLarge.copyWith(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        color: sc.textPrimary,
                        letterSpacing: -0.9,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'kcal / day',
                      style: AppTypography.bodyMedium.copyWith(
                        color: sc.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${avgP}g P · ${avgF}g F · ${avgC}g C',
                style: AppTypography.bodyMedium.copyWith(
                  color: sc.textSecondary,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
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
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: checkIn.isDue ? sc.accent : sc.buttonBackground,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          checkIn.isDue
                              ? 'Weekly Check-In Ready →'
                              : 'Next Check-In in ${checkIn.daysUntilNextCheckIn}d · Preview →',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppTypography.labelLarge.copyWith(
                            color: sc.buttonText,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. 2-Column Bento Row: Adaptive Burn | Goal Progress
        LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(1.0);
            final stackCards = textScale >= 1.5 || constraints.maxWidth < 360;

            final adaptiveBurnCard = SiqueBouncy(
              key: const Key('hero_view_analytics_btn'),
              semanticLabel: 'View Metabolic Analytics',
              onTap: openAnalytics,
              child: SiqueTonalCard(
                borderRadius: AppRadii.mdBorderRadius,
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Adaptive Burn',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelMedium.copyWith(
                              color: sc.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.insights_rounded,
                          size: 16,
                          color: sc.expenditure,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${_formatWithCommas(exp.expenditureKcal.round())} kcal/day',
                        style: AppTypography.numericMedium.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: sc.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SiqueSparkline(
                      values: expSeries
                          .map((r) => r.expenditureKcal)
                          .toList(growable: false),
                      color: sc.accent,
                      height: 22,
                      strokeWidth: 1.8,
                      showAreaFill: true,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$confPct% conf',
                      style: AppTypography.labelSmall.copyWith(
                        color: sc.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            );

            final goalProgressCard = SiqueTonalCard(
              borderRadius: AppRadii.mdBorderRadius,
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Goal Progress',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelMedium.copyWith(
                            color: sc.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${(progress * 100).round()}%',
                        style: AppTypography.numericCaption.copyWith(
                          color: goalColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${UnitFormatter.formatWeight(trendKg, useLbs: useImperial)} trend',
                      style: AppTypography.numericMedium.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: sc.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '→ ${UnitFormatter.formatWeight(targetKg, useLbs: useImperial)} target',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSmall.copyWith(
                      color: sc.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SiqueAnimatedBar(
                    fraction: progress.clamp(0.04, 1.0),
                    color: goalColor,
                    trackColor: sc.cardElevated,
                    thickness: 6,
                    duration: AppMotion.progressFill,
                    curve: AppMotion.stitchEaseOut,
                    semanticLabel: 'Goal progress',
                  ),
                ],
              ),
            );

            if (stackCards) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  adaptiveBurnCard,
                  const SizedBox(height: 12),
                  goalProgressCard,
                ],
              );
            }

            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: adaptiveBurnCard),
                  const SizedBox(width: 12),
                  Expanded(child: goalProgressCard),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

String _formatWithCommas(int value) {
  final str = value.toString();
  final buffer = StringBuffer();
  for (int i = 0; i < str.length; i++) {
    final reverseIndex = str.length - i;
    if (i > 0 && reverseIndex % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(str[i]);
  }
  return buffer.toString();
}
