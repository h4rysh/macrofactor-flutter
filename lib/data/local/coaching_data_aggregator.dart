import 'dart:convert';
import 'dart:math' as math;

import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/local/coaching_snapshot_builders.dart';
import 'package:sique/domain/algorithms/coaching_engine.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/body_measurement_entry.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/scale_weight_entry.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

/// Read-only multi-signal aggregator assembling [AllDataWeeklySnapshot] for a
/// `(userId, asOfDate)` window from local SQLite storage.
///
/// Computes workout `activeKcal` ON READ from `workout_sessions` and strictly
/// excludes sleep, water, and fatigue signals.
class CoachingDataAggregator {
  const CoachingDataAggregator(this._db);

  final AppDatabase _db;

  static const Set<String> _zeroAddedOilNames = {'lowoil', 'standard', 'none'};
  static const Set<String> _homestyleOilNames = {
    'lowoil',
    'standard',
    'none',
    'halftsp',
    'onetsp',
    'light',
  };
  static const List<String> _produceTokens = [
    'apple',
    'banana',
    'orange',
    'spinach',
    'palak',
    'broccoli',
    'guava',
    'papaya',
    'mango',
    'tomato',
    'cucumber',
    'bhindi',
    'lauki',
    'sabzi',
    'fruit',
    'vegetable',
  ];
  static const Set<String> _produceCategories = {
    'fruits & produce',
    'vegetables',
  };

  /// Assembles an immutable [AllDataWeeklySnapshot] scoped to [userId] ending on [asOfDate].
  AllDataWeeklySnapshot aggregate({
    String? userId,
    DateTime? asOfDate,
  }) {
    final uid = (userId != null && userId.trim().isNotEmpty)
        ? userId.trim()
        : _db.currentUserId;
    final rawDate = asOfDate ?? DateTime.now();
    final end = DateTime(rawDate.year, rawDate.month, rawDate.day);
    final endStr = CoachingSnapshotBuilders.formatDate(end);
    final start7Str = CoachingSnapshotBuilders.formatDate(
        end.subtract(const Duration(days: 6)));
    final start14Str = CoachingSnapshotBuilders.formatDate(
        end.subtract(const Duration(days: 13)));
    final start21Str = CoachingSnapshotBuilders.formatDate(
        end.subtract(const Duration(days: 20)));
    final start30Str = CoachingSnapshotBuilders.formatDate(
        end.subtract(const Duration(days: 29)));

    final profile = _db.profileDao.getUserProfile(userId: uid);
    final activeProgram = _loadActiveProgram(uid);
    final (dailyAvgTargetKcal, proteinTargetG) =
        _resolveProgramTargets(profile, activeProgram);

    final foodAgg = _loadFoodWindow21d(uid, start21Str, endStr);
    final affinities30d = _load30dFoodAffinities(uid, start30Str, endStr);
    final explicitCompletions = _db.expenditureDao.getDayCompletions(
      startDate: start21Str,
      endDate: endStr,
      userId: uid,
    );
    final workoutByDate = _loadWorkoutsByDate(uid, start21Str, endStr);
    final biometricsByDate = _loadBiometricsByDate(uid, start21Str, endStr);
    final weightsUpToEnd = _loadWeightsUpTo(uid, endStr);
    final weightsByDate = {
      for (final w in weightsUpToEnd)
        CoachingSnapshotBuilders.formatDate(w.date): w.weightKg,
    };
    final fastingSnapshot = _loadFastingAndNotes(
      uid,
      end: end,
      start7Str: start7Str,
      start14Str: start14Str,
      start21Str: start21Str,
      endStr: endStr,
    );
    final sodiumByDate = _loadDailySodium21d(uid, start21Str, endStr);

    final dailySignals21d = _buildDailySignals21d(
      end: end,
      endStr: endStr,
      foodAgg: foodAgg,
      workoutByDate: workoutByDate,
      biometricsByDate: biometricsByDate,
      explicitCompletions: explicitCompletions,
      weightsByDate: weightsByDate,
      extendedFastDates: fastingSnapshot.extendedFastDates21d,
      sodiumByDate: sodiumByDate,
      dayNotes14d: fastingSnapshot.dayNotes14d,
    );

    final signals7d = dailySignals21d.sublist(14);
    final signals14d = dailySignals21d.sublist(7);
    final nutrition7d = CoachingSnapshotBuilders.summarizeMacroWindow(
      windowDays: 7,
      days: signals7d,
      foodAgg: foodAgg,
      proteinTargetG: proteinTargetG,
    );
    final nutrition14d = CoachingSnapshotBuilders.summarizeMacroWindow(
      windowDays: 14,
      days: signals14d,
      foodAgg: foodAgg,
      proteinTargetG: proteinTargetG,
    );

    final isMale = profile?.isMale ?? true;
    final nutrientDefs = _loadNutrientDefinitions();
    final customGoals = _db.diaryToolsDao.getCustomMicroGoals(userId: uid);
    final sodiumCeiling = customGoals[4] ?? 2300.0;

    final micronutrients7d = _loadMicronutrientWindow(
      uid: uid,
      startStr: start7Str,
      endStr: endStr,
      windowDays: 7,
      days: signals7d,
      isMale: isMale,
      definitions: nutrientDefs,
      customGoals: customGoals,
      sodiumCeiling: sodiumCeiling,
    );
    final micronutrients14d = _loadMicronutrientWindow(
      uid: uid,
      startStr: start14Str,
      endStr: endStr,
      windowDays: 14,
      days: signals14d,
      isMale: isMale,
      definitions: nutrientDefs,
      customGoals: customGoals,
      sodiumCeiling: sodiumCeiling,
    );

    final weightTrend = CoachingSnapshotBuilders.computeWeightTrendSnapshot(
      start7Str: start7Str,
      start14Str: start14Str,
      start21Str: start21Str,
      weightsUpToEnd: weightsUpToEnd,
    );
    final heightCm = profile?.heightCm ?? 170.0;
    final anthropometrics =
        CoachingSnapshotBuilders.computeAnthropometricsSnapshot(
      end: end,
      entries: _loadMeasurementsUpTo(uid, endStr),
      isMale: isMale,
      heightCm: heightCm,
      weightTrend: weightTrend,
    );

    final workouts = CoachingSnapshotBuilders.summarizeWorkouts(
      days21d: dailySignals21d,
      sessions20MinPlus7d: workoutByDate.entries
          .where((e) =>
              e.key.compareTo(start7Str) >= 0 && e.key.compareTo(endStr) <= 0)
          .fold<int>(0, (sum, e) => sum + e.value.sessions20MinPlus),
    );
    final steps = CoachingSnapshotBuilders.summarizeSteps(
      days21d: dailySignals21d,
      biometricsByDate: biometricsByDate,
    );

    final dietType = profile?.dietType ??
        _db.settingsDao
            .getSetting('dietary_preference', 'standard', userId: uid);

    return AllDataWeeklySnapshot(
      userId: uid,
      asOfDate: end,
      asOfDateStr: endStr,
      hasProfile: profile != null,
      dietType: dietType,
      allergies: profile?.allergies ?? const <String>{},
      goalType: profile?.goalType ?? GoalType.maintenance,
      programMode: profile?.programMode ?? ProgramMode.coached,
      isMale: isMale,
      heightCm: heightCm,
      currentWeightKg: profile?.currentWeightKg ?? 70.0,
      targetWeightKg: profile?.targetWeightKg ?? 70.0,
      weeklyRateOfChangePct: profile?.weeklyRateOfChangePct ?? 0.0,
      proteinPreference: profile?.proteinPreference ?? ProteinPreference.high,
      distributionMode: profile?.distributionMode ?? 'even',
      isInDietBreak: profile?.isInDietBreak ?? false,
      reverseDietPacing: profile?.reverseDietPacing ?? 'none',
      dailyAverageTargetKcal: dailyAvgTargetKcal,
      proteinTargetG: proteinTargetG,
      dailySignals21d: dailySignals21d,
      nutrition7d: nutrition7d,
      nutrition14d: nutrition14d,
      micronutrients7d: micronutrients7d,
      micronutrients14d: micronutrients14d,
      weightTrend: weightTrend,
      anthropometrics: anthropometrics,
      workouts: workouts,
      steps: steps,
      fastingAndNotes: fastingSnapshot,
      cooldowns: _loadCoachingCooldowns(
        uid: uid,
        end: end,
        endStr: endStr,
        profile: profile,
        activeProgram: activeProgram,
      ),
      recent30dFoodIds: affinities30d.foodIds,
      recent30dFoodCategories: affinities30d.categories,
      recent30dFoodLogCounts: affinities30d.counts,
      activeRepeatItemFoodIds: _loadActiveRepeatFoodIds(uid),
      customRecipeCount: _loadCustomRecipeCount(uid),
    );
  }

  (double?, double?) _resolveProgramTargets(
    UserProfile? profile,
    WeeklyMacroProgram? activeProgram,
  ) {
    if (activeProgram != null) {
      final proteinG = activeProgram.days.isNotEmpty
          ? activeProgram.days.fold<double>(0.0, (s, d) => s + d.proteinGrams) /
              activeProgram.days.length
          : null;
      return (activeProgram.dailyAverageCalories, proteinG);
    }
    if (profile != null) {
      final avgCals = profile.customCalories ??
          CoachingEngine.calculateDailyAverageCalories(
            profile: profile,
            expenditureKcal: profile.baselineExpenditureKcal,
          );
      final protG = profile.customProteinGrams ??
          (profile.proteinPreference.gramsPerKg * profile.currentWeightKg);
      return (avgCals, protG);
    }
    return (null, null);
  }

  List<DailyNutritionRecord> _buildDailySignals21d({
    required DateTime end,
    required String endStr,
    required Map<String, DayFoodAccum> foodAgg,
    required Map<String, _DayWorkoutAccum> workoutByDate,
    required Map<String, DailyBiometricsEntry> biometricsByDate,
    required Map<String, bool> explicitCompletions,
    required Map<String, double> weightsByDate,
    required Set<String> extendedFastDates,
    required Map<String, ({double amountMg, double coveredKcal})> sodiumByDate,
    required Map<String, String> dayNotes14d,
  }) {
    final out = <DailyNutritionRecord>[];
    for (var i = 20; i >= 0; i--) {
      final day = end.subtract(Duration(days: i));
      final dStr = CoachingSnapshotBuilders.formatDate(day);
      final dayFood = foodAgg[dStr];
      final dayWork = workoutByDate[dStr];
      final bio = biometricsByDate[dStr];
      final explicit = explicitCompletions[dStr];
      final cals = dayFood?.calories ?? 0.0;
      final sodium = sodiumByDate[dStr];

      out.add(
        DailyNutritionRecord(
          date: dStr,
          weekday: day.weekday,
          isWeekend: day.weekday >= DateTime.friday,
          calories: cals,
          proteinG: dayFood?.proteinG ?? 0.0,
          carbsG: dayFood?.carbsG ?? 0.0,
          fatG: dayFood?.fatG ?? 0.0,
          fiberG: dayFood?.fiberG ?? 0.0,
          logCount: dayFood?.logCount ?? 0,
          mealTypes: dayFood?.mealTypes ?? const {},
          oilModifierCounts: dayFood?.oilCounts ?? const {},
          hasOnlyLowOrStandardOil: dayFood?.hasOnlyHomestyleOil ?? false,
          hasZeroAddedOil: dayFood?.hasZeroAddedOil ?? false,
          lateNightSnackCount: dayFood?.lateNightSnackCount ?? 0,
          proteinBefore11G: dayFood?.proteinBefore11G ?? 0.0,
          mealsWith20gProtein: dayFood?.mealsWith20gProtein ?? 0,
          mealsWith6gFiber: dayFood?.mealsWith6gFiber ?? 0,
          loggedFoodIds: dayFood?.foodIds ?? const [],
          loggedFoodCategories: dayFood?.categories ?? const {},
          produceCount: dayFood?.produceCount ?? 0,
          explicitDayComplete: explicit,
          isComplete: explicit ?? (dStr != endStr && cals > 0.0),
          activeKcal: dayWork?.activeKcal ?? 0.0,
          workoutCount: dayWork?.count ?? 0,
          workoutDurationMinutes: dayWork?.durationMinutes ?? 0,
          steps: bio?.steps,
          stepSource: bio?.stepSource,
          scaleWeightKg: weightsByDate[dStr],
          hadExtendedFast: extendedFastDates.contains(dStr),
          sodiumMg: sodium?.amountMg,
          sodiumCoverageRatio: (cals > 0 && sodium != null)
              ? (sodium.coveredKcal / cals).clamp(0.0, 1.0)
              : 0.0,
          dayNote: dayNotes14d[dStr],
        ),
      );
    }
    return out;
  }

  WeeklyMacroProgram? _loadActiveProgram(String uid) {
    final jsonStr = _db.settingsDao.getSetting(
      'active_coaching_program',
      '',
      userId: uid,
    );
    if (jsonStr.isEmpty) return null;
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map<String, dynamic>) {
        return WeeklyMacroProgram.fromJson(decoded);
      }
      if (decoded is Map) {
        return WeeklyMacroProgram.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }

  bool _hasFoodsTable() => _db.rawDb
      .select(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'foods' LIMIT 1;",
      )
      .isNotEmpty;

  Map<String, DayFoodAccum> _loadFoodWindow21d(
    String uid,
    String start21Str,
    String endStr,
  ) {
    final sql = _hasFoodsTable()
        ? '''
      SELECT fl.date, fl.meal_type, fl.food_id, fl.food_name,
             fl.calories, fl.protein, fl.carbs, fl.fat, fl.fiber,
             fl.oil_modifier, fl.logged_at,
             f.category AS food_category
      FROM food_logs fl
      LEFT JOIN foods f ON f.id = fl.food_id
      WHERE fl.user_id = ? AND fl.date >= ? AND fl.date <= ?
      ORDER BY fl.date ASC, fl.logged_at ASC, fl.id ASC;
    '''
        : '''
      SELECT fl.date, fl.meal_type, fl.food_id, fl.food_name,
             fl.calories, fl.protein, fl.carbs, fl.fat, fl.fiber,
             fl.oil_modifier, fl.logged_at,
             NULL AS food_category
      FROM food_logs fl
      WHERE fl.user_id = ? AND fl.date >= ? AND fl.date <= ?
      ORDER BY fl.date ASC, fl.logged_at ASC, fl.id ASC;
    ''';
    final stmt = _db.rawDb.prepare(sql);

    final byDate = <String, DayFoodAccum>{};
    try {
      for (final row in stmt.select([uid, start21Str, endStr])) {
        final date = row['date'] as String;
        final accum = byDate.putIfAbsent(date, DayFoodAccum.new);
        final mealType = (row['meal_type'] as String? ?? 'lunch').toLowerCase();
        final foodId = (row['food_id'] as num).toInt();
        final foodName = (row['food_name'] as String? ?? '').toLowerCase();
        final category = row['food_category'] as String?;
        final oilMod = (row['oil_modifier'] as String? ?? 'standard').trim();
        final loggedAtStr = row['logged_at'] as String? ?? '';
        final cals =
            math.max(0.0, (row['calories'] as num?)?.toDouble() ?? 0.0);
        final prot = math.max(0.0, (row['protein'] as num?)?.toDouble() ?? 0.0);
        final carbs = math.max(0.0, (row['carbs'] as num?)?.toDouble() ?? 0.0);
        final fat = math.max(0.0, (row['fat'] as num?)?.toDouble() ?? 0.0);
        final fiber = math.max(0.0, (row['fiber'] as num?)?.toDouble() ?? 0.0);

        accum.calories += cals;
        accum.proteinG += prot;
        accum.carbsG += carbs;
        accum.fatG += fat;
        accum.fiberG += fiber;
        accum.logCount++;
        accum.mealTypes.add(mealType);
        accum.mealSlotCounts[mealType] =
            (accum.mealSlotCounts[mealType] ?? 0) + 1;
        accum.mealProtein[mealType] =
            (accum.mealProtein[mealType] ?? 0.0) + prot;
        accum.mealFiber[mealType] = (accum.mealFiber[mealType] ?? 0.0) + fiber;
        accum.oilCounts[oilMod] = (accum.oilCounts[oilMod] ?? 0) + 1;

        final oilLower = oilMod.toLowerCase();
        if (!_zeroAddedOilNames.contains(oilLower)) {
          accum.hasZeroAddedOil = false;
        }
        if (!_homestyleOilNames.contains(oilLower)) {
          accum.hasOnlyHomestyleOil = false;
        }

        if (!accum.foodIdSet.contains(foodId)) {
          accum.foodIdSet.add(foodId);
          accum.foodIds.add(foodId);
        }
        if (category != null && category.trim().isNotEmpty) {
          accum.categories.add(category.trim());
        }

        final isProduce = (category != null &&
                _produceCategories.contains(category.trim().toLowerCase())) ||
            (category == null && _isProduceFallbackName(foodName));
        if (isProduce) accum.produceCount++;

        final loggedHour = _extractLoggedHourForDate(loggedAtStr, date);
        if (loggedHour != null) {
          if ((mealType == 'snack' || mealType == 'snacks') &&
              loggedHour >= 21) {
            accum.lateNightSnackCount++;
          }
          if (loggedHour < 11) accum.proteinBefore11G += prot;
        }
      }
    } finally {
      stmt.dispose();
    }
    return byDate;
  }

  ({Set<int> foodIds, Set<String> categories, Map<int, int> counts})
      _load30dFoodAffinities(String uid, String start30Str, String endStr) {
    final sql = _hasFoodsTable()
        ? '''
      SELECT fl.food_id AS fid, COUNT(*) AS cnt, MAX(f.category) AS cat
      FROM food_logs fl
      LEFT JOIN foods f ON f.id = fl.food_id
      WHERE fl.user_id = ? AND fl.date >= ? AND fl.date <= ?
      GROUP BY fl.food_id;
    '''
        : '''
      SELECT fl.food_id AS fid, COUNT(*) AS cnt, NULL AS cat
      FROM food_logs fl
      WHERE fl.user_id = ? AND fl.date >= ? AND fl.date <= ?
      GROUP BY fl.food_id;
    ''';
    final stmt = _db.rawDb.prepare(sql);
    final foodIds = <int>{};
    final categories = <String>{};
    final counts = <int, int>{};
    try {
      for (final row in stmt.select([uid, start30Str, endStr])) {
        final fid = (row['fid'] as num).toInt();
        final cat = row['cat'] as String?;
        foodIds.add(fid);
        counts[fid] = (row['cnt'] as num).toInt();
        if (cat != null && cat.trim().isNotEmpty) categories.add(cat.trim());
      }
    } finally {
      stmt.dispose();
    }
    return (foodIds: foodIds, categories: categories, counts: counts);
  }

  List<NutrientDefRecord> _loadNutrientDefinitions() {
    final stmt = _db.rawDb
        .prepare('SELECT * FROM nutrient_definitions ORDER BY id ASC;');
    try {
      return stmt.select().map((r) {
        return NutrientDefRecord(
          id: (r['id'] as num).toInt(),
          slug: r['slug'] as String,
          displayName: r['display_name'] as String,
          category: r['category'] as String,
          unit: r['unit'] as String,
          rdaMale: (r['default_rda_male'] as num?)?.toDouble() ?? 0.0,
          rdaFemale: (r['default_rda_female'] as num?)?.toDouble() ?? 0.0,
          upperLimit: (r['upper_tolerable_limit'] as num?)?.toDouble(),
        );
      }).toList();
    } finally {
      stmt.dispose();
    }
  }

  Map<String, ({double amountMg, double coveredKcal})> _loadDailySodium21d(
    String uid,
    String start21Str,
    String endStr,
  ) {
    final stmt = _db.rawDb.prepare('''
      SELECT fl.date AS d,
             SUM((fl.gram_weight / 100.0) * fn.amount_per_100g) AS amt,
             SUM(fl.calories) AS cov
      FROM food_logs fl
      INNER JOIN food_nutrients fn ON fl.food_id = fn.food_id
      WHERE fl.user_id = ? AND fl.date >= ? AND fl.date <= ? AND fn.nutrient_id = 4
      GROUP BY fl.date;
    ''');
    final out = <String, ({double amountMg, double coveredKcal})>{};
    try {
      for (final r in stmt.select([uid, start21Str, endStr])) {
        out[r['d'] as String] = (
          amountMg: (r['amt'] as num?)?.toDouble() ?? 0.0,
          coveredKcal: (r['cov'] as num?)?.toDouble() ?? 0.0,
        );
      }
    } finally {
      stmt.dispose();
    }
    return out;
  }

  MicronutrientWindowSummary _loadMicronutrientWindow({
    required String uid,
    required String startStr,
    required String endStr,
    required int windowDays,
    required List<DailyNutritionRecord> days,
    required bool isMale,
    required List<NutrientDefRecord> definitions,
    required Map<int, double> customGoals,
    required double sodiumCeiling,
  }) {
    final intakeById = <int, ({double totalAmt, double covKcal})>{};
    final stmt = _db.rawDb.prepare('''
      SELECT fn.nutrient_id AS nid,
             SUM((fl.gram_weight / 100.0) * fn.amount_per_100g) AS amt,
             SUM(fl.calories) AS cov
      FROM food_logs fl
      INNER JOIN food_nutrients fn ON fl.food_id = fn.food_id
      WHERE fl.user_id = ? AND fl.date >= ? AND fl.date <= ?
      GROUP BY fn.nutrient_id;
    ''');
    try {
      for (final r in stmt.select([uid, startStr, endStr])) {
        intakeById[(r['nid'] as num).toInt()] = (
          totalAmt: (r['amt'] as num?)?.toDouble() ?? 0.0,
          covKcal: (r['cov'] as num?)?.toDouble() ?? 0.0,
        );
      }
    } finally {
      stmt.dispose();
    }
    return CoachingSnapshotBuilders.buildMicronutrientWindow(
      windowDays: windowDays,
      days: days,
      isMale: isMale,
      definitions: definitions,
      intakeById: intakeById,
      customGoals: customGoals,
      sodiumCeiling: sodiumCeiling,
    );
  }

  List<ScaleWeightEntry> _loadWeightsUpTo(String uid, String endStr) {
    final stmt = _db.rawDb.prepare('''
      SELECT date, scale_weight, note, source
      FROM weight_logs
      WHERE user_id = ? AND date <= ?
      ORDER BY date ASC;
    ''');
    try {
      return stmt.select([uid, endStr]).map((row) {
        return ScaleWeightEntry(
          date: DateTime.parse(row['date'] as String),
          weightKg: (row['scale_weight'] as num).toDouble(),
          note: row['note'] as String?,
          source: row['source'] as String? ?? 'manual',
        );
      }).toList();
    } finally {
      stmt.dispose();
    }
  }

  List<BodyMeasurementEntry> _loadMeasurementsUpTo(String uid, String endStr) {
    final stmt = _db.rawDb.prepare('''
      SELECT * FROM body_measurements
      WHERE user_id = ? AND date <= ?
      ORDER BY date ASC;
    ''');
    try {
      return stmt
          .select([uid, endStr])
          .map(BodyMeasurementEntry.fromRow)
          .toList();
    } finally {
      stmt.dispose();
    }
  }

  Map<String, _DayWorkoutAccum> _loadWorkoutsByDate(
    String uid,
    String start21Str,
    String endStr,
  ) {
    final stmt = _db.rawDb.prepare('''
      SELECT substr(start_time, 1, 10) AS d,
             COUNT(*) AS cnt,
             COALESCE(SUM(duration_minutes), 0) AS mins,
             COALESCE(SUM(calories_burned), 0.0) AS kcal,
             SUM(CASE WHEN duration_minutes >= 20 THEN 1 ELSE 0 END) AS cnt20
      FROM workout_sessions
      WHERE user_id = ?
        AND substr(start_time, 1, 10) >= ?
        AND substr(start_time, 1, 10) <= ?
      GROUP BY substr(start_time, 1, 10);
    ''');
    final out = <String, _DayWorkoutAccum>{};
    try {
      for (final row in stmt.select([uid, start21Str, endStr])) {
        final d = row['d'] as String?;
        if (d == null) continue;
        final kcal = (row['kcal'] as num?)?.toDouble() ?? 0.0;
        out[d] = _DayWorkoutAccum(
          count: (row['cnt'] as num?)?.toInt() ?? 0,
          durationMinutes: (row['mins'] as num?)?.toInt() ?? 0,
          activeKcal: kcal.isFinite ? math.max(0.0, kcal) : 0.0,
          sessions20MinPlus: (row['cnt20'] as num?)?.toInt() ?? 0,
        );
      }
    } finally {
      stmt.dispose();
    }
    return out;
  }

  Map<String, DailyBiometricsEntry> _loadBiometricsByDate(
    String uid,
    String start21Str,
    String endStr,
  ) {
    final list =
        _db.biometricsDao.getStepsRange(start21Str, endStr, userId: uid);
    return {for (final entry in list) entry.date: entry};
  }

  FastingAndNotesSnapshot _loadFastingAndNotes(
    String uid, {
    required DateTime end,
    required String start7Str,
    required String start14Str,
    required String start21Str,
    required String endStr,
  }) {
    final activeFast = _db.fastingDao.getActiveFast(userId: uid);
    final fasts = _db.fastingDao.getRecentFasts(limit: 90, userId: uid);

    var completed7d = 0;
    var completed14d = 0;
    var completed20h7d = 0;
    final extendedFastDates = <String>{};
    final endCutoff = DateTime(end.year, end.month, end.day, 23, 59, 59);

    for (final f in fasts) {
      if (f.startTime.isAfter(endCutoff)) continue;
      final fastEnd = f.actualEndTime ??
          (f.state == 'active'
              ? endCutoff
              : (f.state == 'completed' ? f.targetEndTime : null));
      if (fastEnd == null) continue;

      final durationHours = fastEnd.difference(f.startTime).inMinutes / 60.0;
      final endDateStr = CoachingSnapshotBuilders.formatDate(fastEnd);

      if (f.state == 'completed' && endDateStr.compareTo(endStr) <= 0) {
        if (endDateStr.compareTo(start14Str) >= 0) completed14d++;
        if (endDateStr.compareTo(start7Str) >= 0) {
          completed7d++;
          if (durationHours >= 20.0) completed20h7d++;
        }
      }

      if (durationHours >= 18.0) {
        final d0 = CoachingSnapshotBuilders.dateOnly(fastEnd);
        final s0 = CoachingSnapshotBuilders.formatDate(d0);
        final s1 = CoachingSnapshotBuilders.formatDate(
            d0.add(const Duration(days: 1)));
        if (s0.compareTo(start21Str) >= 0 && s0.compareTo(endStr) <= 0) {
          extendedFastDates.add(s0);
        }
        if (s1.compareTo(start21Str) >= 0 && s1.compareTo(endStr) <= 0) {
          extendedFastDates.add(s1);
        }
      }
    }

    final dayNotes14d = <String, String>{};
    final noteStmt = _db.rawDb.prepare('''
      SELECT date, note FROM day_notes
      WHERE user_id = ? AND date >= ? AND date <= ?
      ORDER BY date ASC;
    ''');
    try {
      for (final r in noteStmt.select([uid, start14Str, endStr])) {
        final d = r['date'] as String?;
        final n = r['note'] as String?;
        if (d != null && n != null && n.trim().isNotEmpty) {
          dayNotes14d[d] = n.trim();
        }
      }
    } finally {
      noteStmt.dispose();
    }

    return FastingAndNotesSnapshot(
      activeFast: activeFast,
      completedFasts7d: completed7d,
      completedFasts14d: completed14d,
      completed20hFasts7d: completed20h7d,
      extendedFastDates21d: extendedFastDates,
      dayNotes14d: dayNotes14d,
      noteContextTags14d:
          CoachingSnapshotBuilders.extractNoteContextTags(dayNotes14d.values),
    );
  }

  CoachingCooldownSnapshot _loadCoachingCooldowns({
    required String uid,
    required DateTime end,
    required String endStr,
    required UserProfile? profile,
    required WeeklyMacroProgram? activeProgram,
  }) {
    final allCheckIns = _db
        .getCoachingCheckIns(userId: uid)
        .where((c) =>
            !CoachingSnapshotBuilders.dateOnly(c.checkInDate).isAfter(end))
        .toList();
    final start28Str = CoachingSnapshotBuilders.formatDate(
      end.subtract(const Duration(days: 28)),
    );
    return CoachingSnapshotBuilders.buildCoachingCooldowns(
      end: end,
      profile: profile,
      activeProgram: activeProgram,
      allCheckInsUpToEnd: allCheckIns,
      activeChallenges: _db.challengesDao.getActiveChallenges(userId: uid),
      recentHistory28d: _loadChallengeHistory28d(uid, start28Str, endStr),
      goalStartSetting: DateTime.tryParse(
          _db.settingsDao.getSetting('goal_started_at', '', userId: uid)),
      lastDietBreakSetting: DateTime.tryParse(
          _db.settingsDao.getSetting('last_diet_break_at', '', userId: uid)),
      lastRefeedSetting: DateTime.tryParse(
          _db.settingsDao.getSetting('last_refeed_at', '', userId: uid)),
      retiredTemplatesRaw: _db.settingsDao
          .getSetting('retired_challenge_templates', '', userId: uid),
      extremeWildcardsEnabled: _db.settingsDao
              .getSetting('challenges_extreme_wildcards_enabled', 'true',
                  userId: uid)
              .toLowerCase() !=
          'false',
    );
  }

  List<WeeklyChallengeModel> _loadChallengeHistory28d(
    String uid,
    String start28Str,
    String endStr,
  ) {
    final stmt = _db.rawDb.prepare('''
      SELECT * FROM weekly_challenges
      WHERE user_id = ?
        AND status != 'active'
        AND week_start_date >= ?
        AND week_start_date <= ?
      ORDER BY created_at DESC;
    ''');
    try {
      return stmt
          .select([uid, start28Str, endStr])
          .map(WeeklyChallengeModel.fromRow)
          .toList();
    } finally {
      stmt.dispose();
    }
  }

  Set<int> _loadActiveRepeatFoodIds(String uid) {
    final stmt = _db.rawDb.prepare(
      'SELECT DISTINCT food_id FROM repeat_items WHERE user_id = ? AND is_active = 1;',
    );
    try {
      return stmt
          .select([uid])
          .map((r) => (r['food_id'] as num).toInt())
          .toSet();
    } finally {
      stmt.dispose();
    }
  }

  int _loadCustomRecipeCount(String uid) {
    final stmt = _db.rawDb.prepare(
      'SELECT COUNT(*) AS cnt FROM custom_recipes WHERE user_id = ?;',
    );
    try {
      final rows = stmt.select([uid]);
      return rows.isNotEmpty ? ((rows.first['cnt'] as num?)?.toInt() ?? 0) : 0;
    } finally {
      stmt.dispose();
    }
  }

  static int? _extractLoggedHourForDate(String loggedAtIso, String dateStr) {
    if (loggedAtIso.length < 13) return null;
    if (loggedAtIso.substring(0, 10) != dateStr) return null;
    return int.tryParse(loggedAtIso.substring(11, 13));
  }

  static bool _isProduceFallbackName(String lowerName) =>
      _produceTokens.any(lowerName.contains);
}

class _DayWorkoutAccum {
  const _DayWorkoutAccum({
    required this.count,
    required this.durationMinutes,
    required this.activeKcal,
    required this.sessions20MinPlus,
  });

  final int count;
  final int durationMinutes;
  final double activeKcal;
  final int sessions20MinPlus;
}
