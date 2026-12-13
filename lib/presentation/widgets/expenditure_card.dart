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
    this.compact = false,
    this.onTap,
  });

  static final DateFormat _shortDateFmt = DateFormat('MMM d');

  final ExpenditureState expenditureState;
  final List<ExpenditureRecord> historySeries;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final confidencePct = (expenditureState.confidence * 100).round();
    final isPaused = expenditureState.isPaused;
    final semanticsLabel =
        'Daily Energy Expenditure: ${expenditureState.expenditureKcal.round()} calories per day, '
        'estimated with $confidencePct% confidence'
        '${isPaused ? ", algorithm paused" : ""}.';

    if (compact) {
      final kcalRounded = expenditureState.expenditureKcal.round();
      final kcalFormatted = NumberFormat('#,##0').format(kcalRounded);
      return Semantics(
        label: semanticsLabel,
        container: true,
        child: SiqueTonalCard(
          onTap: onTap,
          padding: const EdgeInsets.all(16.0),
          borderRadius: BorderRadius.circular(18),
          backgroundColor: sc.cardSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Energy Expenditure',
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
                      kcalFormatted,
                      style: AppTypography.numericMedium.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: sc.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'kcal/day',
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
                  painter: _CompactSparklinePainter(
                    values: historySeries
                        .map((r) => r.expenditureKcal)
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
        onTap: onTap,
        padding: const EdgeInsets.all(20.0),
        borderRadius: BorderRadius.circular(18),
        backgroundColor: sc.cardSurface,
        borderColor: sc.expenditure.withValues(alpha: 0.18),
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
                          color: sc.expenditure.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.bolt,
                          size: 16,
                          color: sc.expenditure,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Energy Expenditure',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: AppTypography.titleSmall.copyWith(
                            color: sc.textPrimary,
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
                          ? sc.warning.withValues(alpha: 0.15)
                          : sc.expenditure.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isPaused ? sc.warning : sc.expenditure,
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
                          color: isPaused ? sc.warning : sc.expenditure,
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
                      color: sc.textPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'kcal / day',
                    style: AppTypography.bodyMedium.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: sc.textSecondary,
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
                accentColor: sc.expenditure,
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
                color: sc.textSecondary,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactSparklinePainter extends CustomPainter {
  const _CompactSparklinePainter({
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
  bool shouldRepaint(_CompactSparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}
