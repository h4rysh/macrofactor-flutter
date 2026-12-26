import 'package:sique/data/local/dao/challenge_rule_evaluator.dart';
import 'package:sqlite3/common.dart';

/// SQL-backed habit and wildcard metric evaluators delegated from [ChallengeRuleEvaluator].
class ChallengeHabitWildcardEvaluator {
  const ChallengeHabitWildcardEvaluator._();

  static List<(String, double)> querySteps(
    CommonDatabase db,
    String userId,
    String startStr,
    String endStr,
    int stepsTarget,
  ) {
    return querySimpleDateMetric(
      db,
      sql: '''
        SELECT date, steps AS val FROM daily_biometrics
        WHERE user_id = ? AND date >= ? AND date <= ? AND steps >= ?
        ORDER BY date ASC;
      ''',
      args: [userId, startStr, endStr, stepsTarget],
    );
  }

  static List<(String, double)> queryDailySumThreshold(
    CommonDatabase db, {
    required String column,
    required String userId,
    required String startStr,
    required String endStr,
    required double minValue,
  }) {
    return querySimpleDateMetric(
      db,
      sql:
          '''
        SELECT date, SUM($column) AS val FROM food_logs
        WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
        GROUP BY date HAVING SUM($column) >= ? ORDER BY date ASC;
      ''',
      args: [userId, startStr, endStr, minValue - 1e-6],
    );
  }

  static List<(String, double)> querySimpleDateMetric(
    CommonDatabase db, {
    required String sql,
    required List<Object?> args,
  }) {
    final hits = <(String, double)>[];
    final stmt = db.prepare(sql);
    try {
      for (final row in stmt.select(args)) {
        final d = row['date'] as String?;
        final v = (row['val'] as num?)?.toDouble();
        if (d != null && v != null) hits.add((d, v));
      }
    } finally {
      stmt.close();
    }
    return hits;
  }

  static ChallengeEvalResult evalCalorieWindow(
    CommonDatabase db, {
    required String userId,
    required String startStr,
    required String endStr,
    required String todayStr,
    required double kcalTarget,
    required double tolerancePct,
  }) {
    final lo = kcalTarget * (1.0 - tolerancePct / 100.0);
    final hi = kcalTarget * (1.0 + tolerancePct / 100.0);
    final explicitMap = loadExplicitCompletions(db, userId, startStr, endStr);
    final stmt = db.prepare('''
      SELECT date, SUM(calories) AS kcal, COUNT(DISTINCT meal_type) AS slots
      FROM food_logs WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
      GROUP BY date ORDER BY date ASC;
    ''');
    final hits = <(String, double)>[];
    try {
      for (final r in stmt.select([userId, startStr, endStr])) {
        final d = r['date'] as String;
        final kcal = (r['kcal'] as num?)?.toDouble() ?? 0.0;
        final slots = (r['slots'] as num?)?.toInt() ?? 0;
        final explicit = explicitMap[d];
        if (explicit == false) continue;
        final isComplete =
            explicit == true ||
            slots >= 2 ||
            (d.compareTo(todayStr) < 0 && kcal >= 800.0);
        if (isComplete && kcal >= lo - 1e-6 && kcal <= hi + 1e-6) {
          hits.add((d, kcal));
        }
      }
    } finally {
      stmt.close();
    }
    return ChallengeEvalResult(
      currentValue: hits.length.toDouble(),
      hitDates: hits,
    );
  }

  static ChallengeEvalResult evalCompleteDays(
    CommonDatabase db, {
    required String userId,
    required String startStr,
    required String endStr,
    required String todayStr,
  }) {
    final explicitMap = loadExplicitCompletions(db, userId, startStr, endStr);
    final kcalByDate = <String, ({double kcal, int slots})>{};
    final stmt = db.prepare('''
      SELECT date, SUM(calories) AS kcal, COUNT(DISTINCT meal_type) AS slots
      FROM food_logs WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ? GROUP BY date;
    ''');
    try {
      for (final r in stmt.select([userId, startStr, endStr])) {
        kcalByDate[r['date'] as String] = (
          kcal: (r['kcal'] as num?)?.toDouble() ?? 0.0,
          slots: (r['slots'] as num?)?.toInt() ?? 0,
        );
      }
    } finally {
      stmt.close();
    }
    final allDates = <String>{...kcalByDate.keys, ...explicitMap.keys}.toList()
      ..sort();
    final hits = <(String, double)>[];
    for (final d in allDates) {
      final explicit = explicitMap[d];
      if (explicit == false) continue;
      final info = kcalByDate[d];
      final kcal = info?.kcal ?? 0.0;
      final slots = info?.slots ?? 0;
      final isComplete =
          explicit == true ||
          (slots >= 2 && kcal >= 500.0) ||
          (d.compareTo(todayStr) < 0 && kcal >= 800.0);
      if (isComplete) hits.add((d, kcal > 0 ? kcal : 1.0));
    }
    return ChallengeEvalResult(
      currentValue: hits.length.toDouble(),
      hitDates: hits,
    );
  }

  static ChallengeEvalResult evalConsecutiveLoggedDays(
    CommonDatabase db, {
    required String userId,
    required String startStr,
    required String endStr,
  }) {
    final hits = querySimpleDateMetric(
      db,
      sql: '''
        SELECT date, SUM(calories) AS val FROM food_logs
        WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
        GROUP BY date HAVING COUNT(*) > 0 ORDER BY date ASC;
      ''',
      args: [userId, startStr, endStr],
    );
    var maxStreak = 0;
    var curStreak = 0;
    DateTime? prevDate;
    for (final (dStr, _) in hits) {
      final d = DateTime.tryParse(dStr);
      if (d == null) continue;
      curStreak = (prevDate != null && d.difference(prevDate).inDays == 1)
          ? curStreak + 1
          : 1;
      if (curStreak > maxStreak) maxStreak = curStreak;
      prevDate = d;
    }
    return ChallengeEvalResult(
      currentValue: maxStreak.toDouble(),
      hitDates: hits,
      isAggregateValue: true,
    );
  }

  static List<(String, double)> evalMealsMacroCount(
    CommonDatabase db, {
    required String userId,
    required String startStr,
    required String endStr,
    required String macroColumn,
    required double gramsPerMeal,
    required int mealsPerDay,
  }) {
    return querySimpleDateMetric(
      db,
      sql:
          '''
        SELECT date, COUNT(*) AS val FROM (
          SELECT date,
                 CASE WHEN LOWER(meal_type) IN ('snack', 'snacks') THEN 'snacks'
                      ELSE LOWER(meal_type) END AS norm_meal
          FROM food_logs WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
          GROUP BY date, norm_meal HAVING SUM($macroColumn) >= ?
        )
        GROUP BY date HAVING COUNT(*) >= ? ORDER BY date ASC;
      ''',
      args: [userId, startStr, endStr, gramsPerMeal - 1e-6, mealsPerDay],
    );
  }

  static List<(String, double)> evalOilDays(
    CommonDatabase db, {
    required String userId,
    required String startStr,
    required String endStr,
    required Set<String> allowedOils,
    required double minKcal,
  }) {
    final stmt = db.prepare('''
      SELECT date, LOWER(TRIM(oil_modifier)) AS oil, calories
      FROM food_logs WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ? ORDER BY date ASC;
    ''');
    final byDate = <String, ({double kcal, bool allAllowed})>{};
    try {
      for (final r in stmt.select([userId, startStr, endStr])) {
        final d = r['date'] as String;
        final oil = (r['oil'] as String?) ?? 'standard';
        final kcal = (r['calories'] as num?)?.toDouble() ?? 0.0;
        final prev = byDate[d];
        byDate[d] = (
          kcal: (prev?.kcal ?? 0.0) + kcal,
          allAllowed: (prev?.allAllowed ?? true) && allowedOils.contains(oil),
        );
      }
    } finally {
      stmt.close();
    }
    final sorted = byDate.keys.toList()..sort();
    return [
      for (final d in sorted)
        if (byDate[d]!.allAllowed && byDate[d]!.kcal >= minKcal - 1e-6)
          (d, byDate[d]!.kcal > 0 ? byDate[d]!.kcal : 1.0),
    ];
  }

  static List<(String, double)> evalSteadyWeekend(
    CommonDatabase db, {
    required String userId,
    required String startStr,
    required String endStr,
    required double tolerancePct,
  }) {
    final startDate = DateTime.tryParse(startStr);
    final prior7Str = startDate != null
        ? ChallengeRuleEvaluator.fmtDate(
            startDate.subtract(const Duration(days: 7)),
          )
        : startStr;
    final stmt = db.prepare('''
      SELECT date, SUM(calories) AS kcal FROM food_logs
      WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
      GROUP BY date HAVING SUM(calories) > 0 ORDER BY date ASC;
    ''');
    final wkdyWeek = <double>[];
    final wkdyPrior = <double>[];
    final wkndEntries = <(String, double)>[];
    try {
      for (final r in stmt.select([userId, prior7Str, endStr])) {
        final dStr = r['date'] as String;
        final kcal = (r['kcal'] as num?)?.toDouble() ?? 0.0;
        final dt = DateTime.tryParse(dStr);
        if (dt == null) continue;
        final inWeek =
            dStr.compareTo(startStr) >= 0 && dStr.compareTo(endStr) <= 0;
        if (dt.weekday >= DateTime.friday && inWeek) {
          wkndEntries.add((dStr, kcal));
        } else if (dt.weekday < DateTime.friday) {
          (inWeek ? wkdyWeek : wkdyPrior).add(kcal);
        }
      }
    } finally {
      stmt.close();
    }
    final baseline = wkdyWeek.isNotEmpty ? wkdyWeek : wkdyPrior;
    if (baseline.isEmpty || wkndEntries.isEmpty) return const [];
    final monThuAvg = baseline.reduce((a, b) => a + b) / baseline.length;
    if (monThuAvg <= 0) return const [];
    final lo = monThuAvg * (1.0 - tolerancePct / 100.0);
    final hi = monThuAvg * (1.0 + tolerancePct / 100.0);
    return [
      for (final (d, kcal) in wkndEntries)
        if (kcal >= lo - 1e-6 && kcal <= hi + 1e-6) (d, kcal),
    ];
  }

  static ChallengeEvalResult evalCleanFast20h(
    CommonDatabase db, {
    required String userId,
    required String startStr,
    required String endStr,
    required double minHours,
  }) {
    final explicitMap = loadExplicitCompletions(db, userId, startStr, endStr);
    final stmt = db.prepare('''
      SELECT start_time, actual_end_time FROM fasting_sessions
      WHERE user_id = ? AND state = 'completed' AND actual_end_time IS NOT NULL
      ORDER BY actual_end_time ASC;
    ''');
    final hitsByDate = <String, double>{};
    var count = 0;
    try {
      for (final r in stmt.select([userId])) {
        final start = DateTime.tryParse((r['start_time'] as String?) ?? '');
        final end = DateTime.tryParse((r['actual_end_time'] as String?) ?? '');
        if (start == null || end == null) continue;
        final endDateStr = ChallengeRuleEvaluator.fmtDate(end);
        if (endDateStr.compareTo(startStr) < 0 ||
            endDateStr.compareTo(endStr) > 0) {
          continue;
        }
        if (explicitMap[endDateStr] == false) continue;
        final hours = end.difference(start).inMinutes / 60.0;
        if (hours >= minHours - 1e-6) {
          count++;
          final prev = hitsByDate[endDateStr] ?? 0.0;
          if (hours > prev) hitsByDate[endDateStr] = hours;
        }
      }
    } finally {
      stmt.close();
    }
    final sorted = hitsByDate.keys.toList()..sort();
    return ChallengeEvalResult(
      currentValue: count.toDouble(),
      hitDates: [for (final d in sorted) (d, hitsByDate[d]!)],
      isAggregateValue: true,
      autoCompleteDates: [
        for (final d in sorted)
          if (explicitMap[d] != false) d,
      ],
    );
  }

  static List<(String, double)> evalWorkoutCarbRefuelDay(
    CommonDatabase db, {
    required String userId,
    required String startStr,
    required String endStr,
    required double kcalTarget,
    Set<int>? scheduledWorkoutWeekdays,
  }) {
    final workoutDates = <String>{};
    final wStmt = db.prepare('''
      SELECT DISTINCT substr(start_time, 1, 10) AS d FROM workout_sessions
      WHERE user_id = ? AND substr(start_time, 1, 10) >= ?
        AND substr(start_time, 1, 10) <= ?;
    ''');
    try {
      for (final r in wStmt.select([userId, startStr, endStr])) {
        final d = r['d'] as String?;
        if (d != null) workoutDates.add(d);
      }
    } finally {
      wStmt.close();
    }
    final foodHits = queryDailySumThreshold(
      db,
      column: 'calories',
      userId: userId,
      startStr: startStr,
      endStr: endStr,
      minValue: kcalTarget,
    );
    final matched = <(String, double)>[];
    for (final (d, kcal) in foodHits) {
      if (workoutDates.contains(d)) {
        matched.add((d, kcal));
      } else if (scheduledWorkoutWeekdays != null) {
        final parsed = DateTime.tryParse(d);
        if (parsed != null &&
            scheduledWorkoutWeekdays.contains(parsed.weekday)) {
          matched.add((d, kcal));
        }
      }
    }
    return matched;
  }

  static List<(String, double)> evalProteinFirstFeastDay(
    CommonDatabase db, {
    required String userId,
    required String startStr,
    required String endStr,
    required double firstMealMinP,
    required double dailyTargetP,
  }) {
    final stmt = db.prepare('''
      SELECT date, LOWER(meal_type) AS meal_type, protein, logged_at
      FROM food_logs WHERE user_id = ? AND deleted_at IS NULL AND date >= ? AND date <= ?
      ORDER BY date ASC, logged_at ASC, id ASC;
    ''');
    final byDate =
        <String, ({String firstMeal, double firstP, double totalP})>{};
    try {
      for (final r in stmt.select([userId, startStr, endStr])) {
        final d = r['date'] as String;
        final mealRaw = (r['meal_type'] as String?) ?? 'breakfast';
        final meal = (mealRaw == 'snack' || mealRaw == 'snacks')
            ? 'snacks'
            : mealRaw;
        final p = (r['protein'] as num?)?.toDouble() ?? 0.0;
        final prev = byDate[d];
        byDate[d] = prev == null
            ? (firstMeal: meal, firstP: p, totalP: p)
            : (
                firstMeal: prev.firstMeal,
                firstP: prev.firstP + (meal == prev.firstMeal ? p : 0.0),
                totalP: prev.totalP + p,
              );
      }
    } finally {
      stmt.close();
    }
    final sorted = byDate.keys.toList()..sort();
    return [
      for (final d in sorted)
        if (byDate[d]!.firstP >= firstMealMinP - 1e-6 &&
            byDate[d]!.totalP >= dailyTargetP - 1e-6)
          (d, byDate[d]!.totalP),
    ];
  }

  static Map<String, bool> loadExplicitCompletions(
    CommonDatabase db,
    String userId,
    String startStr,
    String endStr,
  ) {
    final map = <String, bool>{};
    final stmt = db.prepare('''
      SELECT date, is_complete FROM day_completions
      WHERE user_id = ? AND date >= ? AND date <= ?;
    ''');
    try {
      for (final r in stmt.select([userId, startStr, endStr])) {
        map[r['date'] as String] = (r['is_complete'] as num).toInt() == 1;
      }
    } finally {
      stmt.close();
    }
    return map;
  }
}
