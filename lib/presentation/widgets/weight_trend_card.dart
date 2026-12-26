import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sique/domain/algorithms/goal_eta_calculator.dart';
import 'package:sique/domain/algorithms/weight_trend_v2.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/animated_primitives.dart';
import 'package:sique/presentation/widgets/charts/metabolic_series_chart.dart';
import 'package:sique/presentation/widgets/charts/sique_sparkline.dart';
import 'package:sique/utils/unit_formatter.dart';
import 'package:sique/presentation/widgets/sique_illustrations.dart';
import 'package:sique/presentation/widgets/sique_lottie.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Weight Trend Card displaying smoothed trend weight vs raw scale observation,
/// water-weight noise range, interactive trend chart, and Goal ETA.
class WeightTrendCard extends StatefulWidget {
  const WeightTrendCard({
    super.key,
    required this.latestTrendPoint,
    required this.onLogWeightTap,
    this.trendSeries = const [],
    this.targetWeightKg,
    this.weeklyRatePct,
    this.useLbs = false,
    this.compact = false,
    this.goalMilestoneCelebrated = false,
    this.onGoalMilestoneReached,
    this.onAnalyticsTap,
  });

  static final DateFormat _shortDateFmt = DateFormat('MMM d');

  final WeightTrendPoint? latestTrendPoint;
  final VoidCallback onLogWeightTap;
  final List<WeightTrendPoint> trendSeries;
  final double? targetWeightKg;
  final double? weeklyRatePct;
  final bool useLbs;
  final bool compact;
  final bool goalMilestoneCelebrated;
  final VoidCallback? onGoalMilestoneReached;
  final VoidCallback? onAnalyticsTap;

  @override
  State<WeightTrendCard> createState() => _WeightTrendCardState();
}

class _WeightTrendCardState extends State<WeightTrendCard> {
  String? _dispatchedGoalKey;

  double _toDisplay(double kg) =>
      widget.useLbs ? UnitFormatter.kgToLbs(kg) : kg;

  ({bool atGoal, String? etaText}) _computeGoalStatus() {
    final point = widget.latestTrendPoint;
    final targetKg = widget.targetWeightKg;
    if (point == null || targetKg == null) {
      return (atGoal: false, etaText: null);
    }
    final ratePct = (widget.weeklyRatePct ?? 0).abs();
    if (ratePct < 0.05) return (atGoal: false, etaText: null);
    final estimate = GoalEtaCalculator.estimateLinear(
      currentWeightKg: point.trendWeightKg,
      targetWeightKg: targetKg,
      weeklyRatePct: ratePct,
      atGoalThresholdKg: 0.25,
    );
    if (estimate.atGoal) {
      return (atGoal: true, etaText: 'Goal weight reached!');
    }
    final weeks = estimate.weeks;
    if (weeks == null) return (atGoal: false, etaText: null);
    return (
      atGoal: false,
      etaText: 'Est. Goal ETA: ~$weeks ${weeks == 1 ? 'week' : 'weeks'}',
    );
  }

  void _maybeDispatchGoalMilestone(bool atGoal) {
    final targetKg = widget.targetWeightKg;
    if (!atGoal ||
        widget.goalMilestoneCelebrated ||
        widget.onGoalMilestoneReached == null ||
        targetKg == null) {
      return;
    }
    final key = targetKg.toStringAsFixed(1);
    if (_dispatchedGoalKey == key) return;
    _dispatchedGoalKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppHaptics.milestoneBloom();
        widget.onGoalMilestoneReached?.call();
      }
    });
  }

  Widget _buildGoalMilestoneBadge(SiqueColors sc, {bool compact = false}) {
    final label = widget.goalMilestoneCelebrated
        ? 'Maintaining at goal weight'
        : 'Goal weight reached!';
    return Semantics(
      container: true,
      liveRegion: !widget.goalMilestoneCelebrated,
      excludeSemantics: true,
      label: label,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 6 : 8,
          vertical: compact ? 3 : 4,
        ),
        decoration: BoxDecoration(
          color: sc.success.withValues(alpha: 0.14),
          borderRadius: AppRadii.concentricBorderRadius(
            AppRadii.xl,
            const EdgeInsets.all(12),
            min: 8.0,
          ),
          border: Border.all(color: sc.success.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.goalMilestoneCelebrated)
              Icon(
                Icons.check_circle_outline_rounded,
                size: compact ? 12 : 14,
                color: sc.success,
              )
            else if (compact)
              Icon(Icons.emoji_events_rounded, size: 12, color: sc.success)
            else
              SiqueLottie(
                assetPath: SiqueLottie.goalMilestoneTrophy,
                size: 20,
                fallback: Icon(
                  Icons.emoji_events_rounded,
                  size: 14,
                  color: sc.success,
                ),
              ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: compact ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.numericCaption.copyWith(
                  fontSize: compact ? 10 : 11,
                  fontWeight: FontWeight.w700,
                  color: sc.success,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final latestTrendPoint = widget.latestTrendPoint;
    final trendSeries = widget.trendSeries;
    final targetWeightKg = widget.targetWeightKg;
    final useLbs = widget.useLbs;
    final compact = widget.compact;
    final onLogWeightTap = widget.onLogWeightTap;
    final unit = UnitFormatter.weightUnit(useLbs: useLbs);
    final goalStatus = _computeGoalStatus();
    final goalEtaText = goalStatus.etaText;
    final isAtGoal = goalStatus.atGoal;
    _maybeDispatchGoalMilestone(isAtGoal);
    final semanticsLabel = latestTrendPoint != null
        ? 'Weight Trend: ${_toDisplay(latestTrendPoint.trendWeightKg).toStringAsFixed(1)} $unit trend, ${_toDisplay(latestTrendPoint.scaleWeightKg).toStringAsFixed(1)} $unit raw scale.'
        : 'Weight Trend: No weight entries logged yet.';

    if (compact) {
      final hasWeight = latestTrendPoint != null;
      final weightText = latestTrendPoint != null
          ? _toDisplay(latestTrendPoint.trendWeightKg).toStringAsFixed(1)
          : '–';
      return Semantics(
        label: semanticsLabel,
        container: true,
        child: SiqueTonalCard(
          onTap: (hasWeight && widget.onAnalyticsTap != null)
              ? widget.onAnalyticsTap
              : onLogWeightTap,
          padding: const EdgeInsets.all(16.0),
          borderRadius: AppRadii.cardLarge,
          backgroundColor: sc.cardSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Weight Trend',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: sc.textSecondary,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: sc.textMuted,
                  ),
                ],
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
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: sc.textPrimary,
                        letterSpacing: -0.7,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      hasWeight ? unit : '$unit · Log',
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: sc.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (trendSeries.isNotEmpty)
                SiqueSparkline(
                  values: trendSeries
                      .map((p) => _toDisplay(p.trendWeightKg))
                      .toList(growable: false),
                  color: sc.trendWeight,
                  height: 28,
                  showAreaFill: true,
                )
              else
                Container(
                  height: 28,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'No entries yet',
                    style: AppTypography.bodySmall.copyWith(
                      fontSize: 11,
                      color: sc.textMuted,
                    ),
                  ),
                ),
              if (isAtGoal) ...[
                const SizedBox(height: 8),
                _buildGoalMilestoneBadge(sc, compact: true),
              ],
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
        borderRadius: AppRadii.cardLarge,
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
                      foregroundColor: sc.accent,
                      side: BorderSide(color: sc.accent, width: 1),
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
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
                'Log weight to start trend.',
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
                            value: _toDisplay(latestTrendPoint.trendWeightKg),
                            formatter: (v) => v.toStringAsFixed(1),
                            style: AppTypography.numericLarge.copyWith(
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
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
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: sc.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: sc.cardBorder, width: 1),
                      ),
                      child: Text(
                        'Scale: ${_toDisplay(latestTrendPoint.scaleWeightKg).toStringAsFixed(1)} $unit',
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
                      .map(
                        (p) => ChartSeriesPoint(
                          dateLabel: WeightTrendCard._shortDateFmt.format(
                            p.date,
                          ),
                          value: _toDisplay(p.trendWeightKg),
                          bandLow: _toDisplay(p.noiseMinKg),
                          bandHigh: _toDisplay(p.noiseMaxKg),
                          scatterValue: _toDisplay(p.scaleWeightKg),
                        ),
                      )
                      .toList(),
                  accentColor: sc.trendWeight,
                  unitLabel: unit,
                  decimals: 1,
                  targetLineValue: targetWeightKg != null
                      ? _toDisplay(targetWeightKg)
                      : null,
                  targetLineLabel: targetWeightKg != null
                      ? 'Goal: ${_toDisplay(targetWeightKg).toStringAsFixed(1)} $unit'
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
                      'Water noise range: ${_toDisplay(latestTrendPoint.noiseMinKg).toStringAsFixed(1)} – ${_toDisplay(latestTrendPoint.noiseMaxKg).toStringAsFixed(1)} $unit (±1.5%)',
                      maxLines: 2,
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
              if (isAtGoal)
                _buildGoalMilestoneBadge(sc)
              else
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
                        maxLines: 2,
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
