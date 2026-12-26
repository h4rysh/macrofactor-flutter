import 'dart:math' as math;

import 'package:sique/data/local/dao/deficit_mining_v2.dart';
import 'package:sique/domain/algorithms/challenge_catalog_definitions.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/challenge_template_spec.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

/// Rolling per-template stats computed from the user's 28-day challenge history.
class HistoryTemplateStats {
  const HistoryTemplateStats({
    required this.consecutiveSuccesses,
    required this.consecutiveFailures,
    required this.weeksAgoLastSeen,
    required this.appearanceShare,
    this.prospectiveShare = 0.0,
    required this.wasRecentlyDismissed,
    required this.lastFailed,
  });

  final int consecutiveSuccesses;
  final int consecutiveFailures;
  final int? weeksAgoLastSeen;
  final double appearanceShare;
  final double prospectiveShare;
  final bool wasRecentlyDismissed;
  final bool lastFailed;
}

/// History cooldown analysis and legacy `MinedDeficitMetricsV2` snapshot
/// synthesis helpers for the challenge generation pipeline.
class ChallengeHistoryAnalyzer {
  const ChallengeHistoryAnalyzer._();

  /// Computes per-template cooldown, failure streak, and appearance-share stats
  /// relative to [weekStart].
  static Map<String, HistoryTemplateStats> analyzeHistory(
    List<WeeklyChallengeModel> history,
    DateTime weekStart,
  ) {
    final sorted = List<WeeklyChallengeModel>.from(history)
      ..sort((a, b) => b.weekStartDate.compareTo(a.weekStartDate));
    final actualDistinctWeeks = sorted
        .map((c) => fmtDate(c.weekStartDate))
        .toSet()
        .length;
    final distinctWeeks = actualDistinctWeeks.clamp(4, 52);

    final byTemplate = <String, List<WeeklyChallengeModel>>{};
    for (final ch in sorted) {
      final tid = ch.templateId;
      if (tid == null || tid.isEmpty) continue;
      byTemplate.putIfAbsent(tid, () => []).add(ch);
    }

    final result = <String, HistoryTemplateStats>{};
    for (final entry in byTemplate.entries) {
      final list = entry.value;
      var consecutiveSuccess = 0;
      for (final ch in list) {
        if (ch.status == ChallengeStatus.completed) {
          consecutiveSuccess++;
        } else {
          break;
        }
      }
      var consecutiveFail = 0;
      for (final ch in list) {
        if (ch.status == ChallengeStatus.failed) {
          consecutiveFail++;
        } else {
          break;
        }
      }

      final latest = list.first;
      final daysAgo = weekStart.difference(latest.weekStartDate).inDays;
      final weeksAgo = daysAgo < 0 ? 0 : (daysAgo ~/ 7);
      final dismissed = list.any((c) => c.status == ChallengeStatus.dismissed);
      final appearanceWeeks = list
          .map((c) => fmtDate(c.weekStartDate))
          .toSet()
          .length;
      final prospectiveShare = actualDistinctWeeks >= 4
          ? (appearanceWeeks + 1) / (actualDistinctWeeks + 1)
          : appearanceWeeks / 4.0;

      result[entry.key] = HistoryTemplateStats(
        consecutiveSuccesses: consecutiveSuccess,
        consecutiveFailures: consecutiveFail,
        weeksAgoLastSeen: weeksAgo,
        appearanceShare: appearanceWeeks / distinctWeeks,
        prospectiveShare: prospectiveShare,
        wasRecentlyDismissed: dismissed,
        lastFailed: latest.status == ChallengeStatus.failed,
      );
    }
    return result;
  }

  /// Returns wildcard subtypes seen within the past [weeks] prior to [weekStart].
  static Set<String> recentWildcardSubtypesWithinWeeks(
    List<WeeklyChallengeModel> history,
    DateTime weekStart,
    int weeks, {
    Map<String, ChallengeTemplateSpec>? catalogById,
  }) {
    final cutoff = weekStart.subtract(Duration(days: weeks * 7));
    final subtypes = <String>{};
    for (final ch in history) {
      if (!ch.isWildcard) continue;
      if (ch.weekStartDate.isBefore(cutoff)) continue;
      final spec =
          (catalogById != null ? catalogById[ch.templateId] : null) ??
          ChallengeCatalogDefinitions.byId(ch.templateId);
      if (spec?.wildcardSubtype != null) {
        subtypes.add(spec!.wildcardSubtype!);
      }
    }
    return subtypes;
  }

  /// Returns nutrient IDs targeted within the past [weeks] prior to [weekStart].
  static Set<int> recentNutrientIdsWithinWeeks(
    List<WeeklyChallengeModel> history,
    DateTime weekStart,
    int weeks, {
    Map<String, ChallengeTemplateSpec>? catalogById,
  }) {
    final cutoff = weekStart.subtract(Duration(days: weeks * 7));
    final ids = <int>{};
    for (final ch in history) {
      if (ch.weekStartDate.isBefore(cutoff)) continue;
      final spec =
          (catalogById != null ? catalogById[ch.templateId] : null) ??
          ChallengeCatalogDefinitions.byId(ch.templateId);
      if (spec?.nutrientId != null) {
        ids.add(spec!.nutrientId!);
      }
    }
    return ids;
  }

  /// Synthesizes an [AllDataWeeklySnapshot] when callers pass legacy
  /// [MinedDeficitMetricsV2] without a pre-built snapshot.
  static AllDataWeeklySnapshot synthesizeSnapshotFromMetrics({
    required String userId,
    required DateTime asOfDate,
    required GoalType goalType,
    required String dietType,
    required Set<String> allergies,
    required double proteinTargetG,
    required double calorieTargetKcal,
    required MinedDeficitMetricsV2? metrics,
    required List<WeeklyChallengeModel> history,
    required Set<String> retiredTemplateIds,
    required bool extremeWildcardsEnabled,
  }) {
    final m = metrics;
    final loggedDays = m?.totalLoggedDays ?? 0;
    final avgP = m?.avgDailyProteinG ?? 0.0;
    final avgF = m?.avgFiberG ?? 0.0;
    final weighIns = m?.weighInDays ?? 0;
    final workouts = m?.workoutDays ?? 0;
    final lateSnacks = m?.lateNightSnackDays ?? 0;
    final measDays = m?.daysSinceLastMeasurement;

    final microSummaries = <NutrientRdaSummary>[];
    if (m != null &&
        m.worstNutrientId != null &&
        m.worstNutrientName != null &&
        m.worstNutrientRda != null &&
        (m.worstNutrientDeficitRatio ?? 0.0) > 0.25) {
      final rda = m.worstNutrientRda!;
      final avg =
          m.worstNutrientDailyAvg ??
          (rda * (1.0 - m.worstNutrientDeficitRatio!));
      microSummaries.add(
        NutrientRdaSummary(
          nutrientId: m.worstNutrientId!,
          slug: m.worstNutrientName!.toLowerCase(),
          displayName: m.worstNutrientName!,
          category: 'mineral',
          unit: m.worstNutrientUnit ?? '',
          avgDailyIntake: avg,
          coverageAdjustedDailyIntake: avg,
          targetRda: rda,
          isCustomGoal: false,
          coverageRatio: 0.85,
          pctRda: rda > 0 ? (avg / rda) * 100.0 : 0.0,
          coverageAdjustedPctRda: rda > 0 ? (avg / rda) * 100.0 : 0.0,
          deficitRatio: m.worstNutrientDeficitRatio!,
          isEligibleDeficit: true,
        ),
      );
    }

    final dailySignals = List<DailyNutritionRecord>.generate(7, (idx) {
      final day = asOfDate.subtract(Duration(days: 6 - idx));
      final isLogged = idx < loggedDays.clamp(0, 7);
      final hitP = m != null && idx < m.proteinHitDays;
      final hasProduce = m != null && idx < m.produceDays;
      return DailyNutritionRecord(
        date: fmtDate(day),
        weekday: day.weekday,
        isWeekend: day.weekday >= DateTime.friday,
        calories: isLogged ? calorieTargetKcal * 0.95 : 0.0,
        proteinG: isLogged ? (hitP ? proteinTargetG : avgP) : 0.0,
        carbsG: isLogged ? 160.0 : 0.0,
        fatG: isLogged ? 55.0 : 0.0,
        fiberG: isLogged ? avgF : 0.0,
        logCount: isLogged ? 3 : 0,
        mealTypes: isLogged ? const {'breakfast', 'lunch', 'dinner'} : const {},
        hasOnlyLowOrStandardOil: isLogged,
        hasZeroAddedOil: false,
        lateNightSnackCount: idx < lateSnacks ? 1 : 0,
        proteinBefore11G: isLogged ? avgP * 0.25 : 0.0,
        mealsWith20gProtein: isLogged ? (hitP ? 3 : 1) : 0,
        mealsWith6gFiber: isLogged ? (avgF >= 20 ? 3 : 1) : 0,
        produceCount: hasProduce ? 2 : 0,
        isComplete: isLogged,
        activeKcal: 0.0,
        workoutCount: idx < workouts ? 1 : 0,
        workoutDurationMinutes: idx < workouts ? 40 : 0,
        scaleWeightKg: idx < weighIns ? 74.0 : null,
        hadExtendedFast: false,
      );
    });

    final microWindow = MicronutrientWindowSummary(
      windowDays: 7,
      loggedDays: loggedDays,
      meanCoveragePct: microSummaries.isNotEmpty ? 85.0 : 0.0,
      nutrients: microSummaries,
      topDeficits: microSummaries,
      highSodiumDays: 0,
    );

    MacroAdherenceWindow buildMacroWindow(int windowDays) =>
        MacroAdherenceWindow(
          windowDays: windowDays,
          loggedDays: loggedDays,
          completeDays: loggedDays,
          loggingAdherencePct: (loggedDays / 7.0) * 100.0,
          totalCalories: calorieTargetKcal * loggedDays,
          totalProteinG: avgP * loggedDays,
          totalCarbsG: 160.0 * loggedDays,
          totalFatG: 55.0 * loggedDays,
          totalFiberG: avgF * loggedDays,
          avgCalories: calorieTargetKcal,
          avgProteinG: avgP,
          avgCarbsG: 160.0,
          avgFatG: 55.0,
          avgFiberG: avgF,
          proteinCompliancePct: proteinTargetG > 0
              ? (avgP / proteinTargetG) * 100.0
              : null,
          weekdayLoggedDays: math.min(4, loggedDays),
          weekendLoggedDays: math.max(0, loggedDays - 4),
          lateNightSnackDays: lateSnacks,
        );

    return AllDataWeeklySnapshot(
      userId: userId,
      asOfDate: asOfDate,
      asOfDateStr: fmtDate(asOfDate),
      hasProfile: true,
      dietType: dietType,
      allergies: allergies,
      goalType: goalType,
      programMode: ProgramMode.coached,
      isMale: true,
      heightCm: 175.0,
      currentWeightKg: 74.0,
      targetWeightKg: 70.0,
      weeklyRateOfChangePct: goalType == GoalType.fatLoss ? 0.75 : 0.25,
      proteinPreference: ProteinPreference.high,
      distributionMode: 'even',
      isInDietBreak: false,
      reverseDietPacing: 'none',
      dailyAverageTargetKcal: calorieTargetKcal,
      proteinTargetG: proteinTargetG,
      dailySignals21d: dailySignals,
      nutrition7d: buildMacroWindow(7),
      nutrition14d: buildMacroWindow(14),
      micronutrients7d: microWindow,
      micronutrients14d: microWindow,
      weightTrend: WeightTrendSnapshot(
        latestScaleWeightKg: weighIns > 0 ? 74.0 : null,
        weighInCount7d: weighIns,
        weighInCount14d: weighIns,
        weighInCount21d: weighIns,
      ),
      anthropometrics: AnthropometricsSnapshot(
        daysSinceLastMeasurement: measDays,
        daysSinceFullScan: measDays,
        silentRecompActive: false,
      ),
      workouts: WorkoutWindowSnapshot(
        workoutCount7d: workouts,
        workoutDurationMinutes7d: workouts * 40,
        activeKcal7d: workouts * 200.0,
        workoutCount14d: workouts,
        workoutDurationMinutes14d: workouts * 40,
        activeKcal14d: workouts * 200.0,
        workoutCount21d: workouts,
        workoutDurationMinutes21d: workouts * 40,
        activeKcal21d: workouts * 200.0,
        sessions20MinPlus7d: workouts,
        distinctWorkoutDays7d: workouts,
        avgDailyActiveKcal7d: 0.0,
        avgDailyActiveKcal21d: 0.0,
        workoutLoadDelta7dVs21dKcal: 0.0,
      ),
      steps: StepsWindowSnapshot(
        daysWithSteps7d: 0,
        daysWithSteps21d: 0,
        hasStepSourceSwitch21d: false,
      ),
      fastingAndNotes: FastingAndNotesSnapshot(
        completedFasts7d: m?.extendedFastCount ?? 0,
        completedFasts14d: m?.extendedFastCount ?? 0,
        completed20hFasts7d: 0,
      ),
      cooldowns: CoachingCooldownSnapshot(
        isIn14dGoalStartCooldown: false,
        isIn14dDietBreakOrRefeedCooldown: false,
        recentChallengeHistory28d: history,
        retiredChallengeTemplateIds: retiredTemplateIds,
        extremeWildcardsEnabled: extremeWildcardsEnabled,
      ),
      customRecipeCount: 0,
    );
  }

  /// Formats [d] as `YYYY-MM-DD`.
  static String fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
