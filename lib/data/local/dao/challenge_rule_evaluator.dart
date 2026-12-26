import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:sique/data/local/dao/challenge_habit_wildcard_evaluator.dart';
import 'package:sique/data/local/dao/challenge_nutrient_evaluator.dart';
import 'package:sique/data/local/dao/challenge_produce_evaluator.dart';
import 'package:sique/domain/algorithms/day_intake_classifier.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sqlite3/common.dart';

/// Result produced by evaluating a [WeeklyChallengeModel] against SQLite logs.
class ChallengeEvalResult {
  const ChallengeEvalResult({
    required this.currentValue,
    required this.hitDates,
    this.isAggregateValue = false,
    this.updateDailyProgress = true,
    this.autoCompleteDates = const [],
  });

  final double currentValue;
  final List<(String date, double value)> hitDates;
  final bool isAggregateValue;
  final bool updateDailyProgress;
  final List<String> autoCompleteDates;
}

/// Generic declarative evaluator executing [WeeklyChallengeModel] rules from
/// `(ruleKind, metric, rulePayload, hintFoodIds)` against SQLite tables.
class ChallengeRuleEvaluator {
  const ChallengeRuleEvaluator._();

  static const Set<String> _zeroAddedOilNames = {'lowoil', 'standard', 'none'};
  static const Set<String> _homestyleOilNames = {
    'lowoil',
    'standard',
    'none',
    'halftsp',
    'onetsp',
    'light',
  };

  /// Evaluates [challenge] against SQLite logs within `[startStr, endStr]`.
  static ChallengeEvalResult evaluate(
    CommonDatabase db,
    WeeklyChallengeModel challenge, {
    required String userId,
    required String startStr,
    required String endStr,
    required double proteinTargetG,
    double? dailyCalorieTargetKcal,
    Set<int>? scheduledWorkoutWeekdays,
    DateTime? referenceDate,
  }) {
    final payload = _decodePayload(challenge.rulePayload);
    final metric =
        (payload['metric'] as String?) ?? _inferLegacyMetric(challenge);
    final todayStr = fmtDate(referenceDate ?? DateTime.now());

    switch (metric) {
      case 'nutrient_rda':
        return ChallengeNutrientEvaluator.evalNutrientGap(
          db,
          challenge,
          payload: payload,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
        );

      case 'protein_food_gap':
        return ChallengeNutrientEvaluator.evalProteinFoodGap(
          db,
          challenge,
          payload: payload,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          proteinTargetG: proteinTargetG,
        );

      case 'protein_g':
        final hits = ChallengeHabitWildcardEvaluator.queryDailySumThreshold(
          db,
          column: 'protein',
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          minValue:
              (payload['threshold'] as num?)?.toDouble() ?? proteinTargetG,
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
        );

      case 'total_protein_g':
        final stmt = db.prepare('''
          SELECT COALESCE(SUM(protein), 0.0) AS total_protein
          FROM food_logs WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?;
        ''');
        var total = 0.0;
        try {
          final rows = stmt.select([userId, startStr, endStr]);
          if (rows.isNotEmpty) {
            total = (rows.first['total_protein'] as num?)?.toDouble() ?? 0.0;
          }
        } finally {
          stmt.close();
        }
        return ChallengeEvalResult(
          currentValue: total,
          hitDates: const [],
          isAggregateValue: true,
          updateDailyProgress: false,
        );

      case 'fiber_g':
        final hits = ChallengeHabitWildcardEvaluator.queryDailySumThreshold(
          db,
          column: 'fiber',
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          minValue: _resolveFiberThreshold(challenge, payload),
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
        );

      case 'produce_servings':
        final minServings =
            (payload['minServings'] as num?)?.toDouble() ??
            (payload['threshold'] as num?)?.toDouble() ??
            (challenge.rulePayload == null ? 1.0 : 2.0);
        final hits = ChallengeProduceEvaluator.evalProduceDays(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          minServings: minServings,
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
        );

      case 'weigh_in':
        final hits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT date, scale_weight AS val FROM weight_logs
            WHERE user_id = ? AND date >= ? AND date <= ? ORDER BY date ASC;
          ''',
          args: [userId, startStr, endStr],
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'workout_session_20m':
        final minDur =
            (payload['minDurationMin'] as num?)?.toInt() ??
            (payload['threshold'] as num?)?.toInt() ??
            20;
        final hits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT substr(start_time, 1, 10) AS date, COUNT(*) AS val
            FROM workout_sessions
            WHERE user_id = ? AND substr(start_time, 1, 10) >= ?
              AND substr(start_time, 1, 10) <= ? AND duration_minutes >= ?
            GROUP BY substr(start_time, 1, 10) ORDER BY date ASC;
          ''',
          args: [userId, startStr, endStr, minDur],
        );
        return ChallengeEvalResult(
          currentValue: hits.fold<double>(0.0, (s, e) => s + e.$2),
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'distinct_workout_days':
        final hits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT substr(start_time, 1, 10) AS date, COUNT(*) AS val
            FROM workout_sessions
            WHERE user_id = ? AND substr(start_time, 1, 10) >= ?
              AND substr(start_time, 1, 10) <= ?
            GROUP BY substr(start_time, 1, 10) ORDER BY date ASC;
          ''',
          args: [userId, startStr, endStr],
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'no_late_snack_21h':
        final cutoffHour =
            (payload['cutoffHour'] as num?)?.toInt() ??
            (payload['threshold'] as num?)?.toInt() ??
            21;
        final hits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT date, COUNT(*) AS val FROM food_logs
            WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ? AND date < ?
            GROUP BY date
            HAVING SUM(CASE
              WHEN LOWER(meal_type) IN ('snack', 'snacks')
                AND substr(logged_at, 1, 10) = date
                AND CAST(substr(logged_at, 12, 2) AS INTEGER) >= ?
              THEN 1 ELSE 0 END) = 0
            ORDER BY date ASC;
          ''',
          args: [userId, startStr, endStr, todayStr, cutoffHour],
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
        );

      case 'waist_measurement':
        final hits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT date, waist_cm AS val FROM body_measurements
            WHERE user_id = ? AND date >= ? AND date <= ? AND waist_cm IS NOT NULL
            ORDER BY date ASC;
          ''',
          args: [userId, startStr, endStr],
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'full_body_measurement':
        final hits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT date, 6.0 AS val FROM body_measurements
            WHERE user_id = ? AND date >= ? AND date <= ?
              AND waist_cm IS NOT NULL AND hips_cm IS NOT NULL
              AND chest_cm IS NOT NULL AND neck_cm IS NOT NULL
              AND biceps_cm IS NOT NULL AND thigh_cm IS NOT NULL
            ORDER BY date ASC;
          ''',
          args: [userId, startStr, endStr],
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'calorie_window_7pct':
        return ChallengeHabitWildcardEvaluator.evalCalorieWindow(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          todayStr: todayStr,
          kcalTarget: _resolveKcalTarget(
            db,
            userId: userId,
            payload: payload,
            fallbackKcalTarget: dailyCalorieTargetKcal,
          ),
          tolerancePct:
              (payload['tolerancePct'] as num?)?.toDouble() ??
              (payload['threshold'] as num?)?.toDouble() ??
              7.0,
        );

      case 'complete_day':
        return ChallengeHabitWildcardEvaluator.evalCompleteDays(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          todayStr: todayStr,
        );

      case 'consecutive_logged_days':
        return ChallengeHabitWildcardEvaluator.evalConsecutiveLoggedDays(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
        );

      case 'meals_20g_protein':
      case 'meals_6g_fiber':
        final isProtein = metric == 'meals_20g_protein';
        final hits = ChallengeHabitWildcardEvaluator.evalMealsMacroCount(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          macroColumn: isProtein ? 'protein' : 'fiber',
          gramsPerMeal:
              (payload['gramsPerMeal'] as num?)?.toDouble() ??
              (payload['threshold'] as num?)?.toDouble() ??
              (isProtein ? 20.0 : 6.0),
          mealsPerDay: (payload['mealsPerDay'] as num?)?.toInt() ?? 3,
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
        );

      case 'protein_before_11h':
        final gramsThreshold =
            (payload['gramsThreshold'] as num?)?.toDouble() ??
            (payload['threshold'] as num?)?.toDouble() ??
            25.0;
        final cutoffHour = (payload['cutoffHour'] as num?)?.toInt() ?? 11;
        final hits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT date,
                   SUM(CASE
                     WHEN substr(logged_at, 1, 10) = date
                       AND CAST(substr(logged_at, 12, 2) AS INTEGER) < ?
                     THEN protein ELSE 0.0 END) AS val
            FROM food_logs WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
            GROUP BY date HAVING val >= ? ORDER BY date ASC;
          ''',
          args: [cutoffHour, userId, startStr, endStr, gramsThreshold - 1e-6],
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
        );

      case 'distinct_vegetables':
        return ChallengeProduceEvaluator.evalDistinctProduce(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          wantVegetables: true,
        );

      case 'distinct_fruits':
        return ChallengeProduceEvaluator.evalDistinctProduce(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          wantVegetables: false,
        );

      case 'homestyle_oil_day':
        final hits = ChallengeHabitWildcardEvaluator.evalOilDays(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          allowedOils: _homestyleOilNames,
          minKcal: 0.0,
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
        );

      case 'weekend_within_10pct':
        final hits = ChallengeHabitWildcardEvaluator.evalSteadyWeekend(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          tolerancePct:
              (payload['tolerancePct'] as num?)?.toDouble() ??
              (payload['threshold'] as num?)?.toDouble() ??
              10.0,
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
        );

      case 'daily_steps':
        final hits = ChallengeHabitWildcardEvaluator.querySteps(
          db,
          userId,
          startStr,
          endStr,
          (payload['threshold'] as num?)?.toInt() ??
              (payload['stepsTarget'] as num?)?.toInt() ??
              8000,
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
        );

      case 'zero_added_oil_day':
        final hits = ChallengeHabitWildcardEvaluator.evalOilDays(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          allowedOils: _zeroAddedOilNames,
          minKcal: (payload['minKcal'] as num?)?.toDouble() ?? 700.0,
        );
        return ChallengeEvalResult(
          currentValue: hits.isNotEmpty ? 1.0 : 0.0,
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'protein_125pct_day':
        final mult = (payload['multiplier'] as num?)?.toDouble() ?? 1.25;
        final hits = ChallengeHabitWildcardEvaluator.queryDailySumThreshold(
          db,
          column: 'protein',
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          minValue:
              (payload['proteinTargetG'] as num?)?.toDouble() ??
              (proteinTargetG * mult),
        );
        return ChallengeEvalResult(
          currentValue: hits.isNotEmpty ? 1.0 : 0.0,
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'fiber_30g_day':
        final hits = ChallengeHabitWildcardEvaluator.queryDailySumThreshold(
          db,
          column: 'fiber',
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          minValue:
              (payload['fiberG'] as num?)?.toDouble() ??
              (payload['threshold'] as num?)?.toDouble() ??
              30.0,
        );
        return ChallengeEvalResult(
          currentValue: hits.isNotEmpty ? 1.0 : 0.0,
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'precision_day':
        final kcalTarget = _resolveKcalTarget(
          db,
          userId: userId,
          payload: payload,
          fallbackKcalTarget: dailyCalorieTargetKcal,
        );
        final kcalTolPct = (payload['kcalTolPct'] as num?)?.toDouble() ?? 5.0;
        final minProtPct =
            (payload['minProteinPct'] as num?)?.toDouble() ?? 100.0;
        final baseProt =
            (payload['proteinTargetG'] as num?)?.toDouble() ?? proteinTargetG;
        final minProt = baseProt * (minProtPct / 100.0);
        final minFiber = (payload['minFiberG'] as num?)?.toDouble() ?? 25.0;
        final hits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT date, SUM(calories) AS val FROM food_logs
            WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
            GROUP BY date
            HAVING SUM(calories) >= ? AND SUM(calories) <= ?
               AND SUM(protein) >= ? AND SUM(fiber) >= ?
            ORDER BY date ASC;
          ''',
          args: [
            userId,
            startStr,
            endStr,
            kcalTarget * (1.0 - kcalTolPct / 100.0) - 1e-6,
            kcalTarget * (1.0 + kcalTolPct / 100.0) + 1e-6,
            minProt - 1e-6,
            minFiber - 1e-6,
          ],
        );
        return ChallengeEvalResult(
          currentValue: hits.isNotEmpty ? 1.0 : 0.0,
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'rainbow_produce_5':
        final hits = ChallengeProduceEvaluator.evalRainbowProduceDay(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          minDistinct: (payload['minDistinctProduce'] as num?)?.toInt() ?? 5,
        );
        return ChallengeEvalResult(
          currentValue: hits.isNotEmpty ? 1.0 : 0.0,
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'novel_vegetable_30d':
        final hits = ChallengeProduceEvaluator.evalNovelVegetableDay(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
        );
        return ChallengeEvalResult(
          currentValue: hits.isNotEmpty ? 1.0 : 0.0,
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'step_burst_day':
      case 'steps_10k_day':
        final hits = ChallengeHabitWildcardEvaluator.querySteps(
          db,
          userId,
          startStr,
          endStr,
          (payload['stepsTarget'] as num?)?.toInt() ??
              (payload['maxSteps'] as num?)?.toInt() ??
              10000,
        );
        return ChallengeEvalResult(
          currentValue: hits.isNotEmpty ? 1.0 : 0.0,
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'spike_800_kcal_day':
        final rawMinKcal =
            (payload['minKcal'] as num?)?.toDouble() ??
            (payload['min_kcal'] as num?)?.toDouble() ??
            DayIntakeClassifier.wildcardMinKcal;
        final minKcal = math.max(
          DayIntakeClassifier.wildcardMinKcal,
          rawMinKcal,
        );
        final rawMaxKcal =
            (payload['maxKcal'] as num?)?.toDouble() ??
            (payload['kcal_cap'] as num?)?.toDouble() ??
            (payload['kcalCap'] as num?)?.toDouble() ??
            DayIntakeClassifier.defaultWildcardCapKcal;
        final maxKcal =
            rawMaxKcal +
            ((payload['upperToleranceKcal'] as num?)?.toDouble() ??
                DayIntakeClassifier.wildcardUpperToleranceKcal);
        final minProteinG =
            (payload['minProteinG'] as num?)?.toDouble() ??
            (payload['min_protein_g'] as num?)?.toDouble() ??
            50.0;
        final explicitMap =
            ChallengeHabitWildcardEvaluator.loadExplicitCompletions(
              db,
              userId,
              startStr,
              endStr,
            );
        final rawHits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT date, SUM(calories) AS val FROM food_logs
            WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
            GROUP BY date
            HAVING SUM(calories) >= ? AND SUM(calories) <= ?
               AND SUM(protein) >= ?
            ORDER BY date ASC;
          ''',
          args: [
            userId,
            startStr,
            endStr,
            minKcal - 1e-6,
            maxKcal + 1e-6,
            minProteinG - 1e-6,
          ],
        );
        final hits = [
          for (final h in rawHits)
            if (explicitMap[h.$1] != false) h,
        ];
        return ChallengeEvalResult(
          currentValue: hits.isNotEmpty ? 1.0 : 0.0,
          hitDates: hits,
          isAggregateValue: true,
          autoCompleteDates: [for (final h in hits) h.$1],
        );

      case 'fast_20h_completed':
        return ChallengeHabitWildcardEvaluator.evalCleanFast20h(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          minHours:
              (payload['minHours'] as num?)?.toDouble() ??
              (payload['min_fast_hours'] as num?)?.toDouble() ??
              20.0,
        );

      case 'workout_carb_refuel_day':
        final mult = (payload['kcalMultiplier'] as num?)?.toDouble() ?? 1.15;
        final kcalTarget =
            (payload['kcalTarget'] as num?)?.toDouble() ??
            (_resolveKcalTarget(
                  db,
                  userId: userId,
                  payload: payload,
                  fallbackKcalTarget: dailyCalorieTargetKcal,
                ) *
                mult);
        final payloadWeekdays = (payload['scheduledWorkoutWeekdays'] is List)
            ? (payload['scheduledWorkoutWeekdays'] as List)
                  .whereType<num>()
                  .map((e) => e.toInt())
                  .toSet()
            : scheduledWorkoutWeekdays;
        final hits = ChallengeHabitWildcardEvaluator.evalWorkoutCarbRefuelDay(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          kcalTarget: kcalTarget,
          scheduledWorkoutWeekdays: payloadWeekdays,
        );
        return ChallengeEvalResult(
          currentValue: hits.isNotEmpty ? 1.0 : 0.0,
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'protein_first_feast_day':
        final mult = (payload['dailyMultiplier'] as num?)?.toDouble() ?? 1.25;
        final hits = ChallengeHabitWildcardEvaluator.evalProteinFirstFeastDay(
          db,
          userId: userId,
          startStr: startStr,
          endStr: endStr,
          firstMealMinP:
              (payload['firstMealProteinG'] as num?)?.toDouble() ?? 30.0,
          dailyTargetP:
              (payload['proteinTargetG'] as num?)?.toDouble() ??
              (proteinTargetG * mult),
        );
        return ChallengeEvalResult(
          currentValue: hits.isNotEmpty ? 1.0 : 0.0,
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'dinner_protein_30g':
        final threshold = (payload['threshold'] as num?)?.toDouble() ?? 30.0;
        final hits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT date,
                   SUM(CASE WHEN LOWER(meal_type) = 'dinner' THEN protein ELSE 0.0 END) AS val
            FROM food_logs
            WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
            GROUP BY date
            HAVING val >= ?
            ORDER BY date ASC;
          ''',
          args: [userId, startStr, endStr, threshold - 1e-6],
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
        );

      case 'balanced_dinner_40pct':
        final maxPct = (payload['maxPct'] as num?)?.toDouble() ?? 40.0;
        final maxRatio = maxPct / 100.0;
        final hits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT date,
                   SUM(CASE WHEN LOWER(meal_type) = 'dinner' THEN calories ELSE 0.0 END) AS dinner_kcal,
                   SUM(calories) AS val,
                   COUNT(DISTINCT LOWER(meal_type)) AS slots
            FROM food_logs
            WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ? AND date < ?
            GROUP BY date
            HAVING val >= 500.0
               AND slots >= 2
               AND dinner_kcal > 0.0
               AND dinner_kcal <= val * ? + 1e-6
            ORDER BY date ASC;
          ''',
          args: [userId, startStr, endStr, todayStr, maxRatio],
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
        );

      case 'balanced_breakfast_meal':
        final minProteinG =
            (payload['minProteinG'] as num?)?.toDouble() ?? 20.0;
        final minFiberG = (payload['minFiberG'] as num?)?.toDouble() ?? 5.0;
        final hits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT date,
                   SUM(CASE WHEN LOWER(meal_type) = 'breakfast' THEN protein ELSE 0.0 END) AS val,
                   SUM(CASE WHEN LOWER(meal_type) = 'breakfast' THEN fiber ELSE 0.0 END) AS bf_fiber
            FROM food_logs
            WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
            GROUP BY date
            HAVING val >= ? AND bf_fiber >= ?
            ORDER BY date ASC;
          ''',
          args: [
            userId,
            startStr,
            endStr,
            minProteinG - 1e-6,
            minFiberG - 1e-6,
          ],
        );
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
        );

      case 'zero_sugary_drinks':
        final excludedRx = RegExp(
          r'\b(sugar[\s-]?free|zero[\s-]?sugar|no[\s-]?sugar|diet|unsweetened|curry|sabzi|subzi|chayote|chow\s*chow)\b',
          caseSensitive: false,
        );
        final sugaryDrinkRx = RegExp(
          r'\b(cola|pepsi|coca[\s-]?cola|thums\s*up|sprite|fanta|limca|mirinda|soda|soft\s*drink|cold\s*drink|energy\s*drink|fruit\s*juice|mango\s*juice|orange\s*juice|apple\s*juice|juice|milkshake|shake|sweet\s*lassi|mango\s*lassi|iced\s*tea|lemon\s*squash|mango\s*squash|orange\s*squash|sharbat|rooh\s*afza|mojito|thandai|badam\s*milk|chocolate\s*milk|cold\s*coffee)\b',
          caseSensitive: false,
        );
        final totalsByDate = <String, double>{};
        final failedDates = <String>{};
        final stmt = db.prepare('''
          SELECT date, food_name, calories
          FROM food_logs
          WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ? AND date < ?
          ORDER BY date ASC;
        ''');
        try {
          for (final row in stmt.select([userId, startStr, endStr, todayStr])) {
            final d = row['date'] as String?;
            if (d == null) continue;
            final kcal = (row['calories'] as num?)?.toDouble() ?? 0.0;
            final foodName = (row['food_name'] as String?) ?? '';
            totalsByDate[d] = (totalsByDate[d] ?? 0.0) + kcal;
            if (kcal > 20.0 &&
                !excludedRx.hasMatch(foodName) &&
                sugaryDrinkRx.hasMatch(foodName)) {
              failedDates.add(d);
            }
          }
        } finally {
          stmt.close();
        }
        final hits = <(String, double)>[
          for (final entry in totalsByDate.entries)
            if (entry.value >= 500.0 && !failedDates.contains(entry.key))
              (entry.key, entry.value),
        ];
        return ChallengeEvalResult(
          currentValue: hits.length.toDouble(),
          hitDates: hits,
        );

      case 'protein_morning_early_night':
        final morningProteinG =
            (payload['morningProteinG'] as num?)?.toDouble() ?? 25.0;
        final cutoffHour = (payload['cutoffHour'] as num?)?.toInt() ?? 21;
        final hits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT date,
                   SUM(CASE
                     WHEN LOWER(meal_type) = 'breakfast'
                       OR (substr(logged_at, 1, 10) = date
                           AND CAST(substr(logged_at, 12, 2) AS INTEGER) < 11)
                     THEN protein ELSE 0.0 END) AS val
            FROM food_logs
            WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ? AND date < ?
            GROUP BY date
            HAVING val >= ?
               AND SUM(CASE
                 WHEN substr(logged_at, 1, 10) = date
                   AND CAST(substr(logged_at, 12, 2) AS INTEGER) >= ?
                 THEN 1 ELSE 0 END) = 0
            ORDER BY date ASC;
          ''',
          args: [
            userId,
            startStr,
            endStr,
            todayStr,
            morningProteinG - 1e-6,
            cutoffHour,
          ],
        );
        return ChallengeEvalResult(
          currentValue: hits.isNotEmpty ? 1.0 : 0.0,
          hitDates: hits,
          isAggregateValue: true,
        );

      case 'three_logged_meals_day':
        final minProteinPerMealG =
            (payload['minProteinPerMealG'] as num?)?.toDouble() ?? 15.0;
        final hits = ChallengeHabitWildcardEvaluator.querySimpleDateMetric(
          db,
          sql: '''
            SELECT date, SUM(protein) AS val
            FROM food_logs
            WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
            GROUP BY date
            HAVING SUM(CASE WHEN LOWER(meal_type) = 'breakfast' THEN protein ELSE 0.0 END) >= ?
               AND SUM(CASE WHEN LOWER(meal_type) = 'lunch' THEN protein ELSE 0.0 END) >= ?
               AND SUM(CASE WHEN LOWER(meal_type) = 'dinner' THEN protein ELSE 0.0 END) >= ?
            ORDER BY date ASC;
          ''',
          args: [
            userId,
            startStr,
            endStr,
            minProteinPerMealG - 1e-6,
            minProteinPerMealG - 1e-6,
            minProteinPerMealG - 1e-6,
          ],
        );
        return ChallengeEvalResult(
          currentValue: hits.isNotEmpty ? 1.0 : 0.0,
          hitDates: hits,
          isAggregateValue: true,
        );

      default:
        return const ChallengeEvalResult(currentValue: 0.0, hitDates: []);
    }
  }

  static Map<String, dynamic> _decodePayload(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (e, st) {
      developer.log(
        'Failed to decode challenge rule payload',
        name: 'ChallengeRuleEvaluator',
        error: e,
        stackTrace: st,
      );
    }
    return const {};
  }

  static String _inferLegacyMetric(WeeklyChallengeModel ch) {
    if (ch.templateId == 'ng_protein_shortfall_food') {
      return 'protein_food_gap';
    }
    if (ch.templateId == 'wc_spike_800_kcal_day' ||
        ch.targetMetric.startsWith('kcal_cap')) {
      return 'spike_800_kcal_day';
    }
    if (ch.targetMetric.startsWith('micro:')) return 'nutrient_rda';
    if (ch.targetMetric.startsWith('fiber:')) return 'fiber_g';
    switch (ch.type) {
      case ChallengeType.proteinAnchor:
        return 'protein_g';
      case ChallengeType.proteinVolume:
        return 'total_protein_g';
      case ChallengeType.fiberBuilder:
        return 'fiber_g';
      case ChallengeType.produceBooster:
        return 'produce_servings';
      case ChallengeType.micronutrientFix:
        return 'nutrient_rda';
      case ChallengeType.scaleCadence:
        return 'weigh_in';
      case ChallengeType.trainingConsistency:
        return 'workout_session_20m';
      case ChallengeType.nightCapTamer:
        return 'no_late_snack_21h';
      case ChallengeType.recompMeasure:
        return 'waist_measurement';
    }
  }

  static double _resolveFiberThreshold(
    WeeklyChallengeModel ch,
    Map<String, dynamic> payload,
  ) {
    final fromPayload = (payload['threshold'] as num?)?.toDouble();
    if (fromPayload != null && fromPayload > 0) return fromPayload;
    final parts = ch.targetMetric.split(':');
    if (parts.length >= 2) {
      final parsed = double.tryParse(parts[1]);
      if (parsed != null && parsed > 0) return parsed;
    }
    return 25.0;
  }

  static double _resolveKcalTarget(
    CommonDatabase db, {
    required String userId,
    required Map<String, dynamic> payload,
    double? fallbackKcalTarget,
  }) {
    final fromPayload = (payload['kcalTarget'] as num?)?.toDouble();
    if (fromPayload != null && fromPayload > 0) return fromPayload;
    if (fallbackKcalTarget != null && fallbackKcalTarget > 0) {
      return fallbackKcalTarget;
    }
    try {
      final rows = db.select(
        'SELECT custom_calories FROM user_profile WHERE user_id = ? LIMIT 1;',
        [userId],
      );
      if (rows.isNotEmpty) {
        final cc = (rows.first['custom_calories'] as num?)?.toDouble();
        if (cc != null && cc > 0) return cc;
      }
    } catch (e, st) {
      developer.log(
        'Failed to decode challenge rule payload',
        name: 'ChallengeRuleEvaluator',
        error: e,
        stackTrace: st,
      );
    }
    return 2000.0;
  }

  static String fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
