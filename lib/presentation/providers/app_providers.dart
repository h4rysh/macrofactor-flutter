import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/anthropometric_service.dart';
import 'package:sique/domain/algorithms/day_intake_classifier.dart';
import 'package:sique/domain/algorithms/expenditure_kalman_v4.dart';
import 'package:sique/domain/algorithms/expenditure_kalman_v5.dart';
import 'package:sique/domain/algorithms/weight_trend_v2.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/strategy_providers.dart';
import 'package:sique/presentation/providers/workout_providers.dart';

export 'auth_providers.dart';
export 'health_sync_providers.dart';
export 'logging_streak_provider.dart';
export 'strategy_providers.dart';
export 'workout_providers.dart';

/// Database singleton provider, overridden in main() or tests.
final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError(
      'databaseProvider must be overridden in ProviderScope');
});

/// System clock provider, defaulting to real wall clock [DateTime.now].
/// Overridable in widget and golden tests to ensure deterministic time rendering.
final clockProvider = Provider<DateTime Function()>((ref) {
  return () => DateTime.now();
});

/// Currently selected date in the dashboard and food log (YYYY-MM-DD).
final selectedDateProvider = StateProvider<String>((ref) {
  final clock = ref.watch(clockProvider);
  return DateFormat('yyyy-MM-dd').format(clock());
});

/// Root reactive user session epoch provider incremented whenever active user
/// logs out, deletes account, or switches sessions, forcing all user data
/// stores to rebuild.
final userDataEpochProvider = StateProvider<int>((ref) => 0);

/// Global revision counter tracking food log additions, edits, and deletions.
final foodLogsRevisionProvider = StateProvider<int>((ref) => 0);
final foodLogSettingsRevisionProvider = StateProvider<int>((ref) => 0);

/// Revision counter tracking expenditure algorithm settings changes (e.g. sensitivity).
final expenditureSettingsRevisionProvider = StateProvider<int>((ref) => 0);

/// Revision counter tracking daily biometrics (steps) sync/updates.
final biometricsRevisionProvider = StateProvider<int>((ref) => 0);

/// Revision counter tracking challenge settings changes (e.g. retired templates, extreme wildcards).
final challengeSettingsRevisionProvider = StateProvider<int>((ref) => 0);

/// Manages day completion status and exposes toggle / set / override capabilities.
class DayCompletionsNotifier extends StateNotifier<Map<String, bool>> {
  DayCompletionsNotifier(this._db) : super({}) {
    refresh();
  }

  final AppDatabase _db;

  void refresh() {
    state = _db.getDayCompletions();
  }

  void toggleDayComplete(String date) {
    final current = isDayComplete(date);
    setDayComplete(date, !current);
  }

  void setDayComplete(String date, bool isComplete) {
    _db.setDayComplete(date, isComplete);
    state = {...state, date: isComplete};
  }

  /// Persists `day_completions[dateStr] = true` (1) for the active tenant,
  /// triggering reactive Kalman expenditure + excluded-day driver summary
  /// recomputation via `dayCompletionsProvider` watchers.
  void overrideExcludedDayComplete(String dateStr) {
    setDayComplete(dateStr, true);
  }

  bool isDayComplete(String date) {
    if (state.containsKey(date)) return state[date]!;
    return _db.isDayComplete(date);
  }
}

final dayCompletionsProvider =
    StateNotifierProvider<DayCompletionsNotifier, Map<String, bool>>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  return DayCompletionsNotifier(db);
});

/// Default user profile when app is first installed.
const defaultUserProfile = UserProfile(
  id: 'usr_me',
  name: 'Athlete',
  currentWeightKg: 75.0,
  targetWeightKg: 70.0,
  heightCm: 175.0,
  age: 28,
  isMale: true,
  goalType: GoalType.fatLoss,
  programMode: ProgramMode.coached,
  weeklyRateOfChangePct: -0.5,
  proteinPreference: ProteinPreference.high,
  calorieFloor: 1400.0,
  baselineExpenditureKcal: 2350.0,
);

/// User profile notifier managing goal configuration and persistence.
class UserProfileNotifier extends StateNotifier<UserProfile> {
  UserProfileNotifier(this._db, [this._ref]) : super(_loadInitial(_db));

  final AppDatabase _db;
  final Ref? _ref;

  static UserProfile _loadInitial(AppDatabase db) {
    final existing = db.getUserProfile();
    if (existing != null) return existing;
    db.saveUserProfile(defaultUserProfile);
    return defaultUserProfile;
  }

  void updateProfile(UserProfile newProfile, {bool regenerateProgram = true}) {
    final oldProfile = state;
    _db.saveUserProfile(newProfile);
    state = newProfile;

    if (regenerateProgram &&
        _ref != null &&
        (oldProfile.goalType != newProfile.goalType ||
            oldProfile.currentWeightKg != newProfile.currentWeightKg ||
            oldProfile.targetWeightKg != newProfile.targetWeightKg ||
            oldProfile.heightCm != newProfile.heightCm ||
            oldProfile.age != newProfile.age ||
            oldProfile.isMale != newProfile.isMale ||
            oldProfile.baselineExpenditureKcal !=
                newProfile.baselineExpenditureKcal ||
            oldProfile.weeklyRateOfChangePct !=
                newProfile.weeklyRateOfChangePct ||
            oldProfile.proteinPreference != newProfile.proteinPreference ||
            oldProfile.programMode != newProfile.programMode ||
            oldProfile.isInDietBreak != newProfile.isInDietBreak ||
            oldProfile.reverseDietPacing != newProfile.reverseDietPacing ||
            oldProfile.calorieFloor != newProfile.calorieFloor ||
            oldProfile.customCalories != newProfile.customCalories ||
            oldProfile.customProteinGrams != newProfile.customProteinGrams ||
            oldProfile.customCarbsGrams != newProfile.customCarbsGrams ||
            oldProfile.customFatGrams != newProfile.customFatGrams)) {
      final enteredReverse = oldProfile.reverseDietPacing == 'none' &&
          newProfile.reverseDietPacing != 'none';
      _ref.read(weeklyMacroProgramProvider.notifier).regenerateFromProfile(
            newProfile,
            applyReverseRamp: enteredReverse,
          );
    }
  }

  /// Syncs in-memory profile state after an atomic database transaction without
  /// triggering redundant persistence or regenerating the active macro program.
  void setProfileState(UserProfile profile) {
    state = profile;
  }
}

final userProfileProvider =
    StateNotifierProvider<UserProfileNotifier, UserProfile>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  return UserProfileNotifier(db, ref);
});

/// Notifier managing daily logged meals.
class DailyFoodLogsNotifier extends StateNotifier<List<FoodLogEntry>> {
  DailyFoodLogsNotifier(this._db, this._date, [this._ref]) : super([]) {
    refresh();
  }

  final AppDatabase _db;
  final String _date;
  final Ref? _ref;

  void _notifyMutation() {
    if (_ref != null) {
      _ref.read(foodLogsRevisionProvider.notifier).state++;
    }
  }

  void refresh() {
    state = _db.getFoodLogsForDate(_date);
  }

  int addFood(FoodLogEntry entry) {
    final id = _db.insertFoodLog(entry);
    refresh();
    _notifyMutation();
    return id;
  }

  void deleteFood(int id) {
    _db.deleteFoodLog(id);
    refresh();
    _notifyMutation();
  }

  void removeEntry(int? id) {
    if (id != null) {
      deleteFood(id);
    }
  }

  int restoreEntry(FoodLogEntry entry) {
    final id = _db.restoreFoodLog(entry);
    refresh();
    _notifyMutation();
    return id;
  }

  /// Copies all food entries from [fromDate] ('yyyy-MM-dd') into the current date.
  /// Returns the number of copied entries.
  int copyFromDate(String fromDate) {
    final sourceLogs = _db.getFoodLogsForDate(fromDate);
    if (sourceLogs.isEmpty) return 0;

    final targetParts = _date.split('-');
    if (targetParts.length != 3) return 0;
    final targetYear = int.tryParse(targetParts[0]);
    final targetMonth = int.tryParse(targetParts[1]);
    final targetDay = int.tryParse(targetParts[2]);
    if (targetYear == null || targetMonth == null || targetDay == null) {
      return 0;
    }
    final checkDate = DateTime(targetYear, targetMonth, targetDay);
    if (checkDate.year != targetYear ||
        checkDate.month != targetMonth ||
        checkDate.day != targetDay) {
      return 0;
    }

    _db.rawDb.execute('BEGIN TRANSACTION;');
    try {
      for (final src in sourceLogs) {
        final newLoggedAt = DateTime(
          targetYear,
          targetMonth,
          targetDay,
          src.loggedAt.hour,
          src.loggedAt.minute,
          src.loggedAt.second,
        );
        final newEntry = src.copyWith(
          id: 0,
          date: _date,
          loggedAt: newLoggedAt,
        );
        _db.insertFoodLog(newEntry);
      }
      _db.rawDb.execute('COMMIT;');
    } catch (_) {
      try {
        _db.rawDb.execute('ROLLBACK;');
      } catch (_) {}
      rethrow;
    }
    refresh();
    _notifyMutation();
    return sourceLogs.length;
  }

  int addEntry({
    required FoodItem food,
    required PortionUnit portionUnit,
    required double quantity,
    required MealType mealType,
    required OilModifier oilModifier,
    required DateTime loggedAt,
    double? oilGrams,
  }) {
    final nutrition = food.calculateNutrition(
      quantity: quantity,
      unit: portionUnit,
      oilModifier: oilModifier,
      oilGrams: oilGrams,
    );

    final entry = FoodLogEntry(
      id: 0,
      date: DateFormat('yyyy-MM-dd').format(loggedAt),
      mealType: mealType,
      foodId: food.id,
      foodName: food.name,
      servingQuantity: quantity,
      unitName: portionUnit.unitName,
      gramWeight: nutrition.totalGrams,
      calories: nutrition.calories,
      protein: nutrition.protein,
      carbs: nutrition.carbs,
      fat: nutrition.fat,
      fiber: nutrition.fiber,
      oilModifier: oilModifier,
      loggedAt: loggedAt,
      iconSvg: food.iconSvg,
    );
    return addFood(entry);
  }

  /// Atomically updates an existing food log entry in-place without delete+insert.
  void updateEntry({
    required int id,
    required FoodItem food,
    required PortionUnit portionUnit,
    required double quantity,
    required MealType mealType,
    required OilModifier oilModifier,
    required DateTime loggedAt,
    double? oilGrams,
  }) {
    final nutrition = food.calculateNutrition(
      quantity: quantity,
      unit: portionUnit,
      oilModifier: oilModifier,
      oilGrams: oilGrams,
    );

    final updated = FoodLogEntry(
      id: id,
      date: DateFormat('yyyy-MM-dd').format(loggedAt),
      mealType: mealType,
      foodId: food.id,
      foodName: food.name,
      servingQuantity: quantity,
      unitName: portionUnit.unitName,
      gramWeight: nutrition.totalGrams,
      calories: nutrition.calories,
      protein: nutrition.protein,
      carbs: nutrition.carbs,
      fat: nutrition.fat,
      fiber: nutrition.fiber,
      oilModifier: oilModifier,
      loggedAt: loggedAt,
      iconSvg: food.iconSvg,
    );
    _db.updateFoodLog(updated);
    refresh();
    _notifyMutation();
  }

  /// Batch-inserts multiple pre-built entries atomically so downstream Kalman
  /// and challenge providers recompute once instead of N times.
  void addEntries(List<FoodLogEntry> entries) {
    if (entries.isEmpty) return;
    _db.rawDb.execute('BEGIN TRANSACTION;');
    try {
      for (final entry in entries) {
        _db.insertFoodLog(entry);
      }
      _db.rawDb.execute('COMMIT;');
    } catch (_) {
      try {
        _db.rawDb.execute('ROLLBACK;');
      } catch (_) {}
      rethrow;
    }
    refresh();
    _notifyMutation();
  }
}

final dailyFoodLogsProvider =
    StateNotifierProvider<DailyFoodLogsNotifier, List<FoodLogEntry>>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  final date = ref.watch(selectedDateProvider);
  return DailyFoodLogsNotifier(db, date, ref);
});

/// Aggregate total calories and macronutrients consumed for selected date.
final dailyNutritionSummaryProvider = Provider<NutritionalValues>((ref) {
  final logs = ref.watch(dailyFoodLogsProvider);

  double totalCalories = 0.0;
  double totalProtein = 0.0;
  double totalCarbs = 0.0;
  double totalFat = 0.0;
  double totalFiber = 0.0;
  double totalGrams = 0.0;

  for (final entry in logs) {
    totalCalories += entry.effectiveCalories;
    totalProtein += entry.effectiveProtein;
    totalCarbs += entry.effectiveCarbs;
    totalFat += entry.effectiveFat;
    totalFiber += entry.effectiveFiber;
    totalGrams += entry.gramWeight < 0 ? 0.0 : entry.gramWeight;
  }

  return NutritionalValues(
    calories: totalCalories,
    protein: totalProtein,
    carbs: totalCarbs,
    fat: totalFat,
    fiber: totalFiber,
    totalGrams: totalGrams,
  );
});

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

  void logWeight(String date, double weightKg, String? note) {
    _db.insertWeightLog(date, weightKg, note);
    refresh();
    if (_ref != null) {
      _ref.invalidate(userProfileProvider);
      final updatedProfile = _ref.read(userProfileProvider);
      _ref
          .read(weeklyMacroProgramProvider.notifier)
          .regenerateFromProfile(updatedProfile);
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

class _WildcardOverlapWindow {
  const _WildcardOverlapWindow({
    required this.id,
    required this.startDate,
    required this.endDate,
    required this.exactDates,
    required this.isLowCal,
    required this.calorieCap,
    required this.minProteinG,
    required this.isFast,
  });

  final String id;
  final String startDate;
  final String endDate;
  final Set<String> exactDates;
  final bool isLowCal;
  final double? calorieCap;
  final double? minProteinG;
  final bool isFast;

  bool appliesToDate(String dStr) {
    if (exactDates.isNotEmpty) return exactDates.contains(dStr);
    return dStr.compareTo(startDate) >= 0 && dStr.compareTo(endDate) <= 0;
  }
}

List<_WildcardOverlapWindow> _loadWildcardOverlapWindows(AppDatabase db) {
  final windows = <_WildcardOverlapWindow>[];
  try {
    final hitDatesByChallenge = <String, Set<String>>{};
    final progressRows = db.rawDb.select(
      '''
      SELECT cdp.challenge_id, cdp.date
      FROM challenge_daily_progress cdp
      INNER JOIN weekly_challenges wc ON wc.id = cdp.challenge_id
      WHERE wc.user_id = ?
        AND cdp.is_target_hit = 1
        AND (wc.is_wildcard = 1 OR wc.rule_kind = 'wildcard');
      ''',
      [db.currentUserId],
    );
    for (final pRow in progressRows) {
      final cid = pRow['challenge_id'] as String? ?? '';
      final pDate = pRow['date'] as String? ?? '';
      if (cid.isNotEmpty && pDate.isNotEmpty) {
        hitDatesByChallenge.putIfAbsent(cid, () => <String>{}).add(pDate);
      }
    }

    final rows = db.rawDb.select(
      '''
      SELECT id, status, completed_at, template_id, target_metric,
             week_start_date, week_end_date, rule_kind, rule_payload, is_wildcard
      FROM weekly_challenges
      WHERE user_id = ?
        AND status IN ('active', 'completed')
        AND (is_wildcard = 1 OR rule_kind = 'wildcard');
      ''',
      [db.currentUserId],
    );
    for (final row in rows) {
      final id = row['id'] as String? ?? '';
      final status = (row['status'] as String? ?? '').toLowerCase();
      final completedAt = row['completed_at'] as String?;
      final startDate = row['week_start_date'] as String? ?? '';
      final endDate = row['week_end_date'] as String? ?? '';
      if (startDate.isEmpty || endDate.isEmpty) continue;

      final exactDates = <String>{...?hitDatesByChallenge[id]};
      if (exactDates.isEmpty &&
          status == 'completed' &&
          completedAt != null &&
          completedAt.length >= 10) {
        exactDates.add(completedAt.substring(0, 10));
      }

      final templateId = (row['template_id'] as String? ?? '').toLowerCase();
      final targetMetric =
          (row['target_metric'] as String? ?? '').toLowerCase();
      final payloadRaw = row['rule_payload'] as String?;

      bool isLowCal = false;
      double? calorieCap;
      double? minProteinG;
      bool isFast = false;

      if (payloadRaw != null && payloadRaw.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(payloadRaw);
          if (decoded is Map) {
            final capVal = decoded['kcal_cap'] ??
                decoded['kcalCap'] ??
                decoded['max_kcal'] ??
                decoded['maxKcal'];
            if (capVal is num) {
              isLowCal = true;
              calorieCap = capVal.toDouble();
            }
            final protVal = decoded['min_protein_g'] ?? decoded['minProteinG'];
            if (protVal is num) {
              minProteinG = protVal.toDouble();
            }
            final fastVal = decoded['min_fast_hours'] ??
                decoded['fast_hours'] ??
                decoded['fastHours'];
            final subtype = (decoded['subtype'] as String? ?? '').toLowerCase();
            if (fastVal is num || subtype.contains('fast')) {
              isFast = true;
            }
            if (subtype.contains('spike') || subtype.contains('800')) {
              isLowCal = true;
              calorieCap ??= DayIntakeClassifier.defaultWildcardCapKcal;
            }
          }
        } catch (_) {}
      }

      if (!isLowCal &&
          (templateId.contains('spike_800') ||
              targetMetric.contains('kcal_cap'))) {
        isLowCal = true;
        calorieCap ??= DayIntakeClassifier.defaultWildcardCapKcal;
      }
      if (!isFast &&
          (templateId.contains('clean_fast') ||
              targetMetric.contains('fast'))) {
        isFast = true;
      }

      if (isLowCal || isFast) {
        windows.add(_WildcardOverlapWindow(
          id: id,
          startDate: startDate,
          endDate: endDate,
          exactDates: exactDates,
          isLowCal: isLowCal,
          calorieCap: calorieCap,
          minProteinG: minProteinG,
          isFast: isFast,
        ));
      }
    }
  } catch (e, st) {
    developer.log(
      'Unable to query wildcard challenge windows',
      name: 'AppProviders',
      error: e,
      stackTrace: st,
    );
  }
  return windows;
}

({ExpenditureState state, ExpenditureDriverSummary summary})
    _computeExpenditureAndDrivers(Ref ref) {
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

  final baselineKcal = profile.baselineExpenditureKcal > 0
      ? profile.baselineExpenditureKcal
      : 2000.0;

  final clock = ref.watch(clockProvider);
  final now = clock();
  final todayDate = DateTime(now.year, now.month, now.day);

  // If no weights logged at all, return uninitialized baseline state
  if (weights.isEmpty) {
    return (
      state: ExpenditureState(
        date: todayDate,
        expenditureKcal: baselineKcal,
        trendWeightKg:
            profile.currentWeightKg > 0 ? profile.currentWeightKg : 70.0,
        variance: 300.0 * 300.0,
        weightVariance: 0.5 * 0.5,
        crossCovariance: 0.0,
        confidence: 0.0,
        isPaused: true,
        unloggedDaysInWindow: 7,
        isDayComplete: false,
      ),
      summary: const ExpenditureDriverSummary.empty(),
    );
  }

  // 1. Single O(1) batch retrieval of historical food log summaries
  final dailyLogSummaries = db.getDailyFoodLogSummaries();

  // 2. Map weights by 'YYYY-MM-DD'
  final weightsByDate = <String, double>{};
  for (final w in weights) {
    final dStr = DateFormat('yyyy-MM-dd').format(w.date);
    weightsByDate[dStr] = w.weightKg;
  }

  // 3. Determine earliest and latest observation dates across food logs and weights
  DateTime earliestDate = DateTime(
    weights.first.date.year,
    weights.first.date.month,
    weights.first.date.day,
  );
  DateTime latestObsDate = earliestDate;

  for (final w in weights) {
    final d = DateTime(w.date.year, w.date.month, w.date.day);
    if (d.isBefore(earliestDate)) earliestDate = d;
    if (d.isAfter(latestObsDate)) latestObsDate = d;
  }

  for (final dStr in dailyLogSummaries.keys) {
    try {
      final d = DateTime.parse(dStr);
      final truncated = DateTime(d.year, d.month, d.day);
      if (truncated.isBefore(earliestDate)) earliestDate = truncated;
      if (truncated.isAfter(latestObsDate)) latestObsDate = truncated;
    } on FormatException catch (e, st) {
      developer.log(
        'Invalid date key encountered in dailyLogSummaries: "$dStr"',
        name: 'AppProviders',
        error: e,
        stackTrace: st,
      );
    }
  }

  // 4. Instantiate Multi-Modal 2D Joint-State Kalman Filter V5
  final isNotSureTrend =
      profile.recentWeightTrend.toLowerCase().contains('not') ||
          profile.recentWeightTrend.toLowerCase().contains('sure');
  final sigmaE0 = isNotSureTrend ? 450.0 : 300.0;

  final recentMeasurements =
      db.bodyMeasurementsDao.getRecentMeasurements(limit: 10);
  double? latestBodyFatPct;
  for (final m in recentMeasurements) {
    if (todayDate.difference(m.date).inDays <= 30) {
      latestBodyFatPct = m.bodyFatPct ??
          (m.waistCm != null && m.neckCm != null && profile.heightCm > 0
              ? AnthropometricService.calculateNavyBodyFatPct(
                  isMale: profile.isMale,
                  heightCm: profile.heightCm,
                  waistCm: m.waistCm!,
                  neckCm: m.neckCm!,
                  hipsCm: m.hipsCm,
                )
              : null);
      if (latestBodyFatPct != null) break;
    }
  }

  final sensitivity =
      db.getSetting('expenditure_sensitivity', 'Standard').toLowerCase();
  final enableStepPrior =
      db.getSetting('exp_step_prior_enabled', 'true').toLowerCase() == 'true';
  final qE = switch (sensitivity) {
    'conservative' => 22.0,
    'dynamic' => 55.0,
    _ => 35.0,
  };
  final earliestIsFirstWeight = earliestDate.year == weights.first.date.year &&
      earliestDate.month == weights.first.date.month &&
      earliestDate.day == weights.first.date.day;
  final bmr = ExpenditureKalmanV5.computeBlendedBmr(
    weightKg: weights.first.weightKg,
    heightCm: profile.heightCm,
    age: profile.age,
    isMale: profile.isMale,
    bodyFatPct: latestBodyFatPct,
  );
  final filter = ExpenditureKalmanV5(
    initialExpenditureKcal: baselineKcal,
    initialWeightKg: earliestIsFirstWeight ? weights.first.weightKg : null,
    bmrKcal: bmr,
    sigmaE0: sigmaE0,
    qE: qE,
    enableStepPrior: enableStepPrior,
  );

  final recordsToSave = <ExpenditureRecord>[];
  ExpenditureState latestState = filter.currentState;

  // Determine end date: step up to max(todayDate, latestObsDate)
  // For historical tests (>30 days in the past), clamp to latestObsDate
  final targetEndDate = (todayDate.difference(latestObsDate).inDays > 30 &&
          !dailyLogSummaries
              .containsKey(DateFormat('yyyy-MM-dd').format(todayDate)) &&
          !weightsByDate
              .containsKey(DateFormat('yyyy-MM-dd').format(todayDate)))
      ? latestObsDate
      : (latestObsDate.isAfter(todayDate) ? latestObsDate : todayDate);

  // Batch-load multi-modal signals for V5 (Workouts, Sodium, Fasting, Wildcards)
  final workoutLoadByDate = <String, double>{};
  final workoutDaysSet = <String>{};
  for (final w in db.getWorkoutSessionsInRange(earliestDate, targetEndDate)) {
    final wStr = DateFormat('yyyy-MM-dd').format(w.startTime);
    final kcal =
        w.caloriesBurned > 0 ? w.caloriesBurned : w.durationMinutes * 5.0;
    workoutLoadByDate[wStr] = (workoutLoadByDate[wStr] ?? 0.0) + kcal;
    workoutDaysSet.add(wStr);
  }

  final sodiumByDate = db.barcodeDao.getDailySodiumWithCoverage();

  final earliestStr = DateFormat('yyyy-MM-dd').format(earliestDate);
  final targetEndStr = DateFormat('yyyy-MM-dd').format(targetEndDate);
  final biometricsByDate = <String, DailyBiometricsEntry>{
    for (final entry
        in db.biometricsDao.getStepsRange(earliestStr, targetEndStr))
      entry.date: entry,
  };

  final extendedFastDates = <String>{};
  final qualifyingFastHoursByDate = <String, double>{};
  for (final f in db.fastingDao.getRecentFasts(limit: 90)) {
    final end = f.actualEndTime ??
        (f.state == 'active'
            ? now
            : (f.state == 'completed' ? f.targetEndTime : null));
    if (end != null) {
      final totalFastHours = end.difference(f.startTime).inMinutes / 60.0;
      if (totalFastHours >= DayIntakeClassifier.minExtendedFastHours) {
        final endDay = DateTime(end.year, end.month, end.day);
        final endDayStr = DateFormat('yyyy-MM-dd').format(endDay);
        extendedFastDates.add(endDayStr);
        extendedFastDates.add(
          DateFormat('yyyy-MM-dd').format(endDay.add(const Duration(days: 1))),
        );

        final isCompletedFast = f.state == 'completed' ||
            (f.actualEndTime != null && f.state != 'broken_early');
        if (isCompletedFast) {
          var cursor =
              DateTime(f.startTime.year, f.startTime.month, f.startTime.day);
          while (!cursor.isAfter(endDay)) {
            final dayStart = cursor;
            final dayEnd = dayStart.add(const Duration(days: 1));
            final overlapStart =
                f.startTime.isAfter(dayStart) ? f.startTime : dayStart;
            final overlapEnd = end.isBefore(dayEnd) ? end : dayEnd;
            if (overlapEnd.isAfter(overlapStart)) {
              final overlapHours =
                  overlapEnd.difference(overlapStart).inMinutes / 60.0;
              final dStr = DateFormat('yyyy-MM-dd').format(dayStart);
              if (overlapHours >= 12.0 || dStr == endDayStr) {
                final prev = qualifyingFastHoursByDate[dStr] ?? 0.0;
                if (totalFastHours > prev) {
                  qualifyingFastHoursByDate[dStr] = totalFastHours;
                }
                extendedFastDates.add(dStr);
              }
            }
            cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
          }
        }
      }
    }
  }

  final wildcardWindows = _loadWildcardOverlapWindows(db);
  final consumedWildcardIds = <String>{};

  // Driver summary accumulators
  final completeIntakeHistory14 = <double>[];
  final excludedPartialDays = <ExcludedDayRecord>[];
  final statesTimeline = <ExpenditureState>[];
  final completeIntakeTimeline = <double>[];
  var completeLoggedDays = 0;
  var intentionalFastDays = 0;
  var wildcardChallengeDays = 0;
  var unloggedDays = 0;
  var completeIntakeSum = 0.0;

  // 5. Sequential calendar day stepper (Delta t = 1 day)
  DateTime iterDate = earliestDate;
  while (!iterDate.isAfter(targetEndDate)) {
    final dStr = DateFormat('yyyy-MM-dd').format(iterDate);
    final isToday = iterDate.year == todayDate.year &&
        iterDate.month == todayDate.month &&
        iterDate.day == todayDate.day;

    final scaleWeight = weightsByDate[dStr];
    final logSummary = dailyLogSummaries[dStr];
    final calories = logSummary?.calories ?? 0.0;
    final protein = logSummary?.protein ?? 0.0;
    final mealSlots = logSummary?.mealSlotCount ?? 0;
    final entryCount = logSummary?.foodEntryCount ?? 0;
    final explicitComplete =
        dayCompletions.containsKey(dStr) ? dayCompletions[dStr] : null;

    final trailingBaseline = DayIntakeClassifier.computeTrailingBaselineKcal(
            completeIntakeHistory14) ??
        (baselineKcal > 0 ? baselineKcal : null);

    bool hasLowCalWildcard = false;
    double? wildcardCap;
    bool hasFastWildcard = false;
    String? matchedWildcardId;
    for (final w in wildcardWindows) {
      if (w.exactDates.isEmpty && consumedWildcardIds.contains(w.id)) {
        continue;
      }
      if (!w.appliesToDate(dStr)) continue;
      if (w.isLowCal) {
        final proteinOk = w.minProteinG == null || protein >= w.minProteinG!;
        if (proteinOk) {
          hasLowCalWildcard = true;
          wildcardCap ??= w.calorieCap;
          matchedWildcardId ??= w.id;
        }
      }
      if (w.isFast) {
        hasFastWildcard = true;
        matchedWildcardId ??= w.id;
      }
    }

    final fastHours = qualifyingFastHoursByDate[dStr];
    final classification = DayIntakeClassifier.classifyDay(
      loggedCalories: calories,
      mealSlotCount: mealSlots,
      foodEntryCount: entryCount,
      trailingBaselineKcal: trailingBaseline,
      explicitDayComplete: explicitComplete,
      isToday: isToday,
      overlappingFastHours: fastHours,
      hasExtendedFastOverlap: fastHours != null &&
          fastHours >= DayIntakeClassifier.minExtendedFastHours,
      isFastCompleted: fastHours != null,
      hasWildcardLowCalChallenge: hasLowCalWildcard,
      wildcardCalorieCap: wildcardCap,
      hasWildcardFastChallenge: hasFastWildcard,
    );
    if (classification == DayIntakeClassification.wildcardChallengeDay &&
        matchedWildcardId != null) {
      consumedWildcardIds.add(matchedWildcardId);
    }

    switch (classification) {
      case DayIntakeClassification.completeLogged:
        completeLoggedDays++;
        if (calories > 0.0) {
          completeIntakeHistory14.add(calories);
          if (completeIntakeHistory14.length > 14) {
            completeIntakeHistory14.removeAt(0);
          }
          completeIntakeSum += calories;
          completeIntakeTimeline.add(calories);
        }
      case DayIntakeClassification.partialLogSuspect:
        final mealCount = mealSlots > 0 ? mealSlots : entryCount;
        excludedPartialDays.add(ExcludedDayRecord(
          date: dStr,
          loggedKcal: calories,
          mealCount: mealCount,
          reason: DayIntakeClassifier.buildExclusionReason(
            loggedCalories: calories,
            mealCount: mealCount,
            trailingBaselineKcal: trailingBaseline,
            explicitDayComplete: explicitComplete,
          ),
          classification: classification,
        ));
      case DayIntakeClassification.intentionalFast:
        intentionalFastDays++;
      case DayIntakeClassification.wildcardChallengeDay:
        wildcardChallengeDays++;
      case DayIntakeClassification.unlogged:
        unloggedDays++;
    }

    final isPartialLog =
        classification == DayIntakeClassification.partialLogSuspect;
    final isLogged = switch (classification) {
      DayIntakeClassification.completeLogged ||
      DayIntakeClassification.intentionalFast ||
      DayIntakeClassification.wildcardChallengeDay =>
        true,
      DayIntakeClassification.partialLogSuspect ||
      DayIntakeClassification.unlogged =>
        false,
    };
    final isComplete = explicitComplete != false &&
        (classification == DayIntakeClassification.completeLogged ||
            classification == DayIntakeClassification.intentionalFast ||
            classification == DayIntakeClassification.wildcardChallengeDay ||
            classification == DayIntakeClassification.partialLogSuspect);

    final naEntry = sodiumByDate[dStr];
    final validSodium = (naEntry != null && naEntry.coverageRatio >= 0.60)
        ? naEntry.sodiumMg
        : null;
    final bioEntry = biometricsByDate[dStr];

    final input = DailyExpenditureInputV5(
      date: iterDate,
      scaleWeightKg: scaleWeight,
      loggedIntakeKcal: calories > 0.0 ? calories : null,
      isLogged: isLogged,
      isDayComplete: isComplete,
      workoutLoadKcal: workoutLoadByDate[dStr] ?? 0.0,
      hasWorkoutOnDay: workoutDaysSet.contains(dStr),
      sodiumMg: validSodium,
      hadExtendedFast: extendedFastDates.contains(dStr) ||
          classification == DayIntakeClassification.intentionalFast,
      isPartialLog: isPartialLog,
      classification: classification,
      steps: bioEntry?.steps,
      stepSource: bioEntry?.stepSource,
    );

    latestState = filter.processDay(input);
    statesTimeline.add(latestState);

    // Save completed past days to database
    if (isComplete) {
      recordsToSave.add(ExpenditureRecord.fromState(latestState));
    }

    iterDate = DateTime(iterDate.year, iterDate.month, iterDate.day + 1);
  }

  // 6. Dirty-diff transaction: persist changed records & prune stale dates
  final existingMap = {
    for (final r in db.getExpenditureHistory()) r.date: r,
  };
  final targetDates = {for (final r in recordsToSave) r.date};
  final staleDates =
      existingMap.keys.where((d) => !targetDates.contains(d)).toList();

  if (staleDates.isNotEmpty) {
    final delStmt = db.rawDb.prepare(
      'DELETE FROM expenditure_history WHERE user_id = ? AND date = ?;',
    );
    try {
      for (final d in staleDates) {
        delStmt.execute([db.currentUserId, d]);
      }
    } finally {
      delStmt.dispose();
    }
  }

  if (recordsToSave.isNotEmpty) {
    final dirtyRecords = recordsToSave.where((r) {
      final prev = existingMap[r.date];
      if (prev == null) return true;
      return (prev.expenditureKcal - r.expenditureKcal).abs() > 0.01 ||
          (prev.trendWeightKg - r.trendWeightKg).abs() > 0.001 ||
          (prev.variance - r.variance).abs() > 0.01 ||
          (prev.confidence - r.confidence).abs() > 0.001;
    }).toList();
    if (dirtyRecords.isNotEmpty) {
      db.saveExpenditures(dirtyRecords);
    }
  }

  final meanLoggedIntakeKcal = completeIntakeTimeline.isNotEmpty
      ? completeIntakeSum / completeIntakeTimeline.length
      : 0.0;

  double? intakeDeltaTrendKcal;
  if (completeIntakeTimeline.length >= 14) {
    final recent7 =
        completeIntakeTimeline.sublist(completeIntakeTimeline.length - 7);
    final prior7 = completeIntakeTimeline.sublist(
        completeIntakeTimeline.length - 14, completeIntakeTimeline.length - 7);
    final recentMean = recent7.reduce((a, b) => a + b) / recent7.length;
    final priorMean = prior7.reduce((a, b) => a + b) / prior7.length;
    intakeDeltaTrendKcal = recentMean - priorMean;
  } else if (completeIntakeTimeline.length >= 4) {
    final mid = completeIntakeTimeline.length ~/ 2;
    final firstHalf = completeIntakeTimeline.sublist(0, mid);
    final secondHalf = completeIntakeTimeline.sublist(mid);
    final firstMean = firstHalf.reduce((a, b) => a + b) / firstHalf.length;
    final secondMean = secondHalf.reduce((a, b) => a + b) / secondHalf.length;
    intakeDeltaTrendKcal = secondMean - firstMean;
  }

  double? expenditureDeltaTrendKcal;
  double? weightDeltaTrendKg;
  if (statesTimeline.length >= 2) {
    final anchorIdx = math.max(0, statesTimeline.length - 8);
    final anchor = statesTimeline[anchorIdx];
    final current = statesTimeline.last;
    expenditureDeltaTrendKcal =
        current.expenditureKcal - anchor.expenditureKcal;
    if (current.trendWeightKg > 0 && anchor.trendWeightKg > 0) {
      weightDeltaTrendKg = current.trendWeightKg - anchor.trendWeightKg;
    }
  }

  final summary = ExpenditureDriverSummary(
    excludedPartialDays: List.unmodifiable(excludedPartialDays),
    totalLoggedDays: completeLoggedDays +
        excludedPartialDays.length +
        intentionalFastDays +
        wildcardChallengeDays,
    completeLoggedDays: completeLoggedDays,
    intentionalFastDays: intentionalFastDays,
    wildcardChallengeDays: wildcardChallengeDays,
    unloggedDays: unloggedDays,
    meanLoggedIntakeKcal: meanLoggedIntakeKcal,
    intakeDeltaTrendKcal: intakeDeltaTrendKcal,
    expenditureDeltaTrendKcal: expenditureDeltaTrendKcal,
    weightDeltaTrendKg: weightDeltaTrendKg,
  );

  return (state: latestState, summary: summary);
}

final _expenditureComputationProvider =
    Provider<({ExpenditureState state, ExpenditureDriverSummary summary})>(
        (ref) {
  return _computeExpenditureAndDrivers(ref);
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
  final current = ref.watch(expenditureStateProvider);
  final db = ref.watch(databaseProvider);
  final persisted = db.getExpenditureHistory();
  if (persisted.isEmpty) {
    return current.confidence > 0
        ? [ExpenditureRecord.fromState(current)]
        : const [];
  }
  final todayStr = DateFormat('yyyy-MM-dd').format(current.date);
  if (persisted.last.date == todayStr) return persisted;
  return [...persisted, ExpenditureRecord.fromState(current)];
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
  final waistEntries = measurements.where((m) => m.waistCm != null).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  double? currentWaist;
  double? waistDelta14;
  bool isSilentRecomp = false;
  if (waistEntries.length >= 2) {
    var smoothed = waistEntries.first.waistCm!;
    final series = <({DateTime date, double value})>[
      (date: waistEntries.first.date, value: smoothed),
    ];
    for (var i = 1; i < waistEntries.length; i++) {
      smoothed = AnthropometricService.smoothCircumference(
        currentObservedCm: waistEntries[i].waistCm!,
        previousSmoothedCm: smoothed,
        deltaDays:
            waistEntries[i].date.difference(waistEntries[i - 1].date).inDays,
      );
      series.add((date: waistEntries[i].date, value: smoothed));
    }
    currentWaist = series.last.value;
    final anchorW = series.lastWhere(
      (s) => series.last.date.difference(s.date).inDays >= 14,
      orElse: () => series.first,
    );
    if (series.last.date.difference(anchorW.date).inDays >= 14) {
      waistDelta14 = currentWaist - anchorW.value;
      isSilentRecomp = AnthropometricService.isSilentRecomposition(
        weightDelta7DayKg: observedVelKgWk,
        smoothedWaistDelta14DayCm: waistDelta14,
      );
    }
  }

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
    isSilentRecomp: isSilentRecomp,
    currentWaistCm: currentWaist,
    waistDelta14Cm: waistDelta14,
    heightCm: profile.heightCm,
  );
});

/// User unit-system preference ('imperial' -> lbs, default 'metric' -> kg).
class UseImperialUnitsNotifier extends StateNotifier<bool> {
  UseImperialUnitsNotifier(this._db)
      : super(_db.getSetting('unit_system', 'metric') == 'imperial');

  final AppDatabase _db;

  void setImperial(bool useImperial) {
    _db.setSetting('unit_system', useImperial ? 'imperial' : 'metric');
    state = useImperial;
  }
}

final useImperialUnitsProvider =
    StateNotifierProvider<UseImperialUnitsNotifier, bool>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  return UseImperialUnitsNotifier(db);
});

/// Target daily calories and macronutrient breakdown for the selected date.
/// Automatically reflects 7-day program day-shifting (workout vs rest) when active.
final dailyMacroTargetProvider = Provider<MacroTarget>((ref) {
  return ref.watch(dayMacroTargetForSelectedDateProvider);
});

/// Backwards compatible alias for dailyMacroTargetProvider
final macroTargetProvider = dailyMacroTargetProvider;

/// Recently and frequently logged foods for 1-tap quick logging / search suggestions.
final recentLoggedFoodsProvider = Provider<List<FoodItem>>((ref) {
  ref.watch(userDataEpochProvider);
  ref.watch(foodLogsRevisionProvider);
  ref.watch(expenditureSettingsRevisionProvider);
  final db = ref.watch(databaseProvider);

  final result = db.getRecentFoods(limit: 10);
  final seenIds = result.map((f) => f.id).toSet();

  // Fallback to top catalog staples if fewer than 5 items have been logged
  if (result.length < 5) {
    final defaults = db.searchFoods('', limit: 8);
    for (final food in defaults) {
      if (seenIds.add(food.id)) {
        result.add(food);
      }
      if (result.length >= 8) break;
    }
  }

  return result;
});
