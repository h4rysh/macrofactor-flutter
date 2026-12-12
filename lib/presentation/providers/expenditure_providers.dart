import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/expenditure_kalman_v5.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/providers/expenditure_sync_service.dart';
import 'package:sique/presentation/providers/food_log_providers.dart';
import 'package:sique/presentation/providers/lifestyle_providers.dart';
import 'package:sique/presentation/providers/profile_providers.dart';
import 'package:sique/presentation/providers/weight_providers.dart';
import 'package:sique/presentation/providers/workout_providers.dart';

export 'package:sique/presentation/providers/expenditure_sync_service.dart'
    show ExpenditureComputationResult, ExpenditureSyncService;

final _expenditureComputationProvider =
    Provider<ExpenditureComputationResult>((ref) {
  ref.watch(userDataEpochProvider);
  final profile = ref.watch(userProfileProvider);
  final weights = ref.watch(weightLogsProvider);
  final db = ref.watch(databaseProvider);
  ref.watch(foodLogsRevisionProvider);
  ref.watch(expenditureSettingsRevisionProvider);
  ref.watch(biometricsRevisionProvider);
  ref.watch(workoutSessionsProvider);
  ref.watch(bodyMeasurementsProvider);
  ref.watch(fastingSessionProvider);
  final dayCompletions = ref.watch(dayCompletionsProvider);
  final now = ref.watch(clockProvider)();

  return ExpenditureSyncService.compute(
    db: db,
    profile: profile,
    weights: weights,
    dayCompletions: dayCompletions,
    now: now,
  );
});

/// Explicit persistence service provider for writing expenditure history to SQLite.
final expenditureSyncServiceProvider = Provider<ExpenditureSyncService>((ref) {
  final db = ref.watch(databaseProvider);
  return ExpenditureSyncService(
    db,
    () => ref.read(_expenditureComputationProvider).completedRecords,
  );
});

/// Dynamic Joint Kalman Filter (V5) Expenditure Tracker.
final expenditureStateProvider = Provider<ExpenditureState>((ref) {
  return ref.watch(_expenditureComputationProvider).state;
});

/// Notifier exposing the autonomous day-classification driver summary and
/// 1-tap excluded-day override action (`day_completions[t] = 1`).
class ExpenditureDriverSummaryNotifier
    extends StateNotifier<ExpenditureDriverSummary> {
  ExpenditureDriverSummaryNotifier(this._ref, super.initialState);

  final Ref _ref;

  /// Persists `day_completions[dateStr] = true` (`1`) for the active tenant and
  /// triggers immediate Kalman + driver summary recomputation.
  void overrideExcludedDayComplete(String dateStr) {
    _ref
        .read(dayCompletionsProvider.notifier)
        .overrideExcludedDayComplete(dateStr);
  }
}

/// Transparent driver summary for expenditure analytics & excluded-day overrides.
final expenditureDriverSummaryProvider = StateNotifierProvider<
    ExpenditureDriverSummaryNotifier, ExpenditureDriverSummary>((ref) {
  final summary = ref.watch(_expenditureComputationProvider).summary;
  return ExpenditureDriverSummaryNotifier(ref, summary);
});

/// Chronological expenditure history series for interactive analytics charts.
final expenditureHistorySeriesProvider =
    Provider<List<ExpenditureRecord>>((ref) {
  final computed = ref.watch(_expenditureComputationProvider);
  final current = computed.state;
  final series = computed.completedRecords;
  if (series.isEmpty) {
    final db = ref.watch(databaseProvider);
    final persisted = db.getExpenditureHistory();
    if (persisted.isNotEmpty) return persisted;
    return current.confidence > 0
        ? [ExpenditureRecord.fromState(current)]
        : const [];
  }
  final todayStr = DateFormat('yyyy-MM-dd').format(current.date);
  if (series.last.date == todayStr) return series;
  return [...series, ExpenditureRecord.fromState(current)];
});
