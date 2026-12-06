import 'dart:convert';
import 'dart:math' as math;

import 'package:sique/data/local/dao/biometrics_dao.dart';
import 'package:sique/domain/algorithms/anthropometric_service.dart';
import 'package:sique/domain/algorithms/weight_trend_v2.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/body_measurement_entry.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

/// Mutable per-day food accumulator used internally by [CoachingDataAggregator].
class DayFoodAccum {
  double calories = 0.0;
  double proteinG = 0.0;
  double carbsG = 0.0;
  double fatG = 0.0;
  double fiberG = 0.0;
  int logCount = 0;
  final Set<String> mealTypes = {};
  final Map<String, int> mealSlotCounts = {};
  final Map<String, double> mealProtein = {};
  final Map<String, double> mealFiber = {};
  final Map<String, int> oilCounts = {};
  bool hasZeroAddedOil = true;
  bool hasOnlyHomestyleOil = true;
  int lateNightSnackCount = 0;
  double proteinBefore11G = 0.0;
  final Set<int> foodIdSet = {};
  final List<int> foodIds = [];
  final Set<String> categories = {};
  int produceCount = 0;

  int get mealsWith20gProtein =>
      mealProtein.values.where((v) => v >= 20.0).length;

  int get mealsWith6gFiber => mealFiber.values.where((v) => v >= 6.0).length;
}

/// Pure, side-effect-free rollup builders used by [CoachingDataAggregator].
class CoachingSnapshotBuilders {
  const CoachingSnapshotBuilders._();

  static MacroAdherenceWindow summarizeMacroWindow({
    required int windowDays,
    required List<DailyNutritionRecord> days,
    required Map<String, DayFoodAccum> foodAgg,
    required double? proteinTargetG,
  }) {
    var loggedDays = 0;
    var completeDays = 0;
    var totalCals = 0.0;
    var totalP = 0.0;
    var totalC = 0.0;
    var totalF = 0.0;
    var totalFib = 0.0;
    var weekdayDays = 0;
    var weekendDays = 0;
    var weekdayCals = 0.0;
    var weekendCals = 0.0;
    var lateNightDays = 0;
    final mealSlotCounts = <String, int>{};
    final oilCounts = <String, int>{};
    final foodIds = <int>{};
    final categories = <String>{};

    for (final d in days) {
      if (d.isComplete) completeDays++;
      if (d.calories > 0 || d.logCount > 0) {
        loggedDays++;
        totalCals += d.calories;
        totalP += d.proteinG;
        totalC += d.carbsG;
        totalF += d.fatG;
        totalFib += d.fiberG;
        if (d.isWeekend) {
          weekendDays++;
          weekendCals += d.calories;
        } else {
          weekdayDays++;
          weekdayCals += d.calories;
        }
      }
      if (d.lateNightSnackCount > 0) lateNightDays++;

      final accum = foodAgg[d.date];
      if (accum != null) {
        for (final entry in accum.mealSlotCounts.entries) {
          mealSlotCounts[entry.key] =
              (mealSlotCounts[entry.key] ?? 0) + entry.value;
        }
      }
      for (final entry in d.oilModifierCounts.entries) {
        oilCounts[entry.key] = (oilCounts[entry.key] ?? 0) + entry.value;
      }
      foodIds.addAll(d.loggedFoodIds);
      categories.addAll(d.loggedFoodCategories);
    }

    final avgCals = loggedDays > 0 ? totalCals / loggedDays : 0.0;
    final avgP = loggedDays > 0 ? totalP / loggedDays : 0.0;
    final avgC = loggedDays > 0 ? totalC / loggedDays : 0.0;
    final avgF = loggedDays > 0 ? totalF / loggedDays : 0.0;
    final avgFib = loggedDays > 0 ? totalFib / loggedDays : 0.0;
    final adherencePct = ((loggedDays / windowDays) * 100.0).clamp(0.0, 100.0);

    final double? protCompliance =
        (proteinTargetG != null && proteinTargetG > 0 && loggedDays > 0)
            ? (avgP / proteinTargetG) * 100.0
            : null;

    final double? wkdyAvg = weekdayDays > 0 ? weekdayCals / weekdayDays : null;
    final double? wkndAvg = weekendDays > 0 ? weekendCals / weekendDays : null;
    final double? wkndDelta =
        (wkdyAvg != null && wkndAvg != null) ? (wkndAvg - wkdyAvg) : null;
    final double? wkndOvershootPct =
        (wkdyAvg != null && wkdyAvg > 0 && wkndDelta != null)
            ? (wkndDelta / wkdyAvg) * 100.0
            : null;

    return MacroAdherenceWindow(
      windowDays: windowDays,
      loggedDays: loggedDays,
      completeDays: completeDays,
      loggingAdherencePct: adherencePct,
      totalCalories: totalCals,
      totalProteinG: totalP,
      totalCarbsG: totalC,
      totalFatG: totalF,
      totalFiberG: totalFib,
      avgCalories: avgCals,
      avgProteinG: avgP,
      avgCarbsG: avgC,
      avgFatG: avgF,
      avgFiberG: avgFib,
      proteinCompliancePct: protCompliance,
      weekdayLoggedDays: weekdayDays,
      weekendLoggedDays: weekendDays,
      weekdayAvgCalories: wkdyAvg,
      weekendAvgCalories: wkndAvg,
      weekendCalorieDelta: wkndDelta,
      weekendOvershootPct: wkndOvershootPct,
      lateNightSnackDays: lateNightDays,
      mealSlotCounts: mealSlotCounts,
      oilModifierCounts: oilCounts,
      loggedFoodIds: foodIds,
      loggedFoodCategories: categories,
    );
  }

  static WeightTrendSnapshot computeWeightTrendSnapshot({
    required String start7Str,
    required String start14Str,
    required String start21Str,
    required List<ScaleWeightEntry> weightsUpToEnd,
  }) {
    if (weightsUpToEnd.isEmpty) {
      return const WeightTrendSnapshot(
        weighInCount7d: 0,
        weighInCount14d: 0,
        weighInCount21d: 0,
      );
    }

    var count7 = 0;
    var count14 = 0;
    var count21 = 0;
    for (final w in weightsUpToEnd) {
      final dStr = formatDate(w.date);
      if (dStr.compareTo(start21Str) >= 0) count21++;
      if (dStr.compareTo(start14Str) >= 0) count14++;
      if (dStr.compareTo(start7Str) >= 0) count7++;
    }

    final latestRaw = weightsUpToEnd.last;
    // Causal EWMA preserves history invariance and avoids tail slope attenuation.
    final series = WeightTrendV2Series.compute(
      entries: weightsUpToEnd,
      bidirectional: false,
    ).points;

    if (series.isEmpty) {
      return WeightTrendSnapshot(
        latestScaleWeightKg: latestRaw.weightKg,
        latestScaleWeightDate: formatDate(latestRaw.date),
        weighInCount7d: count7,
        weighInCount14d: count14,
        weighInCount21d: count21,
      );
    }

    final latestPt = series.last;
    final anchor7 = _findAnchorPoint(series, latestPt.date, targetDaysAgo: 7);
    final anchor14 = _findAnchorPoint(series, latestPt.date, targetDaysAgo: 14);

    final double? delta7 = anchor7 != null
        ? (latestPt.trendWeightKg - anchor7.trendWeightKg)
        : null;
    final double? pct7 = (anchor7 != null && anchor7.trendWeightKg > 0)
        ? (delta7! / anchor7.trendWeightKg) * 100.0
        : null;

    final double? delta14 = anchor14 != null
        ? (latestPt.trendWeightKg - anchor14.trendWeightKg)
        : null;
    final double? pct14 = (anchor14 != null && anchor14.trendWeightKg > 0)
        ? (delta14! / anchor14.trendWeightKg) * 100.0
        : null;

    double? velocity14dPct;
    if (anchor14 != null && pct14 != null) {
      final spanDays = latestPt.date.difference(anchor14.date).inDays;
      if (spanDays >= 7) {
        velocity14dPct = pct14 * (7.0 / spanDays);
      }
    }

    return WeightTrendSnapshot(
      latestScaleWeightKg: latestRaw.weightKg,
      latestScaleWeightDate: formatDate(latestRaw.date),
      latestTrendWeightKg: latestPt.trendWeightKg,
      trendWeight7dAgoKg: anchor7?.trendWeightKg,
      trendWeight14dAgoKg: anchor14?.trendWeightKg,
      trendDelta7dKg: delta7,
      trendDelta14dKg: delta14,
      trendChange7dPct: pct7,
      trendChange14dPct: pct14,
      weeklyTrendVelocity14dPct: velocity14dPct,
      weighInCount7d: count7,
      weighInCount14d: count14,
      weighInCount21d: count21,
    );
  }

  static WeightTrendPoint? _findAnchorPoint(
    List<WeightTrendPoint> points,
    DateTime latestDate, {
    required int targetDaysAgo,
  }) {
    final targetDate = latestDate.subtract(Duration(days: targetDaysAgo));
    WeightTrendPoint? best;
    int? bestDiff;
    for (final p in points) {
      final diffFromLatest = latestDate.difference(p.date).inDays;
      if (diffFromLatest < math.max(4, targetDaysAgo - 3)) continue;
      if (diffFromLatest > targetDaysAgo + 7) continue;
      final dist = (p.date.difference(targetDate).inDays).abs();
      if (bestDiff == null || dist < bestDiff) {
        best = p;
        bestDiff = dist;
      }
    }
    return best;
  }

  static AnthropometricsSnapshot computeAnthropometricsSnapshot({
    required DateTime end,
    required List<BodyMeasurementEntry> entries,
    required bool isMale,
    required double heightCm,
    required WeightTrendSnapshot weightTrend,
  }) {
    if (entries.isEmpty) {
      return const AnthropometricsSnapshot(silentRecompActive: false);
    }

    final latest = entries.last;
    BodyMeasurementEntry? previous;
    if (entries.length >= 2) {
      previous = entries.reversed.skip(1).firstWhere(
            (e) => latest.date.difference(e.date).inDays >= 7,
            orElse: () => entries[entries.length - 2],
          );
    }

    BodyMeasurementEntry? latestFullScan;
    for (final e in entries.reversed) {
      if (e.waistCm != null &&
          e.hipsCm != null &&
          e.chestCm != null &&
          e.neckCm != null &&
          e.bicepsCm != null &&
          e.thighCm != null) {
        latestFullScan = e;
        break;
      }
    }

    final double? bfPct = latest.bodyFatPct ??
        ((latest.waistCm != null && latest.neckCm != null && heightCm > 0)
            ? AnthropometricService.calculateNavyBodyFatPct(
                isMale: isMale,
                heightCm: heightCm,
                waistCm: latest.waistCm!,
                neckCm: latest.neckCm!,
                hipsCm: latest.hipsCm,
              )
            : null);

    final whtr = (latest.waistCm != null && heightCm > 0)
        ? AnthropometricService.calculateWhtr(
            waistCm: latest.waistCm!,
            heightCm: heightCm,
          )
        : null;
    final whr = (latest.waistCm != null && latest.hipsCm != null)
        ? AnthropometricService.calculateWhr(
            waistCm: latest.waistCm!,
            hipsCm: latest.hipsCm!,
          )
        : null;

    final waistEntries = entries.where((e) => e.waistCm != null).toList();
    double? smoothedWaist;
    double? waistDelta14d;
    if (waistEntries.isNotEmpty) {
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
      smoothedWaist = series.last.value;
      if (series.length >= 2) {
        final anchor = series.lastWhere(
          (s) => series.last.date.difference(s.date).inDays >= 14,
          orElse: () => series.first,
        );
        if (series.last.date.difference(anchor.date).inDays >= 14) {
          waistDelta14d = smoothedWaist - anchor.value;
        }
      }
    }

    final silentRecomp =
        (waistDelta14d != null && weightTrend.trendDelta7dKg != null)
            ? AnthropometricService.isSilentRecomposition(
                weightDelta7DayKg: weightTrend.trendDelta7dKg!,
                smoothedWaistDelta14DayCm: waistDelta14d,
              )
            : false;

    double? diff(double? curr, double? prev) =>
        (curr != null && prev != null) ? (curr - prev) : null;

    return AnthropometricsSnapshot(
      latest: latest,
      previous: previous,
      waistCm: latest.waistCm,
      hipsCm: latest.hipsCm,
      chestCm: latest.chestCm,
      neckCm: latest.neckCm,
      bicepsCm: latest.bicepsCm,
      thighCm: latest.thighCm,
      bodyFatPct: bfPct,
      waistToHeightRatio: whtr,
      waistToHipRatio: whr,
      smoothedWaistCm: smoothedWaist,
      waistDelta14dCm: waistDelta14d,
      waistDeltaCm: diff(latest.waistCm, previous?.waistCm),
      hipsDeltaCm: diff(latest.hipsCm, previous?.hipsCm),
      chestDeltaCm: diff(latest.chestCm, previous?.chestCm),
      neckDeltaCm: diff(latest.neckCm, previous?.neckCm),
      bicepsDeltaCm: diff(latest.bicepsCm, previous?.bicepsCm),
      thighDeltaCm: diff(latest.thighCm, previous?.thighCm),
      daysSinceLastMeasurement: end.difference(dateOnly(latest.date)).inDays,
      daysSinceFullScan: latestFullScan != null
          ? end.difference(dateOnly(latestFullScan.date)).inDays
          : null,
      silentRecompActive: silentRecomp,
    );
  }

  static WorkoutWindowSnapshot summarizeWorkouts({
    required List<DailyNutritionRecord> days21d,
    required int sessions20MinPlus7d,
  }) {
    var count7 = 0;
    var mins7 = 0;
    var kcal7 = 0.0;
    var distinctDays7 = 0;
    final weekdays7 = <int>{};

    var count14 = 0;
    var mins14 = 0;
    var kcal14 = 0.0;

    var count21 = 0;
    var mins21 = 0;
    var kcal21 = 0.0;
    final activeKcalByDate = <String, double>{};

    for (var i = 0; i < days21d.length; i++) {
      final d = days21d[i];
      if (d.workoutCount > 0 || d.activeKcal > 0) {
        activeKcalByDate[d.date] = d.activeKcal;
      }
      count21 += d.workoutCount;
      mins21 += d.workoutDurationMinutes;
      kcal21 += d.activeKcal;

      if (i >= 7) {
        count14 += d.workoutCount;
        mins14 += d.workoutDurationMinutes;
        kcal14 += d.activeKcal;
      }
      if (i >= 14) {
        count7 += d.workoutCount;
        mins7 += d.workoutDurationMinutes;
        kcal7 += d.activeKcal;
        if (d.workoutCount > 0) {
          distinctDays7++;
          weekdays7.add(d.weekday);
        }
      }
    }

    final avg7 = kcal7 / 7.0;
    final avg21 = kcal21 / 21.0;

    return WorkoutWindowSnapshot(
      workoutCount7d: count7,
      workoutDurationMinutes7d: mins7,
      activeKcal7d: kcal7,
      workoutCount14d: count14,
      workoutDurationMinutes14d: mins14,
      activeKcal14d: kcal14,
      workoutCount21d: count21,
      workoutDurationMinutes21d: mins21,
      activeKcal21d: kcal21,
      sessions20MinPlus7d: sessions20MinPlus7d,
      distinctWorkoutDays7d: distinctDays7,
      activeWeekdays7d: weekdays7,
      avgDailyActiveKcal7d: avg7,
      avgDailyActiveKcal21d: avg21,
      workoutLoadDelta7dVs21dKcal: avg7 - avg21,
      activeKcalByDate: activeKcalByDate,
    );
  }

  static StepsWindowSnapshot summarizeSteps({
    required List<DailyNutritionRecord> days21d,
    required Map<String, DailyBiometricsEntry> biometricsByDate,
  }) {
    final stepSources21d = <String>{};
    String? latestSource;
    var daysWith21 = 0;

    for (final d in days21d) {
      if (d.stepSource != null && d.stepSource!.trim().isNotEmpty) {
        final src = d.stepSource!.trim();
        stepSources21d.add(src);
        latestSource = src;
      }
      if (d.steps != null) daysWith21++;
    }

    // Reset 7d & 21d step baselines on stepSource switch.
    final baselineSteps = <int>[];
    final recent7Steps = <int>[];
    String? activeSource = latestSource;
    for (var i = days21d.length - 1; i >= 0; i--) {
      final d = days21d[i];
      if (d.steps == null) continue;
      final src = (d.stepSource != null && d.stepSource!.trim().isNotEmpty)
          ? d.stepSource!.trim()
          : null;
      if (activeSource == null && src != null) {
        activeSource = src;
      } else if (activeSource != null && src != null && src != activeSource) {
        break;
      }
      baselineSteps.add(d.steps!);
      if (i >= 14) recent7Steps.add(d.steps!);
    }

    int? max7;
    var sum7 = 0;
    for (final s in recent7Steps) {
      sum7 += s;
      if (max7 == null || s > max7) max7 = s;
    }

    double? median21;
    double? avg21;
    if (baselineSteps.isNotEmpty) {
      final sorted = List<int>.from(baselineSteps)..sort();
      final mid = sorted.length ~/ 2;
      median21 = sorted.length.isOdd
          ? sorted[mid].toDouble()
          : (sorted[mid - 1] + sorted[mid]) / 2.0;
      avg21 = baselineSteps.fold<int>(0, (acc, v) => acc + v) /
          baselineSteps.length;
    }

    return StepsWindowSnapshot(
      daysWithSteps7d: recent7Steps.length,
      daysWithSteps21d: daysWith21,
      avgSteps7d: recent7Steps.isNotEmpty ? sum7 / recent7Steps.length : null,
      medianSteps21d: median21,
      avgSteps21d: avg21,
      maxSteps7d: max7,
      latestStepSource: latestSource,
      stepSources21d: stepSources21d,
      hasStepSourceSwitch21d: stepSources21d.length > 1,
      stepsByDate: biometricsByDate,
    );
  }

  static Set<String> extractNoteContextTags(Iterable<String> notes) {
    final tags = <String>{};
    for (final raw in notes) {
      final n = raw.toLowerCase();
      if (RegExp(r'\b(travel|trip|flight|vacation|holiday)\b').hasMatch(n)) {
        tags.add('travel');
      }
      if (RegExp(r'\b(restaurant|dinner\s+out|dining|party|wedding|social)\b')
          .hasMatch(n)) {
        tags.add('dining_out');
      }
      if (RegExp(r'\b(sick|ill|fever|cold|flu|injury|unwell)\b').hasMatch(n)) {
        tags.add('illness');
      }
      if (RegExp(r'\b(refeed|diet\s+break|cheat)\b').hasMatch(n)) {
        tags.add('refeed');
      }
      if (RegExp(r'\b(salty|sodium|bloated|bloat|takeout|fast\s+food)\b')
          .hasMatch(n)) {
        tags.add('high_sodium_meal');
      }
    }
    return tags;
  }

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String formatDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static MicronutrientWindowSummary buildMicronutrientWindow({
    required int windowDays,
    required List<DailyNutritionRecord> days,
    required bool isMale,
    required List<NutrientDefRecord> definitions,
    required Map<int, ({double totalAmt, double covKcal})> intakeById,
    required Map<int, double> customGoals,
    required double sodiumCeiling,
  }) {
    const excludedDeficitIds = {4, 30, 31, 32};
    var loggedDays = 0;
    var totalKcal = 0.0;
    var highSodiumDays = 0;
    for (final d in days) {
      if (d.calories > 0 || d.logCount > 0) {
        loggedDays++;
        totalKcal += d.calories;
      }
      if (d.sodiumMg != null && d.sodiumMg! >= sodiumCeiling) highSodiumDays++;
    }

    final summaries = <NutrientRdaSummary>[];
    var sumCov = 0.0;
    for (final def in definitions) {
      final custom = customGoals[def.id];
      final target = custom ?? (isMale ? def.rdaMale : def.rdaFemale);
      final stats = intakeById[def.id];
      final avgDaily =
          loggedDays > 0 ? ((stats?.totalAmt ?? 0.0) / loggedDays) : 0.0;
      final cov = (totalKcal > 0 && stats != null)
          ? (stats.covKcal / totalKcal).clamp(0.0, 1.0)
          : 0.0;
      sumCov += cov;

      final covAdjustedDaily = cov > 0 ? (avgDaily / cov) : avgDaily;
      final isEligible = loggedDays >= 3 &&
          !excludedDeficitIds.contains(def.id) &&
          target > 0 &&
          cov >= 0.60 &&
          covAdjustedDaily < target;
      final deficit = isEligible
          ? (1.0 - (covAdjustedDaily / target)).clamp(0.0, 1.0)
          : 0.0;

      summaries.add(
        NutrientRdaSummary(
          nutrientId: def.id,
          slug: def.slug,
          displayName: def.displayName,
          category: def.category,
          unit: def.unit,
          avgDailyIntake: avgDaily,
          coverageAdjustedDailyIntake: covAdjustedDaily,
          targetRda: target,
          upperLimit: def.upperLimit,
          isCustomGoal: custom != null,
          coverageRatio: cov,
          pctRda: target > 0 ? (avgDaily / target) * 100.0 : 0.0,
          coverageAdjustedPctRda:
              target > 0 ? (covAdjustedDaily / target) * 100.0 : 0.0,
          deficitRatio: deficit,
          isEligibleDeficit: isEligible,
        ),
      );
    }

    final deficits = summaries.where((s) => s.isEligibleDeficit).toList()
      ..sort((a, b) {
        final cmp = b.deficitRatio.compareTo(a.deficitRatio);
        return cmp != 0 ? cmp : a.nutrientId.compareTo(b.nutrientId);
      });

    return MicronutrientWindowSummary(
      windowDays: windowDays,
      loggedDays: loggedDays,
      meanCoveragePct:
          summaries.isNotEmpty ? (sumCov / summaries.length) * 100.0 : 0.0,
      nutrients: summaries,
      topDeficits: deficits,
      highSodiumDays: highSodiumDays,
    );
  }

  static CoachingCooldownSnapshot buildCoachingCooldowns({
    required DateTime end,
    required UserProfile? profile,
    required WeeklyMacroProgram? activeProgram,
    required List<CoachingCheckIn> allCheckInsUpToEnd,
    required List<WeeklyChallengeModel> activeChallenges,
    required List<WeeklyChallengeModel> recentHistory28d,
    required DateTime? goalStartSetting,
    required DateTime? lastDietBreakSetting,
    required DateTime? lastRefeedSetting,
    required String retiredTemplatesRaw,
    required bool extremeWildcardsEnabled,
  }) {
    var programCreatedAt = goalStartSetting ?? activeProgram?.createdAt;
    if (programCreatedAt == null && allCheckInsUpToEnd.isNotEmpty) {
      programCreatedAt = allCheckInsUpToEnd.last.createdAt;
    }

    var lastCheckInDate = allCheckInsUpToEnd.isNotEmpty
        ? allCheckInsUpToEnd.first.checkInDate
        : null;
    if (activeProgram != null &&
        !dateOnly(activeProgram.lastCheckInDate).isAfter(end)) {
      if (lastCheckInDate == null ||
          activeProgram.lastCheckInDate.isAfter(lastCheckInDate)) {
        lastCheckInDate = activeProgram.lastCheckInDate;
      }
    }

    DateTime? lastAcceptedCheckInDate;
    for (final c in allCheckInsUpToEnd) {
      if (c.isAccepted) {
        lastAcceptedCheckInDate = c.checkInDate;
        break;
      }
    }

    DateTime? lastDietBreakOrRefeedDate;
    void consider(DateTime? dt) {
      if (dt == null || dateOnly(dt).isAfter(end)) return;
      if (lastDietBreakOrRefeedDate == null ||
          dt.isAfter(lastDietBreakOrRefeedDate!)) {
        lastDietBreakOrRefeedDate = dt;
      }
    }

    consider(lastDietBreakSetting);
    consider(lastRefeedSetting);
    if (profile != null &&
        (profile.isInDietBreak || profile.reverseDietPacing != 'none')) {
      consider(end);
    }
    for (final c in allCheckInsUpToEnd) {
      final note = c.statusNote.toLowerCase();
      final mods = (c.appliedModificationsJson ?? '').toLowerCase();
      final prevProf = (c.previousProfileJson ?? '').toLowerCase();
      if (note.contains('diet break') ||
          note.contains('refeed') ||
          note.contains('reverse diet') ||
          mods.contains('dietbreak') ||
          mods.contains('refeed') ||
          mods.contains('reversediet') ||
          prevProf.contains('"isindietbreak":true')) {
        consider(c.checkInDate);
      }
    }

    return CoachingCooldownSnapshot(
      programCreatedAt: programCreatedAt,
      lastCheckInDate: lastCheckInDate,
      lastAcceptedCheckInDate: lastAcceptedCheckInDate,
      lastDietBreakOrRefeedDate: lastDietBreakOrRefeedDate,
      isIn14dGoalStartCooldown:
          programCreatedAt != null && _isWithin14Days(end, programCreatedAt),
      isIn14dDietBreakOrRefeedCooldown: lastDietBreakOrRefeedDate != null &&
          _isWithin14Days(end, lastDietBreakOrRefeedDate!),
      recentCheckIns: allCheckInsUpToEnd.take(8).toList(),
      activeChallenges: activeChallenges,
      recentChallengeHistory28d: recentHistory28d,
      retiredChallengeTemplateIds: _parseRetiredTemplates(retiredTemplatesRaw),
      extremeWildcardsEnabled: extremeWildcardsEnabled,
    );
  }

  static bool _isWithin14Days(DateTime end, DateTime since) {
    final days = end.difference(dateOnly(since)).inDays;
    return days >= 0 && days < 14;
  }

  static Set<String> _parseRetiredTemplates(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const {};
    if (trimmed.startsWith('[')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is List) {
          return decoded
              .whereType<String>()
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toSet();
        }
      } catch (_) {}
    }
    return trimmed
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
  }
}

/// Internal nutrient definition metadata loaded from `nutrient_definitions`.
class NutrientDefRecord {
  const NutrientDefRecord({
    required this.id,
    required this.slug,
    required this.displayName,
    required this.category,
    required this.unit,
    required this.rdaMale,
    required this.rdaFemale,
    this.upperLimit,
  });

  final int id;
  final String slug;
  final String displayName;
  final String category;
  final String unit;
  final double rdaMale;
  final double rdaFemale;
  final double? upperLimit;
}
