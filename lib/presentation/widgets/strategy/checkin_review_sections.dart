import 'package:flutter/material.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/utils/unit_formatter.dart';

/// Compact notice banner used in [CheckinReviewSheet] for preview, warning,
/// clamping, and silent-recomp callouts.
class CheckInNoticeBanner extends StatelessWidget {
  const CheckInNoticeBanner({
    super.key,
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

/// Interactive coached adaptation toggle chips (refeed, diet break, etc.).
class CheckInAdaptationsSection extends StatelessWidget {
  const CheckInAdaptationsSection({
    super.key,
    required this.modifications,
    required this.isReadOnly,
    required this.onToggle,
  });

  final List<CheckInModificationOption> modifications;
  final bool isReadOnly;
  final ValueChanged<CheckInModificationKind> onToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
            for (final opt in modifications)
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
                selectedColor: AppColors.activeBlue.withValues(alpha: 0.2),
                backgroundColor: AppColors.cardElevated,
                side: BorderSide(
                  color: opt.isEnabled
                      ? AppColors.activeBlue
                      : AppColors.cardBorder,
                ),
                onSelected: !isReadOnly
                    ? (_) {
                        AppHaptics.selectionClick();
                        onToggle(opt.kind);
                      }
                    : null,
              ),
          ],
        ),
      ],
    );
  }
}

/// Driver summary and metabolic math breakdown card for [CheckinReviewSheet].
class CheckInMathBreakdownCard extends StatelessWidget {
  const CheckInMathBreakdownCard({
    super.key,
    required this.recommendation,
    required this.useImperial,
  });

  final CheckInRecommendationV2 recommendation;
  final bool useImperial;

  @override
  Widget build(BuildContext context) {
    final rec = recommendation;
    final signal = rec.signalSummary;
    final frozenProfile = rec.frozenBaseline.profile;
    final has14dIntake = signal.completeDays14d != null &&
        signal.completeDays14d! >= 3 &&
        signal.avgCalories14d != null &&
        signal.avgCalories14d! > 0;
    final has7dIntake = signal.completeDays7d >= 3 && signal.avgCalories7d > 0;
    final intakeLabel = has14dIntake
        ? '14d Avg Intake'
        : (has7dIntake ? '7d Avg Intake' : '14d Avg Intake');
    final intakeValue = has14dIntake
        ? '${signal.avgCalories14d!.round()} kcal/day'
        : (has7dIntake
            ? '${signal.avgCalories7d.round()} kcal/day'
            : 'Insufficient intake logs');

    final velocity14dPct = signal.weeklyTrendVelocity14dPct;
    final hasWeighIns = signal.weighInCount14d >= 3 && velocity14dPct != null;
    final String trendShiftValue;
    if (!hasWeighIns) {
      trendShiftValue = 'Insufficient weigh-ins';
    } else {
      final baseWeightKg =
          (signal.trendWeightKg != null && signal.trendWeightKg! > 0)
              ? signal.trendWeightKg!
              : (frozenProfile.currentWeightKg > 0
                  ? frozenProfile.currentWeightKg
                  : 70.0);
      final observedWeeklyKg = baseWeightKg * (velocity14dPct / 100.0);
      final observedLabel = UnitFormatter.formatWeeklyRate(
        observedWeeklyKg,
        useLbs: useImperial,
      );
      final targetWeeklyKg = switch (frozenProfile.goalType) {
        GoalType.maintenance => 0.0,
        GoalType.fatLoss =>
          baseWeightKg * (-frozenProfile.weeklyRateOfChangePct.abs() / 100.0),
        GoalType.muscleGain =>
          baseWeightKg * (frozenProfile.weeklyRateOfChangePct.abs() / 100.0),
      };
      final targetLabel = frozenProfile.goalType == GoalType.maintenance
          ? 'Maintain'
          : UnitFormatter.formatWeeklyRate(
              targetWeeklyKg,
              useLbs: useImperial,
            );
      trendShiftValue = '$observedLabel vs $targetLabel';
    }

    return Container(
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
          _MathRow(
            label: intakeLabel,
            value: intakeValue,
            icon: Icons.restaurant_rounded,
            iconColor: AppColors.calories,
          ),
          const Divider(height: 16, color: AppColors.cardBorder),
          _MathRow(
            label: 'Trend Weight Shift vs Target',
            value: trendShiftValue,
            icon: Icons.trending_up_rounded,
            iconColor: AppColors.trendWeight,
          ),
          const Divider(height: 16, color: AppColors.cardBorder),
          _MathRow(
            label: 'Updated Expenditure',
            value: '${rec.currentExpenditureKcal.round()} kcal/day',
            icon: Icons.psychology_rounded,
            iconColor: AppColors.expenditure,
          ),
        ],
      ),
    );
  }
}

class _MathRow extends StatelessWidget {
  const _MathRow({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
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
}

/// Preview list of weekly challenges proposed by the check-in engine.
class CheckInProposedChallengesCard extends StatelessWidget {
  const CheckInProposedChallengesCard({
    super.key,
    required this.challenges,
  });

  final List<WeeklyChallengeModel> challenges;

  @override
  Widget build(BuildContext context) {
    return Container(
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
          for (final c in challenges)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    c.isWildcard
                        ? Icons.bolt_rounded
                        : Icons.emoji_events_rounded,
                    size: 15,
                    color: c.isWildcard ? AppColors.calories : AppColors.carbs,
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
                        color: AppColors.calories.withValues(alpha: 0.16),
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
    );
  }
}
