import 'dart:convert';
import 'dart:math' as math;

import 'package:sique/domain/algorithms/challenge_catalog_definitions.dart';
import 'package:sique/domain/algorithms/challenge_habit_calibrator.dart';
import 'package:sique/domain/algorithms/challenge_history_analyzer.dart';
import 'package:sique/domain/algorithms/whole_food_hint_service.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/challenge_template_spec.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sqlite3/common.dart';

/// Scored candidate produced by instantiating a declarative [ChallengeTemplateSpec].
class InstantiatedChallengeCandidate {
  const InstantiatedChallengeCandidate({
    required this.spec,
    required this.score,
    required this.severity,
    required this.challenge,
  });

  final ChallengeTemplateSpec spec;
  final double score;
  final double severity;
  final WeeklyChallengeModel challenge;
}

/// Pure declarative eligibility filter, calibrator, template renderer, and
/// scorer for [ChallengeTemplateSpec].
class ChallengeTemplateInstantiator {
  const ChallengeTemplateInstantiator._();

  /// Replaces `{key}` placeholders in [template] from [vars] in a single pass.
  static String renderTemplate(String template, Map<String, String> vars) {
    return template.replaceAllMapped(RegExp(r'\{([a-zA-Z0-9_]+)\}'), (match) {
      final key = match.group(1)!;
      return vars[key] ?? match.group(0)!;
    });
  }

  /// Checks whether [spec] passes goal, diet, blacklist, cooldown, and
  /// declarative [ChallengeDataNeeds] prerequisites.
  static bool passesEligibility({
    required ChallengeTemplateSpec spec,
    required GoalType goalType,
    required String dietType,
    required bool extremeWildcardsEnabled,
    required Set<String> retiredTemplateIds,
    required Set<String> excludedTemplateIds,
    required HistoryTemplateStats? historyStats,
    required AllDataWeeklySnapshot snapshot,
    required int plannedWorkoutDays,
    required double safeProteinTarget,
  }) {
    if (!spec.isEligibleFor(goalType, dietType)) return false;
    if (retiredTemplateIds.contains(spec.id)) return false;
    if (excludedTemplateIds.contains(spec.id)) return false;
    if (spec.isExtreme && !extremeWildcardsEnabled) return false;

    // Retired for 4 weeks after 2 consecutive failures
    if (historyStats != null &&
        historyStats.consecutiveFailures >= 2 &&
        (historyStats.weeksAgoLastSeen ?? 99) < 4) {
      return false;
    }

    // Defense-in-depth nutrient safety checks
    if (spec.nutrientId != null) {
      final nid = spec.nutrientId!;
      if (ChallengeCatalogDefinitions.blacklistedNutrientIds.contains(nid)) {
        return false;
      }
      if (ChallengeCatalogDefinitions.noVeganNutrientIds.contains(nid) &&
          dietType == 'vegan') {
        return false;
      }
      if (ChallengeCatalogDefinitions.fishOnlyNutrientIds.contains(nid) &&
          !ChallengeTemplateSpec.fishEatingDiets.contains(dietType)) {
        return false;
      }
    }

    final needs = spec.dataNeeds;
    final logged7d = snapshot.nutrition7d.loggedDays;
    if (logged7d < needs.minLoggedDays) return false;
    if (needs.minStepDays7d > 0 &&
        snapshot.steps.daysWithSteps7d < needs.minStepDays7d) {
      return false;
    }
    if (needs.requiresWorkoutSchedule && plannedWorkoutDays <= 0) {
      return false;
    }
    if (needs.requiresWorkoutLogs &&
        snapshot.workouts.workoutCount14d <= 0 &&
        plannedWorkoutDays <= 0) {
      return false;
    }
    if (needs.requiresScaleLogs &&
        snapshot.weightTrend.weighInCount14d <= 0 &&
        !spec.week1Anchor) {
      return false;
    }
    if (needs.minWeekendOvershootPct != null) {
      final overshoot = snapshot.nutrition7d.weekendOvershootPct;
      if (overshoot == null || overshoot < needs.minWeekendOvershootPct!) {
        return false;
      }
    }
    if (needs.minDaysSinceWaistLog != null) {
      final daysSince = snapshot.anthropometrics.daysSinceLastMeasurement;
      if (daysSince != null && daysSince < needs.minDaysSinceWaistLog!) {
        return false;
      }
    }
    if (needs.minDaysSinceFullMeasurement != null) {
      final daysSinceFull = snapshot.anthropometrics.daysSinceFullScan;
      if (daysSinceFull != null &&
          daysSinceFull < needs.minDaysSinceFullMeasurement!) {
        return false;
      }
    }
    if (needs.minProteinDeficitRatio != null) {
      final proteinRatio = safeProteinTarget > 0
          ? (snapshot.nutrition7d.avgProteinG / safeProteinTarget)
          : 1.0;
      if (proteinRatio > (1.0 - needs.minProteinDeficitRatio!)) {
        return false;
      }
    }
    if (needs.minLateNightSnackDays != null &&
        snapshot.nutrition7d.lateNightSnackDays <
            needs.minLateNightSnackDays!) {
      return false;
    }

    return true;
  }

  /// Instantiates and scores [spec] using `(spec.family, spec.ruleKind,
  /// spec.metric, spec.params)` and renders `spec.titleTemplate` &
  /// `spec.descriptionTemplate`.
  static InstantiatedChallengeCandidate? instantiateAndScore({
    required ChallengeTemplateSpec spec,
    required AllDataWeeklySnapshot snapshot,
    required CommonDatabase? db,
    required String userId,
    required String dietType,
    required Set<String> allergies,
    required double safeProteinTarget,
    required double safeKcalTarget,
    required int plannedWorkoutDays,
    required DateTime weekStart,
    required DateTime weekEnd,
    required String weekStartIso,
    required DateTime createdAt,
    required int seed,
    required HistoryTemplateStats? stats,
    required Set<int> recentNutrientIds3w,
    required bool isFirstWeek,
  }) {
    final staircase = stats == null
        ? 0
        : (stats.consecutiveSuccesses >= 2 ? 1 : (stats.lastFailed ? -1 : 0));

    final loggedDays = math.max(1, snapshot.nutrition7d.loggedDays);
    final recentSignals = snapshot.dailySignals21d.length > 14
        ? snapshot.dailySignals21d.sublist(snapshot.dailySignals21d.length - 14)
        : snapshot.dailySignals21d;
    final signalWindowLen = math.max(
      1,
      recentSignals.where((d) => d.logCount > 0 || d.calories > 0).length,
    );

    int calibrateDays({
      required double baselineShare,
      int minDays = 3,
      int maxDays = 6,
    }) {
      final raw = (7.0 * baselineShare.clamp(0.0, 1.0)).round() + 1;
      final adjusted = isFirstWeek ? math.min(4, raw) : (raw + staircase);
      return adjusted.clamp(minDays, maxDays);
    }

    final isNovelTemplate =
        stats == null || (stats.weeksAgoLastSeen ?? 99) >= 3;
    final novelty =
        (spec.nutrientId != null
            ? (isNovelTemplate &&
                  !recentNutrientIds3w.contains(spec.nutrientId))
            : isNovelTemplate)
        ? 1.0
        : 0.0;
    final recentRepeat =
        (stats != null &&
            (stats.weeksAgoLastSeen ?? 99) < 2 &&
            !stats.lastFailed)
        ? 1.0
        : 0.0;
    final recentlyDismissed = (stats != null && stats.wasRecentlyDismissed)
        ? 1.0
        : 0.0;
    final week1Boost = (isFirstWeek && spec.week1Anchor) ? 50.0 : 0.0;
    final tinyTiebreak = (fnv1a32FromParts([seed, spec.id]) % 1000) / 100000.0;

    switch (spec.family) {
      case ChallengeFamily.nutrientGap:
        return _instantiateNutrientGap(
          spec: spec,
          snapshot: snapshot,
          db: db,
          userId: userId,
          dietType: dietType,
          allergies: allergies,
          safeProteinTarget: safeProteinTarget,
          safeKcalTarget: safeKcalTarget,
          weekStart: weekStart,
          weekEnd: weekEnd,
          weekStartIso: weekStartIso,
          createdAt: createdAt,
          seed: seed,
          recentSignals: recentSignals,
          signalWindowLen: signalWindowLen,
          calibrateDays: calibrateDays,
          novelty: novelty,
          recentRepeat: recentRepeat,
          recentlyDismissed: recentlyDismissed,
          tinyTiebreak: tinyTiebreak,
        );

      case ChallengeFamily.habit:
        final habit = ChallengeHabitCalibrator.calibrateHabit(
          spec: spec,
          snapshot: snapshot,
          safeProteinTarget: safeProteinTarget,
          safeKcalTarget: safeKcalTarget,
          plannedWorkoutDays: plannedWorkoutDays,
          recentSignals: recentSignals,
          signalWindowLen: signalWindowLen,
          loggedDays: loggedDays,
          calibrateDays: calibrateDays,
          staircase: staircase,
          isFirstWeek: isFirstWeek,
        );
        if (habit == null) return null;

        final severity = habit.severity.clamp(0.0, 1.0);
        final score =
            100.0 * severity +
            20.0 * novelty +
            15.0 * habit.familiarity -
            40.0 * recentRepeat -
            25.0 * recentlyDismissed +
            week1Boost +
            tinyTiebreak;

        final vars = <String, String>{
          ..._paramsAsVars(spec.params),
          'unit': spec.unit,
          ...habit.vars,
        };
        final payload = jsonEncode({
          'templateId': spec.id,
          'metric': spec.metric,
          'ruleKind': spec.ruleKind.wireName,
          'threshold': habit.threshold,
          'requiredCount': habit.targetValue,
          'kcalTarget': safeKcalTarget.roundToDouble(),
          'proteinTargetG': safeProteinTarget.roundToDouble(),
          ...spec.params,
          'seed': seed,
        });

        return InstantiatedChallengeCandidate(
          spec: spec,
          score: score,
          severity: severity,
          challenge: WeeklyChallengeModel(
            id: 'chk_${userId}_${spec.id}_${weekStartIso}_$seed',
            userId: userId,
            type: spec.legacyChallengeType,
            title: renderTemplate(spec.titleTemplate, vars),
            description: renderTemplate(spec.descriptionTemplate, vars),
            targetMetric: habit.targetMetric,
            targetValue: habit.targetValue,
            unit: spec.unit,
            weekStartDate: weekStart,
            weekEndDate: weekEnd,
            createdAt: createdAt,
            templateId: spec.id,
            ruleKind: spec.ruleKind.wireName,
            rulePayload: payload,
          ),
        );

      case ChallengeFamily.wildcard:
        final wildcard = ChallengeHabitCalibrator.calibrateWildcard(
          spec: spec,
          snapshot: snapshot,
          safeProteinTarget: safeProteinTarget,
          safeKcalTarget: safeKcalTarget,
        );
        const wildcardSeverity = 0.30;
        final familiarity = snapshot.nutrition7d.loggedDays >= 3 ? 1.0 : 0.0;
        final score =
            100.0 * wildcardSeverity +
            20.0 * novelty +
            15.0 * familiarity -
            40.0 * recentRepeat -
            25.0 * recentlyDismissed +
            (isFirstWeek && spec.week1Anchor ? 30.0 : 0.0) +
            tinyTiebreak;

        final vars = <String, String>{
          ..._paramsAsVars(spec.params),
          'n': '1',
          'unit': spec.unit,
          'kcalTarget': '${safeKcalTarget.round()}',
          'target': '${safeProteinTarget.round()}',
          ...wildcard.vars,
        };
        final payload = jsonEncode({
          'templateId': spec.id,
          'metric': spec.metric,
          'ruleKind': spec.ruleKind.wireName,
          'wildcardSubtype': spec.wildcardSubtype,
          ...wildcard.extraPayload,
          'seed': seed,
        });

        return InstantiatedChallengeCandidate(
          spec: spec,
          score: score,
          severity: wildcardSeverity,
          challenge: WeeklyChallengeModel(
            id: 'chk_${userId}_${spec.id}_${weekStartIso}_$seed',
            userId: userId,
            type: spec.legacyChallengeType,
            title: renderTemplate(spec.titleTemplate, vars),
            description: renderTemplate(spec.descriptionTemplate, vars),
            targetMetric: spec.metric,
            targetValue: wildcard.targetValue,
            unit: spec.unit,
            weekStartDate: weekStart,
            weekEndDate: weekEnd,
            createdAt: createdAt,
            templateId: spec.id,
            ruleKind: spec.ruleKind.wireName,
            rulePayload: payload,
            isWildcard: true,
          ),
        );
    }
  }

  static InstantiatedChallengeCandidate? _instantiateNutrientGap({
    required ChallengeTemplateSpec spec,
    required AllDataWeeklySnapshot snapshot,
    required CommonDatabase? db,
    required String userId,
    required String dietType,
    required Set<String> allergies,
    required double safeProteinTarget,
    required double safeKcalTarget,
    required DateTime weekStart,
    required DateTime weekEnd,
    required String weekStartIso,
    required DateTime createdAt,
    required int seed,
    required List<DailyNutritionRecord> recentSignals,
    required int signalWindowLen,
    required int Function({
      required double baselineShare,
      int minDays,
      int maxDays,
    })
    calibrateDays,
    required double novelty,
    required double recentRepeat,
    required double recentlyDismissed,
    required double tinyTiebreak,
  }) {
    if (db == null) return null;

    final minDays = (spec.params['minDays'] as num?)?.round() ?? 3;
    final maxDays = (spec.params['maxDays'] as num?)?.round() ?? 6;

    if (spec.metric == 'protein_food_gap' || spec.nutrientId == null) {
      final floorPct =
          (spec.params['proteinFloorPct'] as num?)?.toDouble() ?? 0.85;
      final avgP = snapshot.nutrition7d.avgProteinG;
      final ratio = avgP / safeProteinTarget;
      if (ratio >= floorPct) return null;

      final gapG = safeProteinTarget - avgP;
      final hints = WholeFoodHintService.findWholeFoodHintsForProtein(
        db: db,
        dietType: dietType,
        userAllergies: allergies,
        dailyCalorieTargetKcal: safeKcalTarget,
        proteinGapG: gapG,
        recent30dFoodIds: snapshot.recent30dFoodIds,
        seed: seed,
      );
      if (hints.isEmpty) return null;

      final hitDays = recentSignals
          .where((d) => d.proteinG >= safeProteinTarget * floorPct)
          .length;
      final nDays = calibrateDays(
        baselineShare: hitDays / signalWindowLen,
        minDays: minDays,
        maxDays: maxDays,
      );
      final proteinFloorG = (safeProteinTarget * floorPct).round();
      final hintServingsByFoodId = {
        for (final h in hints) '${h.foodId}': h.servingsPerDay,
      };
      final hintNames = hints
          .map((h) => WholeFoodHintService.shortFoodName(h.name))
          .join(', ');
      final hintServings = hints
          .map(
            (h) =>
                '${h.servingsPerDay} x ${WholeFoodHintService.shortFoodName(h.name)}',
          )
          .join(', ');

      final severity = (1.0 - ratio).clamp(0.15, 1.0);
      final familiarity =
          hints.any((h) => snapshot.recent30dFoodIds.contains(h.foodId))
          ? 1.0
          : 0.0;
      final score =
          100.0 * severity +
          20.0 * novelty +
          15.0 * familiarity -
          40.0 * recentRepeat -
          25.0 * recentlyDismissed +
          tinyTiebreak;

      final vars = <String, String>{
        ..._paramsAsVars(spec.params),
        'n': '$nDays',
        'target': '$proteinFloorG',
        'proteinFloorG': '$proteinFloorG',
        'nutrient': (spec.params['nutrientLabel'] as String?) ?? 'Protein',
        'hints': hintNames,
        'hintServings': hintServings,
        'k': '${hints.first.servingsPerDay}',
        'unit': spec.unit,
      };
      final payload = jsonEncode({
        'templateId': spec.id,
        'metric': spec.metric,
        'proteinFloorG': proteinFloorG,
        'requiredDays': nDays,
        'hintFoodIds': hints.map((h) => h.foodId).toList(),
        'hintServingsByFoodId': hintServingsByFoodId,
        'seed': seed,
      });

      return InstantiatedChallengeCandidate(
        spec: spec,
        score: score,
        severity: severity,
        challenge: WeeklyChallengeModel(
          id: 'chk_${userId}_${spec.id}_${weekStartIso}_$seed',
          userId: userId,
          type: spec.legacyChallengeType,
          title: renderTemplate(spec.titleTemplate, vars),
          description: renderTemplate(spec.descriptionTemplate, vars),
          targetMetric: 'days_hit',
          targetValue: nDays.toDouble(),
          unit: spec.unit,
          weekStartDate: weekStart,
          weekEndDate: weekEnd,
          createdAt: createdAt,
          templateId: spec.id,
          ruleKind: spec.ruleKind.wireName,
          rulePayload: payload,
          hintFoodIds: hints.map((h) => h.foodId).toList(),
        ),
      );
    }

    final nid = spec.nutrientId!;
    final summary =
        snapshot.micronutrients7d.byId(nid) ??
        snapshot.micronutrients14d.byId(nid);
    if (summary == null ||
        summary.coverageRatio < spec.dataNeeds.minMicroCoverageRatio ||
        summary.targetRda <= 0) {
      return null;
    }
    final thresholdFraction = summary.isCustomGoal ? 0.80 : 0.75;
    if (summary.coverageAdjustedDailyIntake >=
        summary.targetRda * thresholdFraction) {
      return null;
    }

    final gapAmt = math.max(
      0.0,
      summary.targetRda - summary.coverageAdjustedDailyIntake,
    );
    final hints = WholeFoodHintService.findWholeFoodHintsForNutrient(
      db: db,
      nutrientId: nid,
      secondaryNutrientId: spec.secondaryNutrientId,
      dietType: dietType,
      userAllergies: allergies,
      dailyCalorieTargetKcal: safeKcalTarget,
      gapAmount: gapAmt,
      targetRda: summary.targetRda,
      recent30dFoodIds: snapshot.recent30dFoodIds,
      seed: seed,
    );
    if (hints.isEmpty) return null;

    final pBaseline = (summary.coverageAdjustedDailyIntake / summary.targetRda)
        .clamp(0.0, 0.85);
    final nDays = calibrateDays(
      baselineShare: pBaseline,
      minDays: minDays,
      maxDays: maxDays,
    );
    final rdaThresholdPct =
        (spec.params['rdaThresholdPct'] as num?)?.toDouble() ?? 80.0;
    final thresholdAmt = summary.targetRda * (rdaThresholdPct / 100.0);
    final hintServingsByFoodId = {
      for (final h in hints) '${h.foodId}': h.servingsPerDay,
    };
    final hintNames = hints
        .map((h) => WholeFoodHintService.shortFoodName(h.name))
        .join(', ');
    final hintServings = hints
        .map(
          (h) =>
              '${h.servingsPerDay} x ${WholeFoodHintService.shortFoodName(h.name)}',
        )
        .join(', ');
    final nutrientLabel =
        (spec.params['nutrientLabel'] as String?) ?? summary.displayName;
    final thresholdDisplay =
        '${thresholdAmt.toStringAsFixed(0)}${summary.unit}';

    final severity = summary.deficitRatio.clamp(0.1, 1.0);
    final familiarity =
        hints.any((h) => snapshot.recent30dFoodIds.contains(h.foodId))
        ? 1.0
        : 0.0;
    final score =
        100.0 * severity +
        20.0 * novelty +
        15.0 * familiarity -
        40.0 * recentRepeat -
        25.0 * recentlyDismissed +
        tinyTiebreak;

    final vars = <String, String>{
      ..._paramsAsVars(spec.params),
      'n': '$nDays',
      'nutrient': nutrientLabel,
      'target': thresholdDisplay,
      'threshold': thresholdDisplay,
      'hints': hintNames,
      'hintServings': hintServings,
      'k': '${hints.first.servingsPerDay}',
      'unit': summary.unit,
    };
    final payload = jsonEncode({
      'templateId': spec.id,
      'nutrientId': nid,
      'secondaryNutrientId': spec.secondaryNutrientId,
      'rdaThreshold': thresholdAmt,
      'requiredDays': nDays,
      'hintFoodIds': hints.map((h) => h.foodId).toList(),
      'hintServingsByFoodId': hintServingsByFoodId,
      'seed': seed,
    });

    return InstantiatedChallengeCandidate(
      spec: spec,
      score: score,
      severity: severity,
      challenge: WeeklyChallengeModel(
        id: 'chk_${userId}_${spec.id}_${weekStartIso}_$seed',
        userId: userId,
        type: spec.legacyChallengeType,
        title: renderTemplate(spec.titleTemplate, vars),
        description: renderTemplate(spec.descriptionTemplate, vars),
        targetMetric: 'micro:$nid:${thresholdAmt.toStringAsFixed(2)}',
        targetValue: nDays.toDouble(),
        unit: spec.unit,
        weekStartDate: weekStart,
        weekEndDate: weekEnd,
        createdAt: createdAt,
        templateId: spec.id,
        ruleKind: spec.ruleKind.wireName,
        rulePayload: payload,
        hintFoodIds: hints.map((h) => h.foodId).toList(),
      ),
    );
  }

  static Map<String, String> _paramsAsVars(Map<String, Object?> params) {
    final result = <String, String>{};
    for (final entry in params.entries) {
      final v = entry.value;
      if (v == null) continue;
      if (v is double) {
        result[entry.key] = v == v.roundToDouble()
            ? v.round().toString()
            : v.toString();
      } else {
        result[entry.key] = v.toString();
      }
    }
    return result;
  }
}
