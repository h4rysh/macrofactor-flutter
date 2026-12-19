import 'package:flutter/material.dart';
import 'package:sique/domain/algorithms/day_intake_classifier.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_spacing.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';
import 'package:sique/utils/unit_formatter.dart';

/// Compact tonal badge pill used across metabolic analytics views.
class MetabolicPillTag extends StatelessWidget {
  const MetabolicPillTag({
    super.key,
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
        color: color.withValues(alpha: 0.16),
        borderRadius: AppRadii.smBorderRadius,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: AppTypography.labelSmall.copyWith(color: color),
      ),
    );
  }
}

/// Transparent all-signal driver summary card displaying calibrated day counts,
/// intake/burn/trend deltas, and excluded partial-log days with a 1-tap
/// `"Count as full day"` override button (`>= 44dp`).
class MetabolicDriverSummaryCard extends StatelessWidget {
  const MetabolicDriverSummaryCard({
    super.key,
    required this.summary,
    required this.useImperial,
    required this.onOverrideDay,
  });

  final ExpenditureDriverSummary summary;
  final bool useImperial;
  final ValueChanged<String> onOverrideDay;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final hasExcluded = summary.excludedPartialDays.isNotEmpty;

    return SiqueTonalCard(
      borderColor:
          hasExcluded ? sc.warning.withValues(alpha: 0.45) : sc.cardBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'ALL-SIGNAL DRIVER SUMMARY',
                style: AppTypography.labelSmall.copyWith(
                  color: sc.textMuted,
                  letterSpacing: 0.8,
                ),
              ),
              MetabolicPillTag(
                label: summary.excludedDaysLabel,
                color: hasExcluded ? sc.warning : sc.expenditure,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              _MetricChip(
                label: 'Calibrated',
                value: '${summary.activeCalibratedDays}d',
                color: sc.expenditure,
              ),
              _MetricChip(
                label: 'Full Logs',
                value: '${summary.completeLoggedDays}d',
                color: sc.textPrimary,
              ),
              _MetricChip(
                label: 'Avg Intake',
                value: '${summary.meanLoggedIntakeKcal.round()} kcal',
                color: sc.caloriesSecondary,
              ),
              if (summary.expenditureDeltaTrendKcal != null)
                _MetricChip(
                  label: '7d Burn Shift',
                  value:
                      '${summary.expenditureDeltaTrendKcal! >= 0 ? '+' : ''}${summary.expenditureDeltaTrendKcal!.round()} kcal',
                  color: sc.expenditure,
                ),
              if (summary.weightDeltaTrendKg != null)
                _MetricChip(
                  label: '7d Trend Shift',
                  value: UnitFormatter.formatWeeklyRate(
                    summary.weightDeltaTrendKg!,
                    useLbs: useImperial,
                  ),
                  color: sc.trendWeight,
                ),
            ],
          ),
          if (hasExcluded) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Partial days excluded · Tap to include',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySmall.copyWith(color: sc.textSecondary),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final record in summary.excludedPartialDays) ...[
              _ExcludedDayTile(
                record: record,
                onOverride: () => onOverrideDay(record.date),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ] else ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Calibrated from recent logs',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySmall.copyWith(color: sc.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

class _ExcludedDayTile extends StatelessWidget {
  const _ExcludedDayTile({
    required this.record,
    required this.onOverride,
  });

  final ExcludedDayRecord record;
  final VoidCallback onOverride;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final mealLabel =
        record.mealCount == 1 ? '1 meal' : '${record.mealCount} meals';
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: sc.cardElevated,
        borderRadius: AppRadii.mdBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                record.date,
                style: AppTypography.titleSmall.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                '${record.loggedKcal.round()} kcal · $mealLabel',
                style: AppTypography.numericCaption.copyWith(
                  color: sc.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            record.reason,
            style: AppTypography.bodySmall.copyWith(color: sc.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          SiqueBouncy(
            key: Key('override_excluded_${record.date}'),
            semanticLabel: 'Count ${record.date} as full day',
            onTap: onOverride,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: sc.activeBlue.withValues(alpha: 0.16),
                borderRadius: AppRadii.mdBorderRadius,
                border: Border.all(
                  color: sc.activeBlue.withValues(alpha: 0.45),
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                'Count as full day',
                style: AppTypography.labelMedium.copyWith(
                  color: sc.activeBlueText,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: sc.cardElevated,
        borderRadius: AppRadii.mdBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTypography.bodySmall.copyWith(color: sc.textMuted),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            value,
            style: AppTypography.numericSmall.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
