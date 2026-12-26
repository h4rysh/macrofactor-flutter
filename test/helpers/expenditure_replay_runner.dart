import 'dart:convert';
import 'dart:math' as math;

import 'package:meta/meta.dart';
import 'package:sique/domain/algorithms/day_intake_classifier.dart';
import 'package:sique/domain/algorithms/expenditure_kalman_v5.dart';

/// Single calendar-day record consumed by [ExpenditureReplayRunner].
@immutable
class ReplayDailyRecord {
  const ReplayDailyRecord({
    required this.date,
    this.scaleWeightKg,
    this.intakeKcal,
    this.isLogged = true,
    this.isDayComplete = true,
    this.workoutLoadKcal = 0.0,
    this.hasWorkoutOnDay = false,
    this.sodiumMg,
    this.hadExtendedFast = false,
    this.isPartialLog = false,
    this.classification,
    this.steps,
    this.stepSource,
    this.trueTdeeKcal,
  });

  final DateTime date;
  final double? scaleWeightKg;
  final double? intakeKcal;
  final bool isLogged;
  final bool isDayComplete;
  final double workoutLoadKcal;
  final bool hasWorkoutOnDay;
  final double? sodiumMg;
  final bool hadExtendedFast;
  final bool isPartialLog;
  final DayIntakeClassification? classification;
  final int? steps;
  final String? stepSource;

  /// Optional ground-truth TDEE in kcal/day (for synthetic simulations).
  final double? trueTdeeKcal;
}

/// Parsed replay dataset ready for baseline vs step-prior evaluation.
@immutable
class ReplayDataset {
  const ReplayDataset({
    required this.records,
    required this.initialExpenditureKcal,
    this.initialWeightKg,
    this.bmrKcal,
    this.sigmaE0 = 300.0,
    this.qE = 35.0,
  });

  final List<ReplayDailyRecord> records;
  final double initialExpenditureKcal;
  final double? initialWeightKg;
  final double? bmrKcal;
  final double sigmaE0;
  final double qE;
}

/// Out-of-sample replay metrics for one Kalman configuration.
@immutable
class ReplayModeMetrics {
  const ReplayModeMetrics({
    required this.enableStepPrior,
    required this.evaluatedWindows,
    required this.mae14dKg,
    required this.rmse14dKg,
    required this.finalExpenditureKcal,
    required this.finalTrendWeightKg,
    required this.dailyStates,
    this.tdeeMaeKcal,
    this.tdeeRmseKcal,
  });

  final bool enableStepPrior;
  final int evaluatedWindows;
  final double mae14dKg;
  final double rmse14dKg;
  final double finalExpenditureKcal;
  final double finalTrendWeightKg;
  final List<ExpenditureState> dailyStates;
  final double? tdeeMaeKcal;
  final double? tdeeRmseKcal;
}

/// Side-by-side comparison report (`enableStepPrior: false` vs `true`).
@immutable
class ExpenditureReplayReport {
  const ExpenditureReplayReport({
    required this.totalDays,
    required this.weighedDays,
    required this.loggedDays,
    required this.stepDays,
    required this.initialExpenditureKcal,
    required this.withoutStepPrior,
    required this.withStepPrior,
  });

  final int totalDays;
  final int weighedDays;
  final int loggedDays;
  final int stepDays;
  final double initialExpenditureKcal;
  final ReplayModeMetrics withoutStepPrior;
  final ReplayModeMetrics withStepPrior;

  double get mae14dDeltaKg =>
      withStepPrior.mae14dKg - withoutStepPrior.mae14dKg;
  double get rmse14dDeltaKg =>
      withStepPrior.rmse14dKg - withoutStepPrior.rmse14dKg;

  /// Concise terminal summary comparing 14d out-of-sample prediction error.
  String formatSummary() {
    final buf = StringBuffer()
      ..writeln('Sique Expenditure Replay — 14d Out-of-Sample Evaluation')
      ..writeln(
        'Days: $totalDays | Weighed: $weighedDays | Logged: $loggedDays | '
        'With steps: $stepDays | 14d windows: ${withoutStepPrior.evaluatedWindows}',
      )
      ..writeln(
        'Without step prior: MAE = ${withoutStepPrior.mae14dKg.toStringAsFixed(4)} kg, '
        'RMSE = ${withoutStepPrior.rmse14dKg.toStringAsFixed(4)} kg, '
        'Final TDEE = ${withoutStepPrior.finalExpenditureKcal.toStringAsFixed(0)} kcal',
      )
      ..writeln(
        'With step prior:    MAE = ${withStepPrior.mae14dKg.toStringAsFixed(4)} kg, '
        'RMSE = ${withStepPrior.rmse14dKg.toStringAsFixed(4)} kg, '
        'Final TDEE = ${withStepPrior.finalExpenditureKcal.toStringAsFixed(0)} kcal',
      )
      ..writeln(
        'Delta (With - Without): '
        'MAE = ${_signed(mae14dDeltaKg, 4)} kg, '
        'RMSE = ${_signed(rmse14dDeltaKg, 4)} kg',
      );
    return buf.toString().trimRight();
  }

  static String _signed(double value, int decimals) {
    final prefix = value >= 0 ? '+' : '';
    return '$prefix${value.toStringAsFixed(decimals)}';
  }
}

/// Pure-Dart replay evaluator and JSON export parser for [ExpenditureKalmanV5].
class ExpenditureReplayRunner {
  const ExpenditureReplayRunner._();

  static const int horizonDays = 14;
  static const double kcalPerKg = 7700.0;

  /// Parses either a `BackupCodec` export JSON or a lightweight
  /// `{userProfile, weightEntries, foodLogs, dailyBiometrics}` JSON string.
  static ReplayDataset parseJsonString(String jsonContent) {
    final decoded = json.decode(jsonContent);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Replay JSON root must be a JSON object.');
    }

    if (decoded['days'] is List) {
      return _parseDirectDaysDataset(decoded);
    }

    final profileMap =
        _asMap(decoded['profile']) ??
        _asMap(decoded['userProfile']) ??
        const <String, dynamic>{};

    final weightsByDate = _parseWeights(
      decoded['weightLogs'] ?? decoded['weightEntries'],
    );
    final foodByDate = _parseFoodLogs(decoded['foodLogs']);
    final biometricsByDate = _parseBiometrics(decoded['dailyBiometrics']);
    final workoutsByDate = _parseWorkouts(decoded['workoutSessions']);
    final dayCompletions = _parseDayCompletions(decoded['dayCompletions']);
    final fastHoursByDate = _parseFastingSessions(decoded['fastingSessions']);

    final allDateKeys = <String>{
      ...weightsByDate.keys,
      ...foodByDate.keys,
      ...biometricsByDate.keys,
    };
    if (allDateKeys.isEmpty) {
      throw const FormatException(
        'Replay JSON contains no weight, food, or biometrics observations.',
      );
    }

    final parsedDates = allDateKeys.map(_parseDateKey).toList()..sort();
    final earliestDate = parsedDates.first;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final rawLatest = parsedDates.last;
    final latestDate = rawLatest.isAfter(today) && !earliestDate.isAfter(today)
        ? today
        : rawLatest;

    final currentWeight = _numFrom(profileMap, const [
      'currentWeightKg',
      'current_weight_kg',
    ]);
    final firstWeight =
        weightsByDate[_formatDate(earliestDate)] ??
        (weightsByDate.isNotEmpty
            ? weightsByDate[(weightsByDate.keys.toList()..sort()).first]
            : null);
    final refWeight = firstWeight ?? currentWeight ?? 70.0;

    final heightCm =
        _numFrom(profileMap, const ['heightCm', 'height_cm']) ?? 0.0;
    final age = (_numFrom(profileMap, const ['age']) ?? 0).round();
    final isMale = _boolFrom(profileMap, const ['isMale', 'is_male']) ?? true;
    final bmrKcal = ExpenditureKalmanV5.computeBlendedBmr(
      weightKg: refWeight,
      heightCm: heightCm,
      age: age,
      isMale: isMale,
    );

    final baselineKcal =
        _numFrom(profileMap, const [
          'baselineExpenditureKcal',
          'baseline_expenditure_kcal',
        ]) ??
        (bmrKcal != null && bmrKcal > 0 ? bmrKcal * 1.4 : 2000.0);

    final recentTrend =
        (_stringFrom(profileMap, const [
                  'recentWeightTrend',
                  'recent_weight_trend',
                ]) ??
                'stable')
            .toLowerCase();
    final sigmaE0 =
        (recentTrend.contains('not') || recentTrend.contains('sure'))
        ? 450.0
        : 300.0;

    final appSettings = _asMap(decoded['appSettings']) ?? const {};
    final sensitivity =
        (appSettings['expenditure_sensitivity'] as String? ?? 'Standard')
            .toLowerCase();
    final qE = switch (sensitivity) {
      'conservative' => 22.0,
      'dynamic' => 55.0,
      _ => 35.0,
    };

    final records = <ReplayDailyRecord>[];
    final completeIntakeHistory14 = <double>[];
    var cursor = earliestDate;
    while (!cursor.isAfter(latestDate)) {
      final dStr = _formatDate(cursor);
      final scaleWeight = weightsByDate[dStr];
      final foodAgg = foodByDate[dStr];
      final calories = foodAgg?.calories ?? 0.0;
      final mealSlots = foodAgg?.mealSlots ?? 0;
      final entryCount = foodAgg?.entryCount ?? 0;
      final explicitComplete = dayCompletions.containsKey(dStr)
          ? dayCompletions[dStr]
          : null;
      final trailingBaseline =
          DayIntakeClassifier.computeTrailingBaselineKcal(
            completeIntakeHistory14,
          ) ??
          (baselineKcal > 0 ? baselineKcal : null);
      final fastHours = fastHoursByDate[dStr];

      final classification = DayIntakeClassifier.classifyDay(
        loggedCalories: calories,
        mealSlotCount: mealSlots,
        foodEntryCount: entryCount,
        trailingBaselineKcal: trailingBaseline,
        explicitDayComplete: explicitComplete,
        isToday: false,
        overlappingFastHours: fastHours,
        hasExtendedFastOverlap:
            fastHours != null &&
            fastHours >= DayIntakeClassifier.minExtendedFastHours,
        isFastCompleted: fastHours != null,
      );

      if (classification == DayIntakeClassification.completeLogged &&
          calories > 0.0) {
        completeIntakeHistory14.add(calories);
        if (completeIntakeHistory14.length > 14) {
          completeIntakeHistory14.removeAt(0);
        }
      }

      final isPartialLog =
          classification == DayIntakeClassification.partialLogSuspect;
      final isLogged = switch (classification) {
        DayIntakeClassification.completeLogged ||
        DayIntakeClassification.intentionalFast ||
        DayIntakeClassification.wildcardChallengeDay => true,
        DayIntakeClassification.partialLogSuspect ||
        DayIntakeClassification.unlogged => false,
      };
      final isComplete =
          explicitComplete != false &&
          (classification == DayIntakeClassification.completeLogged ||
              classification == DayIntakeClassification.intentionalFast ||
              classification == DayIntakeClassification.wildcardChallengeDay ||
              classification == DayIntakeClassification.partialLogSuspect);

      final bio = biometricsByDate[dStr];
      final workoutLoad = workoutsByDate[dStr] ?? 0.0;

      records.add(
        ReplayDailyRecord(
          date: cursor,
          scaleWeightKg: scaleWeight,
          intakeKcal: calories > 0.0 ? calories : null,
          isLogged: isLogged,
          isDayComplete: isComplete,
          workoutLoadKcal: workoutLoad,
          hasWorkoutOnDay: workoutLoad > 0.0,
          hadExtendedFast:
              classification == DayIntakeClassification.intentionalFast ||
              (fastHours != null &&
                  fastHours >= DayIntakeClassifier.minExtendedFastHours),
          isPartialLog: isPartialLog,
          classification: classification,
          steps: bio?.steps,
          stepSource: bio?.stepSource,
        ),
      );

      cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
    }

    return ReplayDataset(
      records: List.unmodifiable(records),
      initialExpenditureKcal: baselineKcal > 0 ? baselineKcal : 2000.0,
      initialWeightKg: firstWeight,
      bmrKcal: bmrKcal,
      sigmaE0: sigmaE0,
      qE: qE,
    );
  }

  /// Convenience entry point parsing JSON and running both replay modes.
  static ExpenditureReplayReport replayJsonString(
    String jsonContent, {
    int warmupDays = 14,
  }) {
    final dataset = parseJsonString(jsonContent);
    return evaluate(
      dataset.records,
      initialExpenditureKcal: dataset.initialExpenditureKcal,
      initialWeightKg: dataset.initialWeightKg,
      bmrKcal: dataset.bmrKcal,
      sigmaE0: dataset.sigmaE0,
      qE: dataset.qE,
      warmupDays: warmupDays,
    );
  }

  /// Runs [ExpenditureKalmanV5] over [records] with `enableStepPrior: false`
  /// and `enableStepPrior: true`, reporting out-of-sample 14d prediction MAE/RMSE.
  static ExpenditureReplayReport evaluate(
    List<ReplayDailyRecord> records, {
    double initialExpenditureKcal = 2000.0,
    double? initialWeightKg,
    double? bmrKcal,
    double sigmaE0 = 300.0,
    double qE = 35.0,
    int warmupDays = 14,
  }) {
    if (records.isEmpty) {
      throw ArgumentError.value(records, 'records', 'Must not be empty');
    }

    final sorted = List<ReplayDailyRecord>.from(records)
      ..sort((a, b) => a.date.compareTo(b.date));

    final firstWeight =
        initialWeightKg ??
        sorted
            .map((r) => r.scaleWeightKg)
            .firstWhere(
              (w) => w != null && w.isFinite && w > 0.0,
              orElse: () => null,
            );

    final effectiveWarmup = sorted.length >= warmupDays + horizonDays + 1
        ? warmupDays
        : math.max(0, math.min(warmupDays, sorted.length - horizonDays - 1));

    final offMetrics = _runMode(
      records: sorted,
      enableStepPrior: false,
      initialExpenditureKcal: initialExpenditureKcal,
      initialWeightKg: firstWeight,
      bmrKcal: bmrKcal,
      sigmaE0: sigmaE0,
      qE: qE,
      warmupDays: effectiveWarmup,
    );
    final onMetrics = _runMode(
      records: sorted,
      enableStepPrior: true,
      initialExpenditureKcal: initialExpenditureKcal,
      initialWeightKg: firstWeight,
      bmrKcal: bmrKcal,
      sigmaE0: sigmaE0,
      qE: qE,
      warmupDays: effectiveWarmup,
    );

    final weighedDays = sorted
        .where((r) => r.scaleWeightKg != null && r.scaleWeightKg! > 0)
        .length;
    final loggedDays = sorted
        .where((r) => r.isLogged && !r.isPartialLog && (r.intakeKcal ?? 0) > 0)
        .length;
    final stepDays = sorted
        .where((r) => r.steps != null && r.steps! >= 0)
        .length;

    return ExpenditureReplayReport(
      totalDays: sorted.length,
      weighedDays: weighedDays,
      loggedDays: loggedDays,
      stepDays: stepDays,
      initialExpenditureKcal: initialExpenditureKcal,
      withoutStepPrior: offMetrics,
      withStepPrior: onMetrics,
    );
  }

  static ReplayModeMetrics _runMode({
    required List<ReplayDailyRecord> records,
    required bool enableStepPrior,
    required double initialExpenditureKcal,
    required double? initialWeightKg,
    required double? bmrKcal,
    required double sigmaE0,
    required double qE,
    required int warmupDays,
  }) {
    final filter = ExpenditureKalmanV5(
      initialExpenditureKcal: initialExpenditureKcal,
      initialWeightKg: initialWeightKg,
      bmrKcal: bmrKcal,
      sigmaE0: sigmaE0,
      qE: qE,
      enableStepPrior: enableStepPrior,
    );

    final states = <ExpenditureState>[];
    final trailingMeanIntakes = <double>[];
    final completeIntakeWindow = <double>[];

    for (final rec in records) {
      final state = filter.processDay(
        DailyExpenditureInputV5(
          date: rec.date,
          scaleWeightKg: rec.scaleWeightKg,
          loggedIntakeKcal: rec.intakeKcal,
          isLogged: rec.isLogged,
          isDayComplete: rec.isDayComplete,
          workoutLoadKcal: rec.workoutLoadKcal,
          hasWorkoutOnDay: rec.hasWorkoutOnDay,
          sodiumMg: rec.sodiumMg,
          hadExtendedFast: rec.hadExtendedFast,
          isPartialLog: rec.isPartialLog,
          classification: rec.classification,
          steps: rec.steps,
          stepSource: rec.stepSource,
        ),
      );
      states.add(state);

      final intake = rec.intakeKcal;
      if (rec.isDayComplete &&
          rec.isLogged &&
          !rec.isPartialLog &&
          intake != null &&
          intake.isFinite &&
          intake > 0.0) {
        completeIntakeWindow.add(intake);
        if (completeIntakeWindow.length > 14) {
          completeIntakeWindow.removeAt(0);
        }
      }
      final meanIntake = completeIntakeWindow.isNotEmpty
          ? completeIntakeWindow.reduce((a, b) => a + b) /
                completeIntakeWindow.length
          : state.expenditureKcal;
      trailingMeanIntakes.add(meanIntake);
    }

    // Out-of-sample 14-day weight-change prediction MAE & RMSE across all valid
    // [t, t + 14] pairs where day t uses ONLY causal state[t] and trailing intake.
    var absErrSum = 0.0;
    var sqErrSum = 0.0;
    var windows = 0;

    for (var i = warmupDays; i + horizonDays < records.length; i++) {
      final w0 = records[i].scaleWeightKg;
      final w14 = records[i + horizonDays].scaleWeightKg;
      if (w0 == null ||
          w14 == null ||
          !w0.isFinite ||
          !w14.isFinite ||
          w0 <= 0.0 ||
          w14 <= 0.0) {
        continue;
      }
      final predictedDeltaKg =
          horizonDays *
          (trailingMeanIntakes[i] - states[i].expenditureKcal) /
          kcalPerKg;
      final actualDeltaKg = w14 - w0;
      final error = predictedDeltaKg - actualDeltaKg;
      absErrSum += error.abs();
      sqErrSum += error * error;
      windows++;
    }

    // Fallback for sparse-weigh-in datasets with zero exact 14d scale pairs
    if (windows == 0 && records.length > warmupDays + horizonDays) {
      for (var i = warmupDays; i + horizonDays < records.length; i++) {
        final t0 = states[i].trendWeightKg;
        final t14 = states[i + horizonDays].trendWeightKg;
        if (t0 <= 0.0 || t14 <= 0.0) continue;
        final predictedDeltaKg =
            horizonDays *
            (trailingMeanIntakes[i] - states[i].expenditureKcal) /
            kcalPerKg;
        final actualDeltaKg = t14 - t0;
        final error = predictedDeltaKg - actualDeltaKg;
        absErrSum += error.abs();
        sqErrSum += error * error;
        windows++;
      }
    }

    final mae14dKg = windows > 0 ? absErrSum / windows : 0.0;
    final rmse14dKg = windows > 0 ? math.sqrt(sqErrSum / windows) : 0.0;

    // Optional ground-truth TDEE error metrics (for synthetic simulations)
    var tdeeAbsSum = 0.0;
    var tdeeSqSum = 0.0;
    var tdeeCount = 0;
    for (var i = warmupDays; i < records.length; i++) {
      final trueTdee = records[i].trueTdeeKcal;
      if (trueTdee == null || !trueTdee.isFinite || trueTdee <= 0.0) continue;
      final err = states[i].expenditureKcal - trueTdee;
      tdeeAbsSum += err.abs();
      tdeeSqSum += err * err;
      tdeeCount++;
    }

    return ReplayModeMetrics(
      enableStepPrior: enableStepPrior,
      evaluatedWindows: windows,
      mae14dKg: mae14dKg,
      rmse14dKg: rmse14dKg,
      finalExpenditureKcal: states.last.expenditureKcal,
      finalTrendWeightKg: states.last.trendWeightKg,
      dailyStates: List.unmodifiable(states),
      tdeeMaeKcal: tdeeCount > 0 ? tdeeAbsSum / tdeeCount : null,
      tdeeRmseKcal: tdeeCount > 0 ? math.sqrt(tdeeSqSum / tdeeCount) : null,
    );
  }

  static ReplayDataset _parseDirectDaysDataset(Map<String, dynamic> decoded) {
    final rawDays = decoded['days'] as List<dynamic>;
    final records = <ReplayDailyRecord>[];
    for (final item in rawDays) {
      if (item is! Map<String, dynamic>) continue;
      final rawDate = item['date'] as String?;
      if (rawDate == null) continue;
      records.add(
        ReplayDailyRecord(
          date: _parseDateKey(rawDate),
          scaleWeightKg: _numFrom(item, const [
            'scaleWeightKg',
            'weightKg',
            'weight_kg',
          ]),
          intakeKcal: _numFrom(item, const [
            'intakeKcal',
            'calories',
            'loggedIntakeKcal',
          ]),
          isLogged: (item['isLogged'] as bool?) ?? true,
          isDayComplete: (item['isDayComplete'] as bool?) ?? true,
          workoutLoadKcal:
              _numFrom(item, const ['workoutLoadKcal', 'activeKcal']) ?? 0.0,
          hasWorkoutOnDay: (item['hasWorkoutOnDay'] as bool?) ?? false,
          sodiumMg: _numFrom(item, const ['sodiumMg', 'sodium_mg']),
          hadExtendedFast: (item['hadExtendedFast'] as bool?) ?? false,
          isPartialLog: (item['isPartialLog'] as bool?) ?? false,
          steps: _numFrom(item, const ['steps'])?.round(),
          stepSource: _stringFrom(item, const ['stepSource', 'step_source']),
          trueTdeeKcal: _numFrom(item, const ['trueTdeeKcal']),
        ),
      );
    }
    if (records.isEmpty) {
      throw const FormatException('Replay JSON days array is empty.');
    }
    final initialExp =
        _numFrom(decoded, const ['initialExpenditureKcal']) ?? 2000.0;
    return ReplayDataset(
      records: List.unmodifiable(records),
      initialExpenditureKcal: initialExp,
    );
  }

  static Map<String, double> _parseWeights(Object? raw) {
    final out = <String, double>{};
    if (raw is! List) return out;
    for (final item in raw) {
      if (item is! Map<String, dynamic>) continue;
      final dateStr = item['date'] as String?;
      final kg = _numFrom(item, const [
        'weightKg',
        'weight_kg',
        'weight',
        'kg',
      ]);
      if (dateStr == null || kg == null || !kg.isFinite || kg <= 0.0) {
        continue;
      }
      out[_normalizeDateStr(dateStr)] = kg;
    }
    return out;
  }

  static Map<String, _DailyFoodAgg> _parseFoodLogs(Object? raw) {
    final byDate = <String, _DailyFoodAgg>{};
    if (raw is! List) return byDate;
    for (final item in raw) {
      if (item is! Map<String, dynamic>) continue;
      final dateStr = item['date'] as String?;
      final kcal = _numFrom(item, const ['calories', 'intakeKcal', 'kcal']);
      if (dateStr == null || kcal == null || !kcal.isFinite || kcal < 0.0) {
        continue;
      }
      final key = _normalizeDateStr(dateStr);
      final mealType = _stringFrom(item, const ['mealType', 'meal_type']);
      final agg = byDate.putIfAbsent(key, () => _DailyFoodAgg());
      agg.calories += kcal;
      agg.entryCount += 1;
      if (mealType != null && mealType.isNotEmpty) {
        agg.mealSlotsSet.add(mealType.toLowerCase());
      }
    }
    return byDate;
  }

  static Map<String, _BioPoint> _parseBiometrics(Object? raw) {
    final out = <String, _BioPoint>{};
    if (raw is! List) return out;
    for (final item in raw) {
      if (item is! Map<String, dynamic>) continue;
      final dateStr = item['date'] as String?;
      if (dateStr == null) continue;
      final steps = _numFrom(item, const ['steps'])?.round();
      final source = _stringFrom(item, const ['stepSource', 'step_source']);
      out[_normalizeDateStr(dateStr)] = _BioPoint(
        steps: steps,
        stepSource: source,
      );
    }
    return out;
  }

  static Map<String, double> _parseWorkouts(Object? raw) {
    final out = <String, double>{};
    if (raw is! List) return out;
    for (final item in raw) {
      if (item is! Map<String, dynamic>) continue;
      final rawDate = _stringFrom(item, const [
        'date',
        'start_time',
        'startTime',
      ]);
      if (rawDate == null) continue;
      final key = _normalizeDateStr(rawDate);
      final explicitKcal = _numFrom(item, const [
        'calories_burned',
        'caloriesBurned',
        'kcal',
      ]);
      final mins =
          _numFrom(item, const ['duration_minutes', 'durationMinutes']) ?? 0.0;
      final kcal = (explicitKcal != null && explicitKcal > 0)
          ? explicitKcal
          : mins * 5.0;
      if (kcal > 0) {
        out[key] = (out[key] ?? 0.0) + kcal;
      }
    }
    return out;
  }

  static Map<String, bool> _parseDayCompletions(Object? raw) {
    final out = <String, bool>{};
    if (raw is! Map) return out;
    raw.forEach((k, v) {
      if (k is String && v is bool) {
        out[_normalizeDateStr(k)] = v;
      }
    });
    return out;
  }

  static Map<String, double> _parseFastingSessions(Object? raw) {
    final out = <String, double>{};
    if (raw is! List) return out;
    for (final item in raw) {
      if (item is! Map<String, dynamic>) continue;
      final state = (item['state'] as String? ?? 'completed').toLowerCase();
      if (state == 'broken_early') continue;
      final startRaw = _stringFrom(item, const ['start_time', 'startTime']);
      final endRaw = _stringFrom(item, const [
        'actual_end_time',
        'actualEndTime',
        'target_end_time',
        'targetEndTime',
      ]);
      if (startRaw == null || endRaw == null) continue;
      final start = DateTime.tryParse(startRaw);
      final end = DateTime.tryParse(endRaw);
      if (start == null || end == null || !end.isAfter(start)) continue;
      final hours = end.difference(start).inMinutes / 60.0;
      if (hours >= DayIntakeClassifier.minExtendedFastHours) {
        final dStr = _formatDate(DateTime(end.year, end.month, end.day));
        final prev = out[dStr] ?? 0.0;
        if (hours > prev) out[dStr] = hours;
      }
    }
    return out;
  }

  static Map<String, dynamic>? _asMap(Object? raw) =>
      raw is Map<String, dynamic> ? raw : null;

  static double? _numFrom(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final v = map[key];
      if (v is num) return v.toDouble();
    }
    return null;
  }

  static String? _stringFrom(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final v = map[key];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }

  static bool? _boolFrom(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final v = map[key];
      if (v is bool) return v;
      if (v is num) return v != 0;
    }
    return null;
  }

  static String _normalizeDateStr(String raw) {
    final parsed =
        DateTime.tryParse(raw) ?? DateTime.fromMillisecondsSinceEpoch(0);
    return _formatDate(DateTime(parsed.year, parsed.month, parsed.day));
  }

  static DateTime _parseDateKey(String raw) {
    final parsed =
        DateTime.tryParse(raw) ?? DateTime.fromMillisecondsSinceEpoch(0);
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static String _formatDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }
}

class _DailyFoodAgg {
  double calories = 0.0;
  int entryCount = 0;
  final Set<String> mealSlotsSet = <String>{};

  int get mealSlots =>
      mealSlotsSet.isNotEmpty ? mealSlotsSet.length : (entryCount > 0 ? 2 : 0);
}

class _BioPoint {
  const _BioPoint({this.steps, this.stepSource});

  final int? steps;
  final String? stepSource;
}
