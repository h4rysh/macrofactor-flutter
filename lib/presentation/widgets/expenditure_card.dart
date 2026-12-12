import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database_expenditure.dart';
import 'package:sique/domain/models/expenditure_models.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/animated_primitives.dart';
import 'package:sique/presentation/widgets/charts/metabolic_series_chart.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Dynamic Expenditure widget displaying Bayesian metabolic rate, confidence halo, and chart.
class DynamicExpenditureCard extends StatelessWidget {
  const DynamicExpenditureCard({
    super.key,
    required this.expenditureState,
    this.historySeries = const [],
  });

  static final DateFormat _shortDateFmt = DateFormat('MMM d');

  final ExpenditureState expenditureState;
  final List<ExpenditureRecord> historySeries;

  @override
  Widget build(BuildContext context) {
    final confidencePct = (expenditureState.confidence * 100).round();
    final isPaused = expenditureState.isPaused;
    final semanticsLabel =
        'Daily Energy Expenditure: ${expenditureState.expenditureKcal.round()} calories per day, '
        'estimated with $confidencePct% confidence'
        '${isPaused ? ", algorithm paused" : ""}.';

    return Semantics(
      label: semanticsLabel,
      container: true,
      child: SiqueTonalCard(
        padding: const EdgeInsets.all(20.0),
        borderRadius: BorderRadius.circular(18),
        backgroundColor: AppColors.cardSurface,
        borderColor: AppTheme.expenditure.withValues(alpha: 0.18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppTheme.expenditure.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.bolt,
                          size: 16,
                          color: AppTheme.expenditure,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'ENERGY EXPENDITURE',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: AppTypography.labelSmall.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.expenditure,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  flex: 2,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isPaused
                          ? AppTheme.warning.withValues(alpha: 0.15)
                          : AppTheme.expenditure.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color:
                            isPaused ? AppTheme.warning : AppTheme.expenditure,
                        width: 1,
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isPaused
                            ? 'Paused (Gaps)'
                            : (confidencePct < 70
                                ? 'Calibration Phase ($confidencePct%)'
                                : '$confidencePct% Confidence'),
                        style: AppTypography.labelSmall.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isPaused
                              ? AppTheme.warning
                              : AppTheme.expenditure,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  AnimatedCountText(
                    value: expenditureState.expenditureKcal,
                    style: AppTypography.numericLarge.copyWith(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.textPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'kcal / day',
                    style: AppTypography.bodyMedium.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (historySeries.length >= 2) ...[
              const SizedBox(height: 14),
              MetabolicSeriesChart(
                points: historySeries.map((r) {
                  final sigma = math.sqrt(math.max(0.0, r.variance));
                  final parsedDate = DateTime.tryParse(r.date);
                  return ChartSeriesPoint(
                    dateLabel: parsedDate != null
                        ? _shortDateFmt.format(parsedDate)
                        : (r.date.length >= 10 ? r.date.substring(5) : r.date),
                    value: r.expenditureKcal,
                    bandLow: r.expenditureKcal - sigma,
                    bandHigh: r.expenditureKcal + sigma,
                  );
                }).toList(),
                accentColor: AppTheme.expenditure,
                unitLabel: 'kcal',
                decimals: 0,
              ),
            ],
            const SizedBox(height: 10),
            Text(
              isPaused
                  ? 'Expenditure updates paused due to ${expenditureState.consecutiveMissingDays} days of missing logs. Resume logging to reactivate.'
                  : 'Smart expenditure tracking adapts to your true metabolism over time.',
              style: AppTypography.bodySmall.copyWith(
                fontSize: 12,
                color: AppTheme.textSecondary,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
