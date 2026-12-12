import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/anthropometric_service.dart';
import 'package:sique/domain/algorithms/day_intake_classifier.dart';
import 'package:sique/domain/algorithms/expenditure_kalman_v5.dart';
import 'package:sique/domain/algorithms/weight_trend_v2.dart';
import 'package:sique/domain/models/user_profile.dart';

/// Output of a pure, read-only Kalman V5 expenditure replay.
typedef ExpenditureComputationResult = ({
  ExpenditureState state,
  ExpenditureDriverSummary summary,
  List<ExpenditureRecord> completedRecords,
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

/// Pure read-only Kalman V5 replay + explicit SQLite persistence service.
///
/// Separates read-only computation ([compute]) from SQLite writes
/// ([syncCurrent] / [persistRecords]) so read-only Riverpod providers never
/// mutate the database during evaluation.
class ExpenditureSyncService {
  const ExpenditureSyncService(this._db, this._readComputedRecords);

  final AppDatabase _db;
  final List<ExpenditureRecord> Function() _readComputedRecords;

  /// Persists the currently computed completed expenditure records to SQLite.
  void syncCurrent() {
    persistRecords(_readComputedRecords());
  }

  /// Runs a dirty-diff transaction persisting changed records and pruning stale dates.
  void persistRecords(List<ExpenditureRecord> recordsToSave) {
    final existingMap = {
      for (final r in _db.getExpenditureHistory()) r.date: r,
    };
    final targetDates = {for (final r in recordsToSave) r.date};
    final staleDates =
        existingMap.keys.where((d) => !targetDates.contains(d)).toList();

    if (staleDates.isNotEmpty) {
      final delStmt = _db.rawDb.prepare(
        'DELETE FROM expenditure_history WHERE user_id = ? AND date = ?;',
      );
      try {
        for (final d in staleDates) {
          delStmt.execute([_db.currentUserId, d]);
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
        _db.saveExpenditures(dirtyRecords);
      }
    }
  }

  /// Pure, read-only Kalman V5 computation. Never mutates SQLite.
  static ExpenditureComputationResult compute({
    required AppDatabase db,
    required UserProfile profile,
    required List<ScaleWeightEntry> weights,
    required Map<String, bool> dayCompletions,
    required DateTime now,
  }) {
    final baselineKcal = profile.baselineExpenditureKcal > 0
        ? profile.baselineExpenditureKcal
        : 2000.0;
    final todayDate = DateTime(now.year, now.month, now.day);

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
        completedRecords: const <ExpenditureRecord>[],
      );
    }

    final dailyLogSummaries = db.getDailyFoodLogSummaries();
    final weightsByDate = <String, double>{
      for (final w in weights)
        DateFormat('yyyy-MM-dd').format(w.date): w.weightKg,
    };

    var earliestDate = DateTime(
      weights.first.date.year,
      weights.first.date.month,
      weights.first.date.day,
    );
    var latestObsDate = earliestDate;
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
          name: 'ExpenditureSyncService',
          error: e,
          stackTrace: st,
        );
      }
    }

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
    final earliestIsFirstWeight =
        earliestDate.year == weights.first.date.year &&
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

    final targetEndDate = (todayDate.difference(latestObsDate).inDays > 30 &&
            !dailyLogSummaries
                .containsKey(DateFormat('yyyy-MM-dd').format(todayDate)) &&
            !weightsByDate
                .containsKey(DateFormat('yyyy-MM-dd').format(todayDate)))
        ? latestObsDate
        : (latestObsDate.isAfter(todayDate) ? latestObsDate : todayDate);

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

    final (:extendedFastDates, :qualifyingFastHoursByDate) =
        _extractFastOverlapMaps(db, now);
    final wildcardWindows = _loadWildcardOverlapWindows(db);
    final consumedWildcardIds = <String>{};

    final completedRecords = <ExpenditureRecord>[];
    var latestState = filter.currentState;
    final completeIntakeHistory14 = <double>[];
    final excludedPartialDays = <ExcludedDayRecord>[];
    final statesTimeline = <ExpenditureState>[];
    final completeIntakeTimeline = <double>[];
    var completeLoggedDays = 0;
    var intentionalFastDays = 0;
    var wildcardChallengeDays = 0;
    var unloggedDays = 0;
    var completeIntakeSum = 0.0;

    var iterDate = earliestDate;
    while (!iterDate.isAfter(targetEndDate)) {
      final dStr = DateFormat('yyyy-MM-dd').format(iterDate);
      final isToday = iterDate.year == todayDate.year &&
          iterDate.month == todayDate.month &&
          iterDate.day == todayDate.day;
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

      var hasLowCalWildcard = false;
      double? wildcardCap;
      var hasFastWildcard = false;
      String? matchedWildcardId;
      for (final w in wildcardWindows) {
        if (w.exactDates.isEmpty && consumedWildcardIds.contains(w.id)) {
          continue;
        }
        if (!w.appliesToDate(dStr)) continue;
        if (w.isLowCal &&
            (w.minProteinG == null || protein >= w.minProteinG!)) {
          hasLowCalWildcard = true;
          wildcardCap ??= w.calorieCap;
          matchedWildcardId ??= w.id;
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

      latestState = filter.processDay(DailyExpenditureInputV5(
        date: iterDate,
        scaleWeightKg: weightsByDate[dStr],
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
      ));
      statesTimeline.add(latestState);
      if (isComplete) {
        completedRecords.add(ExpenditureRecord.fromState(latestState));
      }
      iterDate = DateTime(iterDate.year, iterDate.month, iterDate.day + 1);
    }

    final summary = _buildSummary(
      excludedPartialDays: excludedPartialDays,
      completeLoggedDays: completeLoggedDays,
      intentionalFastDays: intentionalFastDays,
      wildcardChallengeDays: wildcardChallengeDays,
      unloggedDays: unloggedDays,
      completeIntakeSum: completeIntakeSum,
      completeIntakeTimeline: completeIntakeTimeline,
      statesTimeline: statesTimeline,
    );

    return (
      state: latestState,
      summary: summary,
      completedRecords: List.unmodifiable(completedRecords),
    );
  }

  static ({
    Set<String> extendedFastDates,
    Map<String, double> qualifyingFastHoursByDate,
  }) _extractFastOverlapMaps(AppDatabase db, DateTime now) {
    final extendedFastDates = <String>{};
    final qualifyingFastHoursByDate = <String, double>{};
    for (final f in db.fastingDao.getRecentFasts(limit: 90)) {
      final end = f.actualEndTime ??
          (f.state == 'active'
              ? now
              : (f.state == 'completed' ? f.targetEndTime : null));
      if (end == null) continue;
      final totalFastHours = end.difference(f.startTime).inMinutes / 60.0;
      if (totalFastHours < DayIntakeClassifier.minExtendedFastHours) continue;

      final endDay = DateTime(end.year, end.month, end.day);
      final endDayStr = DateFormat('yyyy-MM-dd').format(endDay);
      extendedFastDates.add(endDayStr);
      extendedFastDates.add(
        DateFormat('yyyy-MM-dd')
            .format(DateTime(endDay.year, endDay.month, endDay.day + 1)),
      );

      final isCompletedFast = f.state == 'completed' ||
          (f.actualEndTime != null && f.state != 'broken_early');
      if (!isCompletedFast) continue;

      var cursor =
          DateTime(f.startTime.year, f.startTime.month, f.startTime.day);
      while (!cursor.isAfter(endDay)) {
        final dayEnd = DateTime(cursor.year, cursor.month, cursor.day + 1);
        final overlapStart = f.startTime.isAfter(cursor) ? f.startTime : cursor;
        final overlapEnd = end.isBefore(dayEnd) ? end : dayEnd;
        if (overlapEnd.isAfter(overlapStart)) {
          final overlapHours =
              overlapEnd.difference(overlapStart).inMinutes / 60.0;
          final dStr = DateFormat('yyyy-MM-dd').format(cursor);
          if (overlapHours >= 12.0 || dStr == endDayStr) {
            final prev = qualifyingFastHoursByDate[dStr] ?? 0.0;
            if (totalFastHours > prev) {
              qualifyingFastHoursByDate[dStr] = totalFastHours;
            }
            extendedFastDates.add(dStr);
          }
        }
        cursor = dayEnd;
      }
    }
    return (
      extendedFastDates: extendedFastDates,
      qualifyingFastHoursByDate: qualifyingFastHoursByDate,
    );
  }

  static ExpenditureDriverSummary _buildSummary({
    required List<ExcludedDayRecord> excludedPartialDays,
    required int completeLoggedDays,
    required int intentionalFastDays,
    required int wildcardChallengeDays,
    required int unloggedDays,
    required double completeIntakeSum,
    required List<double> completeIntakeTimeline,
    required List<ExpenditureState> statesTimeline,
  }) {
    final meanLoggedIntakeKcal = completeIntakeTimeline.isNotEmpty
        ? completeIntakeSum / completeIntakeTimeline.length
        : 0.0;

    double? intakeDeltaTrendKcal;
    if (completeIntakeTimeline.length >= 14) {
      final recent7 =
          completeIntakeTimeline.sublist(completeIntakeTimeline.length - 7);
      final prior7 = completeIntakeTimeline.sublist(
        completeIntakeTimeline.length - 14,
        completeIntakeTimeline.length - 7,
      );
      intakeDeltaTrendKcal =
          (recent7.reduce((a, b) => a + b) / recent7.length) -
              (prior7.reduce((a, b) => a + b) / prior7.length);
    } else if (completeIntakeTimeline.length >= 4) {
      final mid = completeIntakeTimeline.length ~/ 2;
      final firstHalf = completeIntakeTimeline.sublist(0, mid);
      final secondHalf = completeIntakeTimeline.sublist(mid);
      intakeDeltaTrendKcal =
          (secondHalf.reduce((a, b) => a + b) / secondHalf.length) -
              (firstHalf.reduce((a, b) => a + b) / firstHalf.length);
    }

    double? expenditureDeltaTrendKcal;
    double? weightDeltaTrendKg;
    if (statesTimeline.length >= 2) {
      final anchor = statesTimeline[math.max(0, statesTimeline.length - 8)];
      final current = statesTimeline.last;
      expenditureDeltaTrendKcal =
          current.expenditureKcal - anchor.expenditureKcal;
      if (current.trendWeightKg > 0 && anchor.trendWeightKg > 0) {
        weightDeltaTrendKg = current.trendWeightKg - anchor.trendWeightKg;
      }
    }

    return ExpenditureDriverSummary(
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
  }

  static List<_WildcardOverlapWindow> _loadWildcardOverlapWindows(
    AppDatabase db,
  ) {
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

        var isLowCal = false;
        double? calorieCap;
        double? minProteinG;
        var isFast = false;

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
              final protVal =
                  decoded['min_protein_g'] ?? decoded['minProteinG'];
              if (protVal is num) minProteinG = protVal.toDouble();
              final fastVal = decoded['min_fast_hours'] ??
                  decoded['fast_hours'] ??
                  decoded['fastHours'];
              final subtype =
                  (decoded['subtype'] as String? ?? '').toLowerCase();
              if (fastVal is num || subtype.contains('fast')) isFast = true;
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
        name: 'ExpenditureSyncService',
        error: e,
        stackTrace: st,
      );
    }
    return windows;
  }
}
