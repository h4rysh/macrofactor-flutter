import 'package:meta/meta.dart';
import 'package:sique/domain/algorithms/anthropometric_service.dart';
import 'package:sique/domain/algorithms/weight_trend_v2.dart';
import 'package:sique/domain/models/body_measurement_entry.dart';

/// Result of waist EWMA smoothing and silent recomposition analysis.
@immutable
class RecompositionAnalysis {
  const RecompositionAnalysis({
    this.smoothedWaistCm,
    this.waistDelta14dCm,
    this.isSilentRecomposition = false,
  });

  final double? smoothedWaistCm;
  final double? waistDelta14dCm;
  final bool isSilentRecomposition;
}

/// Centralized waist-EWMA and silent recomposition analyzer.
///
/// Replaces duplicated waist-smoothing loops across providers and snapshot builders.
class RecompositionAnalyzer {
  const RecompositionAnalyzer._();

  /// Computes time-aware 1D EWMA waist circumference, 14-day waist delta, and
  /// whether silent recomposition is active given [weightDelta7DayKg].
  static RecompositionAnalysis analyze({
    required List<BodyMeasurementEntry> measurements,
    double? weightDelta7DayKg,
  }) {
    final waistEntries = measurements.where((m) => m.waistCm != null).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    if (waistEntries.isEmpty) {
      return const RecompositionAnalysis();
    }

    var smoothed = waistEntries.first.waistCm!;
    final series = <({DateTime date, double value})>[
      (date: waistEntries.first.date, value: smoothed),
    ];
    for (var i = 1; i < waistEntries.length; i++) {
      smoothed = AnthropometricService.smoothCircumference(
        currentObservedCm: waistEntries[i].waistCm!,
        previousSmoothedCm: smoothed,
        deltaDays: waistEntries[i].date
            .difference(waistEntries[i - 1].date)
            .inDays,
      );
      series.add((date: waistEntries[i].date, value: smoothed));
    }

    final currentWaist = series.last.value;
    double? waistDelta14d;
    if (series.length >= 2) {
      final anchor = series.lastWhere(
        (s) => series.last.date.difference(s.date).inDays >= 14,
        orElse: () => series.first,
      );
      if (series.last.date.difference(anchor.date).inDays >= 14) {
        waistDelta14d = currentWaist - anchor.value;
      }
    }

    final isSilentRecomp = (waistDelta14d != null && weightDelta7DayKg != null)
        ? AnthropometricService.isSilentRecomposition(
            weightDelta7DayKg: weightDelta7DayKg,
            smoothedWaistDelta14DayCm: waistDelta14d,
          )
        : false;

    return RecompositionAnalysis(
      smoothedWaistCm: currentWaist,
      waistDelta14dCm: waistDelta14d,
      isSilentRecomposition: isSilentRecomp,
    );
  }

  /// Evaluates silent recomposition directly from raw scale weights and body
  /// measurements, using bidirectional WeightTrendV2 smoothing when >= 5 weigh-ins
  /// are available.
  static bool isSilentRecompositionFromLogs({
    required List<ScaleWeightEntry> weights,
    required List<BodyMeasurementEntry> measurements,
  }) {
    if (measurements.length < 2 || weights.length < 2) return false;

    final double weightDelta7Day;
    if (weights.length >= 5) {
      final trendSeries = WeightTrendV2Series.compute(
        entries: weights
            .map((w) => ScaleWeightEntry(date: w.date, weightKg: w.weightKg))
            .toList(),
        bidirectional: true,
      );
      if (trendSeries.points.length < 2) return false;
      final latestTrend = trendSeries.points.last;
      if (latestTrend.date.difference(trendSeries.points.first.date).inDays <
          7) {
        return false;
      }
      final anchorTrend = trendSeries.points.lastWhere(
        (p) => latestTrend.date.difference(p.date).inDays >= 7,
        orElse: () => trendSeries.points.first,
      );
      weightDelta7Day = latestTrend.trendWeightKg - anchorTrend.trendWeightKg;
    } else {
      final sortedWeights = List.of(weights)
        ..sort((a, b) => a.date.compareTo(b.date));
      final latestWeightEntry = sortedWeights.last;
      if (latestWeightEntry.date.difference(sortedWeights.first.date).inDays <
          7) {
        return false;
      }
      final anchorWeightEntry = sortedWeights.lastWhere(
        (w) => latestWeightEntry.date.difference(w.date).inDays >= 7,
        orElse: () => sortedWeights.first,
      );
      weightDelta7Day = latestWeightEntry.weightKg - anchorWeightEntry.weightKg;
    }

    return analyze(
      measurements: measurements,
      weightDelta7DayKg: weightDelta7Day,
    ).isSilentRecomposition;
  }
}
