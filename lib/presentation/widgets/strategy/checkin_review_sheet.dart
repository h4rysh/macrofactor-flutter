import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/algorithms/coaching_engine.dart';
import '../../../domain/models/check_in_v2_models.dart';
import '../../../domain/models/user_profile.dart';
import '../../../utils/unit_formatter.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_theme.dart';
import '../apple_sheet_grabber.dart';
import '../sique_bouncy.dart';

/// Modal sheet for reviewing weekly Bayesian coaching check-in recommendations.
///
/// Freezes the initial [CheckInRecommendationV2] snapshot in [initState] so
/// concurrent background food/weight/workout logs never mutate the displayed or
/// committed targets and proposed challenges while the sheet is open.
class CheckinReviewSheet extends ConsumerStatefulWidget {
  const CheckinReviewSheet({
    super.key,
    this.recommendation,
    this.recommendationV2,
  });

  final CheckInRecommendation? recommendation;
  final CheckInRecommendationV2? recommendationV2;

  @override
  ConsumerState<CheckinReviewSheet> createState() => _CheckinReviewSheetState();
}

class _CheckinReviewSheetState extends ConsumerState<CheckinReviewSheet> {
  late CheckInRecommendationV2 _frozenRec;

  @override
  void initState() {
    super.initState();
    _frozenRec =
        widget.recommendationV2 ?? ref.read(checkInRecommendationV2Provider);
  }

  static Widget _buildMathRow({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          flex: 2,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    );
  }

  bool get _isReadOnlyPreview =>
      widget.recommendation == null && !_frozenRec.isDue;

  @override
  Widget build(BuildContext context) {
    final rec = _frozenRec;
    final delta = rec.calorieDelta;
    final isIncrease = delta > 0;
    final isZero = delta.abs() < 0.5;
    final useImperial = ref.watch(useImperialUnitsProvider);
    final daysLeft = rec.daysUntilNextCheckIn;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 0.8,
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppleSheetGrabber(margin: EdgeInsets.only(bottom: 8)),
                // Title Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.calories.withValues(alpha: 0.15),
                        borderRadius: AppRadii.mdBorderRadius,
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: AppColors.calories,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'WEEKLY COACHING CHECK-IN',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.calories,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              rec.isManualMode
                                  ? 'Manual Mode Check-In'
                                  : 'Metabolic Recommendation',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),

                if (_isReadOnlyPreview) ...[
                  const SizedBox(height: 12),
                  _NoticeBanner(
                    icon: Icons.visibility_rounded,
                    color: AppColors.activeBlue,
                    title:
                        'Preview — Next check-in in $daysLeft ${daysLeft == 1 ? 'day' : 'days'}',
                    subtitle:
                        'Read-only preview. Program & challenge commits unlock when your check-in is due.',
                  ),
                ],

                if (rec.hasIntakeWeightDisagreement) ...[
                  const SizedBox(height: 12),
                  _NoticeBanner(
                    icon: Icons.warning_amber_rounded,
                    color: AppColors.warning,
                    title: 'Intake and weight trend disagree',
                    subtitle: rec.intakeWeightDisagreementNotice!,
                  ),
                ],

                const SizedBox(height: 16),

                // Calorie Comparison Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.cardBorder, width: 1),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Current Target',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${rec.previousAverageCalories.round()}',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                            const Text(
                              'kcal / day',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: isZero
                            ? AppColors.textSecondary
                            : isIncrease
                                ? AppColors.carbs
                                : AppColors.calories,
                        size: 22,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              rec.isManualMode
                                  ? 'Locked Target'
                                  : 'Recommended',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                '${rec.recommendedAverageCalories.round()}',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                  color: isZero
                                      ? AppColors.textPrimary
                                      : isIncrease
                                          ? AppColors.carbs
                                          : AppColors.calories,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                rec.isManualMode
                                    ? 'Manual lock'
                                    : isZero
                                        ? 'No adjustment needed'
                                        : '${isIncrease ? '+' : ''}${delta.round()} kcal/day',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isZero
                                      ? AppColors.textSecondary
                                      : isIncrease
                                          ? AppColors.carbs
                                          : AppColors.calories,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                if (rec.wasClamped || rec.silentRecompDetected) ...[
                  const SizedBox(height: 12),
                  _NoticeBanner(
                    icon: rec.silentRecompDetected
                        ? Icons.fitness_center_rounded
                        : Icons.security_rounded,
                    color: rec.silentRecompDetected
                        ? AppColors.carbs
                        : AppColors.calories,
                    title: rec.silentRecompDetected
                        ? 'Silent Recomp: Calories held to preserve muscle gain.'
                        : 'Protected Adjustment: Weekly changes stay within safe bounds.',
                  ),
                ],

                if (!rec.isManualMode &&
                    rec.availableModifications.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'COACHED ADAPTATIONS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textSecondary,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final opt in rec.availableModifications)
                        FilterChip(
                          key: Key('checkin_mod_chip_${opt.kind.name}'),
                          label: Text(
                            opt.title,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: opt.isEnabled
                                  ? AppColors.activeBlueText
                                  : AppColors.textSecondary,
                            ),
                          ),
                          selected: opt.isEnabled,
                          selectedColor:
                              AppColors.activeBlue.withValues(alpha: 0.2),
                          backgroundColor: AppColors.cardElevated,
                          side: BorderSide(
                            color: opt.isEnabled
                                ? AppColors.activeBlue
                                : AppColors.cardBorder,
                          ),
                          onSelected: !_isReadOnlyPreview
                              ? (_) {
                                  AppHaptics.selectionClick();
                                  setState(() {
                                    _frozenRec =
                                        _frozenRec.toggleModification(opt.kind);
                                  });
                                }
                              : null,
                        ),
                    ],
                  ),
                ],

                const SizedBox(height: 16),

                // Driver Summary & Metabolic Math Breakdown
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: AppRadii.lgBorderRadius,
                    border: Border.all(color: AppColors.cardBorder, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'METABOLIC MATH BREAKDOWN',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textSecondary,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          if (rec.excludedPartialDaysCount > 0)
                            Text(
                              '${rec.excludedPartialDaysCount} partial ${rec.excludedPartialDaysCount == 1 ? 'day' : 'days'} excluded',
                              style: AppTypography.labelSmall.copyWith(
                                color: AppColors.textMuted,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ...() {
                        final signal = rec.signalSummary;
                        final frozenProfile = rec.frozenBaseline.profile;
                        final has14dIntake = signal.completeDays14d != null &&
                            signal.completeDays14d! >= 3 &&
                            signal.avgCalories14d != null &&
                            signal.avgCalories14d! > 0;
                        final has7dIntake = signal.completeDays7d >= 3 &&
                            signal.avgCalories7d > 0;
                        final intakeLabel = has14dIntake
                            ? '14d Avg Intake'
                            : (has7dIntake
                                ? '7d Avg Intake'
                                : '14d Avg Intake');
                        final intakeValue = has14dIntake
                            ? '${signal.avgCalories14d!.round()} kcal/day'
                            : (has7dIntake
                                ? '${signal.avgCalories7d.round()} kcal/day'
                                : 'Insufficient intake logs');

                        final velocity14dPct = signal.weeklyTrendVelocity14dPct;
                        final hasWeighIns = signal.weighInCount14d >= 3 &&
                            velocity14dPct != null;
                        final String trendShiftValue;
                        if (!hasWeighIns) {
                          trendShiftValue = 'Insufficient weigh-ins';
                        } else {
                          final baseWeightKg = (signal.trendWeightKg != null &&
                                  signal.trendWeightKg! > 0)
                              ? signal.trendWeightKg!
                              : (frozenProfile.currentWeightKg > 0
                                  ? frozenProfile.currentWeightKg
                                  : 70.0);
                          final observedWeeklyKg =
                              baseWeightKg * (velocity14dPct / 100.0);
                          final observedLabel = UnitFormatter.formatWeeklyRate(
                            observedWeeklyKg,
                            useLbs: useImperial,
                          );
                          final targetWeeklyKg =
                              switch (frozenProfile.goalType) {
                            GoalType.maintenance => 0.0,
                            GoalType.fatLoss => baseWeightKg *
                                (-frozenProfile.weeklyRateOfChangePct.abs() /
                                    100.0),
                            GoalType.muscleGain => baseWeightKg *
                                (frozenProfile.weeklyRateOfChangePct.abs() /
                                    100.0),
                          };
                          final targetLabel =
                              frozenProfile.goalType == GoalType.maintenance
                                  ? 'Maintain'
                                  : UnitFormatter.formatWeeklyRate(
                                      targetWeeklyKg,
                                      useLbs: useImperial,
                                    );
                          trendShiftValue = '$observedLabel vs $targetLabel';
                        }

                        return [
                          _buildMathRow(
                            label: intakeLabel,
                            value: intakeValue,
                            icon: Icons.restaurant_rounded,
                            iconColor: AppColors.calories,
                          ),
                          const Divider(
                              height: 16, color: AppColors.cardBorder),
                          _buildMathRow(
                            label: 'Trend Weight Shift vs Target',
                            value: trendShiftValue,
                            icon: Icons.trending_up_rounded,
                            iconColor: AppColors.trendWeight,
                          ),
                        ];
                      }(),
                      const Divider(height: 16, color: AppColors.cardBorder),
                      _buildMathRow(
                        label: 'Updated Expenditure',
                        value: '${rec.currentExpenditureKcal.round()} kcal/day',
                        icon: Icons.psychology_rounded,
                        iconColor: AppColors.expenditure,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Metabolic Context & Rationale
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.expenditure.withValues(alpha: 0.08),
                    borderRadius: AppRadii.lgBorderRadius,
                    border: Border.all(
                      color: AppColors.expenditure.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.psychology_rounded,
                            size: 18,
                            color: AppColors.expenditure,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Estimated Expenditure: ${rec.currentExpenditureKcal.round()} kcal',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.expenditure,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        rec.metabolicInsight,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textPrimary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),

                if (rec.proposedChallenges.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: AppRadii.lgBorderRadius,
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'PROPOSED WEEKLY CHALLENGES',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textSecondary,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final c in rec.proposedChallenges)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Icon(
                                  c.isWildcard
                                      ? Icons.bolt_rounded
                                      : Icons.emoji_events_rounded,
                                  size: 15,
                                  color: c.isWildcard
                                      ? AppColors.calories
                                      : AppColors.carbs,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    c.title,
                                    style: AppTypography.bodySmall.copyWith(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (c.isWildcard)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.calories
                                          .withValues(alpha: 0.16),
                                      borderRadius: AppRadii.smBorderRadius,
                                    ),
                                    child: Text(
                                      'WILDCARD',
                                      style: AppTypography.labelSmall.copyWith(
                                        color: AppColors.calories,
                                        fontSize: 9,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                // Interactive What-If Goal ETA Pace Simulator
                _WhatIfEtaSimulator(
                  expenditureKcal: rec.currentExpenditureKcal,
                  recommendedCalories: rec.recommendedAverageCalories,
                ),
                const SizedBox(height: 20),

                // CTAs: Read-only when !_isReadOnlyPreview is false, Manual CTAs, or Coached CTAs
                if (_isReadOnlyPreview)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.cardElevated,
                      borderRadius: AppRadii.lgBorderRadius,
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Text(
                      'Next check-in unlocks in $daysLeft ${daysLeft == 1 ? 'day' : 'days'}.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                else if (rec.isManualMode) ...[
                  SiqueBouncy(
                    scaleDown: 0.97,
                    onTap: () {
                      AppHaptics.mediumImpact();
                      ref
                          .read(weeklyMacroProgramProvider.notifier)
                          .rolloverManualChallengesCheckIn(rec);
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Weekly challenges rolled over!'),
                          backgroundColor: AppColors.calories,
                        ),
                      );
                    },
                    child: Container(
                      height: 52,
                      decoration: const BoxDecoration(
                        color: AppColors.buttonBackground,
                        borderRadius: AppRadii.lgBorderRadius,
                      ),
                      child: const Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Roll Over Weekly Challenges',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.buttonText,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SiqueBouncy(
                    scaleDown: 0.97,
                    onTap: () {
                      ref
                          .read(weeklyMacroProgramProvider.notifier)
                          .skipManualChallengesCheckIn(rec);
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Weekly check-in skipped.'),
                          backgroundColor: AppColors.cardSurface,
                        ),
                      );
                    },
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.cardElevated,
                        borderRadius: AppRadii.lgBorderRadius,
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: const Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Skip This Week',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  SiqueBouncy(
                    scaleDown: 0.97,
                    onTap: () {
                      AppHaptics.mediumImpact();
                      ref
                          .read(weeklyMacroProgramProvider.notifier)
                          .applyCheckInV2(rec);
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Weekly coaching targets updated!'),
                          backgroundColor: AppColors.calories,
                        ),
                      );
                    },
                    child: Container(
                      height: 52,
                      decoration: const BoxDecoration(
                        color: AppColors.buttonBackground,
                        borderRadius: AppRadii.lgBorderRadius,
                      ),
                      child: const Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Accept & Update Program',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.buttonText,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SiqueBouncy(
                    scaleDown: 0.97,
                    onTap: () {
                      ref
                          .read(weeklyMacroProgramProvider.notifier)
                          .declineCheckInV2(rec);
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Current program targets retained.'),
                          backgroundColor: AppColors.cardSurface,
                        ),
                      );
                    },
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.cardElevated,
                        borderRadius: AppRadii.lgBorderRadius,
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: const Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Keep Current Program',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.mdBorderRadius,
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WhatIfEtaSimulator extends ConsumerStatefulWidget {
  const _WhatIfEtaSimulator({
    required this.expenditureKcal,
    required this.recommendedCalories,
  });

  final double expenditureKcal;
  final double recommendedCalories;

  @override
  ConsumerState<_WhatIfEtaSimulator> createState() =>
      _WhatIfEtaSimulatorState();
}

class _WhatIfEtaSimulatorState extends ConsumerState<_WhatIfEtaSimulator> {
  double? _pacePct;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider);
    final eta = ref.watch(goalEtaProjectionProvider);
    if (profile.goalType == GoalType.maintenance || eta.atGoal) {
      return const SizedBox.shrink();
    }
    final pace =
        (_pacePct ?? profile.weeklyRateOfChangePct.abs()).clamp(0.25, 1.50);
    final wt = profile.currentWeightKg > 0 ? profile.currentWeightKg : 70.0;
    final remKg = (wt - profile.targetWeightKg).abs();
    final weeklyKg = (wt * pace / 100.0).clamp(0.10, 1.50);
    final simWeeks = (remKg / weeklyKg).ceil().clamp(1, 260);
    final dailyDeficitKcal = (weeklyKg * 7700.0 / 7.0).round();
    final simDailyKcal = profile.goalType == GoalType.fatLoss
        ? math.max(
            profile.calorieFloor,
            widget.expenditureKcal - dailyDeficitKcal,
          )
        : widget.expenditureKcal + dailyDeficitKcal;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardElevated,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'WHAT-IF PACE SIMULATOR',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textSecondary,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${pace.toStringAsFixed(2)}%/wk · ~$simWeeks wks (${simDailyKcal.round()} kcal)',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.activeBlue,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Slider(
            value: pace,
            min: 0.25,
            max: 1.50,
            divisions: 5,
            activeColor: AppColors.activeBlue,
            onChanged: (v) => setState(() => _pacePct = v),
          ),
        ],
      ),
    );
  }
}
