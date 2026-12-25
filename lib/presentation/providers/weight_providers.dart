import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/expenditure_kalman_v5.dart';
import 'package:sique/domain/algorithms/recomposition_analyzer.dart';
import 'package:sique/domain/algorithms/weight_trend_v2.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/cloud_sync_providers.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/providers/expenditure_providers.dart';
import 'package:sique/presentation/providers/notification_providers.dart';
import 'package:sique/presentation/providers/profile_providers.dart';
import 'package:sique/presentation/providers/strategy_providers.dart';

/// Notifier for scale weight observations.
class WeightLogsNotifier extends StateNotifier<List<ScaleWeightEntry>> {
  WeightLogsNotifier(this._db, [this._ref]) : super([]) {
    refresh();
  }

  final AppDatabase _db;
  final Ref? _ref;

  void refresh() {
    state = _db.getAllWeightLogs();
  }

  void logWeight(
    String date,
    double weightKg,
    String? note, {
    String source = 'manual',
  }) {
    _db.insertWeightLog(date, weightKg, note, source: source);
    refresh();
    if (_ref != null) {
      _ref.invalidate(userProfileProvider);
      final updatedProfile = _ref.read(userProfileProvider);
      _ref
          .read(weeklyMacroProgramProvider.notifier)
          .regenerateFromProfile(updatedProfile);
      _ref.read(expenditureSyncServiceProvider).syncCurrent();
      _ref.read(notificationReconcilerProvider)();
      final parsedDate = DateTime.tryParse(date);
      if (parsedDate != null) {
        _ref.read(cloudSyncStateProvider.notifier).syncWeightLog(
              ScaleWeightEntry(
                date: parsedDate,
                weightKg: weightKg,
                note: note,
                source: source,
              ),
            );
      }
    }
  }

  void deleteWeight(String date) {
    _db.deleteWeightLogForDate(date);
    refresh();
    if (_ref != null) {
      _ref.invalidate(userProfileProvider);
      final updatedProfile = _ref.read(userProfileProvider);
      _ref
          .read(weeklyMacroProgramProvider.notifier)
          .regenerateFromProfile(updatedProfile);
      _ref.read(expenditureSyncServiceProvider).syncCurrent();
      _ref.read(notificationReconcilerProvider)();
      _ref.read(cloudSyncStateProvider.notifier).deleteWeightLog(date);
    }
  }
}

final weightLogsProvider =
    StateNotifierProvider<WeightLogsNotifier, List<ScaleWeightEntry>>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  return WeightLogsNotifier(db, ref);
});

/// Smoothed bidirectional Weight Trend series with noise envelopes.
final weightTrendSeriesProvider = Provider<List<WeightTrendPoint>>((ref) {
  final weights = ref.watch(weightLogsProvider);
  if (weights.isEmpty) return const [];
  return WeightTrendV2Series.compute(entries: weights, bidirectional: true)
      .points;
});

/// Latest smoothed trend weight value.
final latestTrendWeightProvider = Provider<WeightTrendPoint?>((ref) {
  final series = ref.watch(weightTrendSeriesProvider);
  if (series.isEmpty) return null;
  return series.last;
});

/// 3-band probabilistic Goal ETA projection (with Recomp & Singularity guards).
final goalEtaProjectionProvider = Provider<GoalEtaProjection>((ref) {
  final exp = ref.watch(expenditureStateProvider);
  final profile = ref.watch(userProfileProvider);
  final trendSeries = ref.watch(weightTrendSeriesProvider);
  ref.watch(bodyMeasurementsProvider);
  final db = ref.watch(databaseProvider);
  final clock = ref.watch(clockProvider);
  final now = clock();

  double observedVelKgWk = 0.0;
  if (trendSeries.length >= 2) {
    final latest = trendSeries.last;
    final anchor = trendSeries.lastWhere(
      (p) => latest.date.difference(p.date).inDays >= 14,
      orElse: () => trendSeries.first,
    );
    final rawDays = latest.date.difference(anchor.date).inDays;
    if (rawDays >= 7) {
      observedVelKgWk = ((latest.trendWeightKg - anchor.trendWeightKg) /
              rawDays.clamp(7, 365)) *
          7.0;
    }
  }

  final measurements = db.bodyMeasurementsDao.getRecentMeasurements(limit: 30);
  final recomp = RecompositionAnalyzer.analyze(
    measurements: measurements,
    weightDelta7DayKg: observedVelKgWk,
  );

  final goalStr = switch (profile.goalType) {
    GoalType.fatLoss => 'lose',
    GoalType.muscleGain => 'gain',
    GoalType.maintenance => 'maintain',
  };

  return GoalEtaCalculator.compute(
    now: now,
    trendWeightKg:
        exp.trendWeightKg > 0 ? exp.trendWeightKg : profile.currentWeightKg,
    goalWeightKg: profile.targetWeightKg,
    goalType: goalStr,
    targetRatePctPerWeek: profile.weeklyRateOfChangePct,
    observedVelocityKgPerWeek: observedVelKgWk,
    expenditureKcal: exp.expenditureKcal,
    expenditureVariance: exp.variance,
    isSilentRecomp: recomp.isSilentRecomposition,
    currentWaistCm: recomp.smoothedWaistCm,
    waistDelta14Cm: recomp.waistDelta14dCm,
    heightCm: profile.heightCm,
  );
});
