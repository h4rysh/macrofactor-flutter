import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sique/domain/algorithms/goal_eta_calculator.dart';
import 'package:sique/domain/algorithms/weight_trend_v2.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/animated_primitives.dart';
import 'package:sique/presentation/widgets/charts/metabolic_series_chart.dart';
import 'package:sique/utils/unit_formatter.dart';
import 'package:sique/presentation/widgets/sique_illustrations.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Weight Trend Card displaying smoothed trend weight vs raw scale observation,
/// water-weight noise range, interactive trend chart, and Goal ETA.
class WeightTrendCard extends StatelessWidget {
  const WeightTrendCard({
    super.key,
    required this.latestTrendPoint,
    required this.onLogWeightTap,
    this.trendSeries = const [],
    this.targetWeightKg,
    this.weeklyRatePct,
    this.useLbs = false,
    this.compact = false,
  });

  static final DateFormat _shortDateFmt = DateFormat('MMM d');

  final WeightTrendPoint? latestTrendPoint;
  final VoidCallback onLogWeightTap;
  final List<WeightTrendPoint> trendSeries;
  final double? targetWeightKg;
  final double? weeklyRatePct;
  final bool useLbs;
  final bool compact;

  double _toDisplay(double kg) => useLbs ? UnitFormatter.kgToLbs(kg) : kg;

  String? _computeGoalEtaText() {
    if (latestTrendPoint == null || targetWeightKg == null) return null;
    final ratePct = (weeklyRatePct ?? 0).abs();
    if (ratePct < 0.05) return null;
    final estimate = GoalEtaCalculator.estimateLinear(
      currentWeightKg: latestTrendPoint!.trendWeightKg,
      targetWeightKg: targetWeightKg!,
      weeklyRatePct: ratePct,
      atGoalThresholdKg: 0.25,
    );
    if (estimate.atGoal) return 'Goal weight reached!';
    final weeks = estimate.weeks;
    if (weeks == null) return null;
    return 'Est. Goal ETA: ~$weeks ${weeks == 1 ? 'week' : 'weeks'}';
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final unit = UnitFormatter.weightUnit(useLbs: useLbs);
    final goalEtaText = _computeGoalEtaText();
    final semanticsLabel = latestTrendPoint != null
        ? 'Weight Trend: ${_toDisplay(latestTrendPoint!.trendWeightKg).toStringAsFixed(1)} $unit trend, ${_toDisplay(latestTrendPoint!.scaleWeightKg).toStringAsFixed(1)} $unit raw scale.'
        : 'Weight Trend: No weight entries logged yet.';

    if (compact) {
      final hasWeight = latestTrendPoint != null;
      final weightText = hasWeight
          ? _toDisplay(latestTrendPoint!.trendWeightKg).toStringAsFixed(1)
          : '—';
      return Semantics(
        label: semanticsLabel,
        container: true,
        child: SiqueTonalCard(
          onTap: onLogWeightTap,
          padding: const EdgeInsets.all(16.0),
          borderRadius: BorderRadius.circular(18),
          backgroundColor: sc.cardSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Weight Trend',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: sc.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      weightText,
                      style: AppTypography.numericMedium.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: sc.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      hasWeight ? unit : '$unit · Tap to log',
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 12,
                        color: sc.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 28,
                width: double.infinity,
                child: CustomPaint(
                  painter: _CompactWeightSparklinePainter(
                    values: trendSeries
                        .map((p) => _toDisplay(p.trendWeightKg))
                        .toList(growable: false),
                    color: sc.expenditure,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Semantics(
      label: semanticsLabel,
      container: true,
      child: SiqueTonalCard(
        padding: const EdgeInsets.all(20.0),
        borderRadius: BorderRadius.circular(18),
        backgroundColor: sc.cardSurface,
        borderColor: sc.trendWeight.withValues(alpha: 0.18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: sc.trendWeight.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.show_chart,
                          size: 16,
                          color: sc.trendWeight,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Weight Trend',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: AppTypography.titleSmall.copyWith(
                            color: sc.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: onLogWeightTap,
                    icon: const Icon(Icons.add, size: 14),
                    label: const Text('Log Scale'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: sc.calories,
                      side: BorderSide(color: sc.calories, width: 1),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 6),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      textStyle: AppTypography.labelSmall.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (latestTrendPoint == null) ...[
              const Center(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: SiqueTrendWaveIllustration(size: 96),
                ),
              ),
              Text(
                'No Scale Entries Yet',
                style: AppTypography.headlineSmall.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: sc.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Log your morning weight to activate zero-phase trend smoothing.',
                style: AppTypography.bodySmall.copyWith(
                  fontSize: 12,
                  color: sc.textSecondary,
                ),
              ),
            ] else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          AnimatedCountText(
                            value: _toDisplay(latestTrendPoint!.trendWeightKg),
                            formatter: (v) => v.toStringAsFixed(1),
                            style: AppTypography.numericLarge.copyWith(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              color: sc.textPrimary,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$unit trend',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: sc.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: sc.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: sc.cardBorder, width: 1),
                      ),
                      child: Text(
                        'Scale: ${_toDisplay(latestTrendPoint!.scaleWeightKg).toStringAsFixed(1)} $unit',
                        style: AppTypography.numericCaption.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: sc.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (trendSeries.length >= 2) ...[
                const SizedBox(height: 14),
                MetabolicSeriesChart(
                  points: trendSeries
                      .map((p) => ChartSeriesPoint(
                            dateLabel: _shortDateFmt.format(p.date),
                            value: _toDisplay(p.trendWeightKg),
                            bandLow: _toDisplay(p.noiseMinKg),
                            bandHigh: _toDisplay(p.noiseMaxKg),
                            scatterValue: _toDisplay(p.scaleWeightKg),
                          ))
                      .toList(),
                  accentColor: sc.trendWeight,
                  unitLabel: unit,
                  decimals: 1,
                  targetLineValue: targetWeightKg != null
                      ? _toDisplay(targetWeightKg!)
                      : null,
                  targetLineLabel: targetWeightKg != null
                      ? 'Goal: ${_toDisplay(targetWeightKg!).toStringAsFixed(1)} $unit'
                      : null,
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.water_drop_outlined,
                    size: 14,
                    color: sc.neutralInfo,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Water noise range: ${_toDisplay(latestTrendPoint!.noiseMinKg).toStringAsFixed(1)} – ${_toDisplay(latestTrendPoint!.noiseMaxKg).toStringAsFixed(1)} $unit (±1.5%)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.numericCaption.copyWith(
                        fontSize: 11,
                        color: sc.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.auto_graph_rounded,
                    size: 14,
                    color: sc.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      goalEtaText ??
                          'Steady progress (pacing adapts to actual trend)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.numericCaption.copyWith(
                        fontSize: 11,
                        color: sc.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CompactWeightSparklinePainter extends CustomPainter {
  const _CompactWeightSparklinePainter({
    required this.values,
    required this.color,
  });

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    if (values.length < 2) {
      final y = size.height * 0.5;
      canvas.drawLine(Offset(0, y), Offset(size.width - 4, y), linePaint);
      canvas.drawCircle(Offset(size.width - 4, y), 3.5, dotPaint);
      return;
    }

    var minVal = values.first;
    var maxVal = values.first;
    for (final v in values) {
      if (v < minVal) minVal = v;
      if (v > maxVal) maxVal = v;
    }
    final range = maxVal - minVal;
    final usableHeight = size.height - 8;
    final usableWidth = size.width - 6;

    final path = Path();
    Offset lastPoint = Offset.zero;
    for (int i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * usableWidth;
      final normY = range > 0 ? (values[i] - minVal) / range : 0.5;
      final y = 4 + (1.0 - normY) * usableHeight;
      final pt = Offset(x, y);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
      lastPoint = pt;
    }

    canvas.drawPath(path, linePaint);
    canvas.drawCircle(lastPoint, 3.5, dotPaint);
  }

  @override
  bool shouldRepaint(_CompactWeightSparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}
