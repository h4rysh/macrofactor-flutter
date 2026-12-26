import 'dart:math' as math;

import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/challenge_template_spec.dart';

typedef HabitCalibrationResult = ({
  String targetMetric,
  double targetValue,
  double? threshold,
  double severity,
  double familiarity,
  Map<String, String> vars,
});

typedef WildcardCalibrationResult = ({
  double targetValue,
  Map<String, Object?> extraPayload,
  Map<String, String> vars,
});

/// Declarative metric- and ruleKind-driven calibrator for habit and wildcard
/// challenge templates.
class ChallengeHabitCalibrator {
  const ChallengeHabitCalibrator._();

  /// Calibrates a habit [ChallengeTemplateSpec] from snapshot telemetry and
  /// `spec.params`, falling back to a generic declarative handler for any
  /// custom `(ruleKind, metric, params)` template.
  static HabitCalibrationResult? calibrateHabit({
    required ChallengeTemplateSpec spec,
    required AllDataWeeklySnapshot snapshot,
    required double safeProteinTarget,
    required double safeKcalTarget,
    required int plannedWorkoutDays,
    required List<DailyNutritionRecord> recentSignals,
    required int signalWindowLen,
    required int loggedDays,
    required int Function({
      required double baselineShare,
      int minDays,
      int maxDays,
    })
    calibrateDays,
    required int staircase,
    required bool isFirstWeek,
  }) {
    final avgP = snapshot.nutrition7d.avgProteinG;
    final avgF = snapshot.nutrition7d.avgFiberG;
    final minDays = (spec.params['minDays'] as num?)?.round() ?? 3;
    final maxDays = (spec.params['maxDays'] as num?)?.round() ?? 6;

    switch (spec.metric) {
      case 'protein_g':
        final hitDays = recentSignals
            .where((d) => d.proteinG >= safeProteinTarget)
            .length;
        final n = calibrateDays(
          baselineShare: hitDays / signalWindowLen,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'days_hit',
          targetValue: n.toDouble(),
          threshold: safeProteinTarget,
          severity: ((1.0 - (avgP / safeProteinTarget)) * 0.85).clamp(0.1, 1.0),
          familiarity: hitDays > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '${safeProteinTarget.round()}'},
        );

      case 'total_protein_g':
        if (avgP >= safeProteinTarget * 0.85) return null;
        final minW = (spec.params['minWeeklyG'] as num?)?.toDouble() ?? 250.0;
        final maxW = (spec.params['maxWeeklyG'] as num?)?.toDouble() ?? 2000.0;
        final rawGoal =
            ((7.0 * avgP * (1.15 + staircase * 0.05)) / 25.0).round() * 25.0;
        final weeklyTarget = rawGoal
            .clamp(0.60 * 7.0 * safeProteinTarget, 7.0 * safeProteinTarget)
            .clamp(minW, maxW);
        return (
          targetMetric: 'total_protein_g',
          targetValue: weeklyTarget,
          threshold: weeklyTarget,
          severity: ((1.0 - (avgP / math.max(safeProteinTarget, 60.0))) * 1.25)
              .clamp(0.35, 1.0),
          familiarity: avgP > 0 ? 1.0 : 0.0,
          vars: {
            'total': '${weeklyTarget.round()}',
            'avg': '${avgP.round()}',
            'target': '${safeProteinTarget.round()}',
          },
        );

      case 'fiber_g':
        final minG = (spec.params['minG'] as num?)?.toDouble() ?? 18.0;
        final maxG = (spec.params['maxG'] as num?)?.toDouble() ?? 30.0;
        final stepG = (avgF + 4.0 + staircase * 2.0).clamp(minG, maxG).round();
        final hitDays = recentSignals.where((d) => d.fiberG >= stepG).length;
        final n = calibrateDays(
          baselineShare: hitDays / signalWindowLen,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'fiber:$stepG',
          targetValue: n.toDouble(),
          threshold: stepG.toDouble(),
          severity: ((25.0 - avgF) / 25.0 * 0.75).clamp(0.10, 0.75),
          familiarity: avgF >= 12.0 ? 1.0 : 0.0,
          vars: {
            'g': '$stepG',
            'n': '$n',
            'avg': avgF.toStringAsFixed(1),
            'target': '$stepG',
          },
        );

      case 'produce_servings':
        final minServings =
            (spec.params['minServings'] as num?)?.toDouble() ?? 2.0;
        final prodDays = recentSignals.where((d) => d.produceCount >= 1).length;
        final n = calibrateDays(
          baselineShare: prodDays / signalWindowLen,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'days_hit',
          targetValue: n.toDouble(),
          threshold: minServings,
          severity: ((5.0 - math.min(5, prodDays / 2)) / 5.0).clamp(0.1, 0.60),
          familiarity: prodDays > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '${minServings.round()}'},
        );

      case 'weigh_in':
        final w14 = snapshot.weightTrend.weighInCount14d;
        final n = calibrateDays(
          baselineShare: w14 / 14.0,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'days_hit',
          targetValue: n.toDouble(),
          threshold: 1.0,
          severity: ((5.0 - snapshot.weightTrend.weighInCount7d) / 5.0).clamp(
            0.15,
            0.60,
          ),
          familiarity: w14 > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '$n'},
        );

      case 'workout_session_20m':
        final minC = (spec.params['minCount'] as num?)?.round() ?? 2;
        final maxC = (spec.params['maxCount'] as num?)?.round() ?? 6;
        final minDur =
            (spec.params['minDurationMin'] as num?)?.toDouble() ?? 20.0;
        final w14 = snapshot.workouts.workoutCount14d;
        final targetW = math
            .min(plannedWorkoutDays, snapshot.workouts.workoutCount7d + 1)
            .clamp(minC, maxC);
        return (
          targetMetric: 'days_hit',
          targetValue: targetW.toDouble(),
          threshold: minDur,
          severity:
              (((plannedWorkoutDays - snapshot.workouts.workoutCount7d) /
                          math.max(1, plannedWorkoutDays)) *
                      0.55)
                  .clamp(0.1, 0.55),
          familiarity: w14 > 0 ? 1.0 : 0.0,
          vars: {'n': '$targetW', 'target': '$targetW'},
        );

      case 'no_late_snack_21h':
        final cutoffHour =
            (spec.params['cutoffHour'] as num?)?.toDouble() ?? 21.0;
        final clearDays = recentSignals
            .where((d) => d.logCount > 0 && d.lateNightSnackCount == 0)
            .length;
        final n = calibrateDays(
          baselineShare: clearDays / signalWindowLen,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'days_hit',
          targetValue: n.toDouble(),
          threshold: cutoffHour,
          severity: (snapshot.nutrition7d.lateNightSnackDays / 7.0).clamp(
            0.15,
            1.0,
          ),
          familiarity: 1.0,
          vars: {'n': '$n', 'target': '$n'},
        );

      case 'waist_measurement':
        final fixedCount =
            (spec.params['fixedCount'] as num?)?.toDouble() ?? 1.0;
        final daysSince =
            snapshot.anthropometrics.daysSinceLastMeasurement ?? 30;
        return (
          targetMetric: 'measurements_hit',
          targetValue: fixedCount,
          threshold: 1.0,
          severity: (daysSince / 60.0).clamp(0.2, 0.48),
          familiarity: 0.5,
          vars: {
            'n': '${fixedCount.round()}',
            'target': '${fixedCount.round()}',
          },
        );

      case 'calorie_window_7pct':
        final tolPct = (spec.params['tolerancePct'] as num?)?.toDouble() ?? 7.0;
        final lo = 1.0 - (tolPct / 100.0);
        final hi = 1.0 + (tolPct / 100.0);
        final hitDays = recentSignals
            .where(
              (d) =>
                  d.isComplete &&
                  d.calories >= safeKcalTarget * lo &&
                  d.calories <= safeKcalTarget * hi,
            )
            .length;
        final n = calibrateDays(
          baselineShare: hitDays / signalWindowLen,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'calorie_window_7pct',
          targetValue: n.toDouble(),
          threshold: tolPct,
          severity: (1.0 - (hitDays / signalWindowLen)).clamp(0.15, 0.65),
          familiarity: hitDays > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '${safeKcalTarget.round()}'},
        );

      case 'complete_day':
        final comp14 = snapshot.nutrition14d.completeDays;
        final n = calibrateDays(
          baselineShare: comp14 / 14.0,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'complete_day',
          targetValue: n.toDouble(),
          threshold: 1.0,
          severity: (1.0 - (snapshot.nutrition7d.completeDays / 7.0)).clamp(
            0.15,
            0.95,
          ),
          familiarity: comp14 > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '$n'},
        );

      case 'consecutive_logged_days':
        final n = calibrateDays(
          baselineShare: snapshot.nutrition14d.loggedDays / 14.0,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'consecutive_logged_days',
          targetValue: n.toDouble(),
          threshold: 1.0,
          severity: (1.0 - (loggedDays / 7.0)).clamp(0.1, 0.9),
          familiarity: loggedDays > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '$n'},
        );

      case 'meals_20g_protein':
        final mealsPerDay = (spec.params['mealsPerDay'] as num?)?.round() ?? 3;
        final gramsPerMeal =
            (spec.params['gramsPerMeal'] as num?)?.toDouble() ?? 20.0;
        final hitDays = recentSignals
            .where((d) => d.mealsWith20gProtein >= mealsPerDay)
            .length;
        final n = calibrateDays(
          baselineShare: hitDays / signalWindowLen,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'meals_20g_protein',
          targetValue: n.toDouble(),
          threshold: gramsPerMeal,
          severity: (1.0 - (hitDays / signalWindowLen)).clamp(0.1, 0.60),
          familiarity: hitDays > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '${gramsPerMeal.round()}'},
        );

      case 'protein_before_11h':
        final gramsThreshold =
            (spec.params['gramsThreshold'] as num?)?.toDouble() ?? 25.0;
        final hitDays = recentSignals
            .where((d) => d.proteinBefore11G >= gramsThreshold)
            .length;
        final n = calibrateDays(
          baselineShare: hitDays / signalWindowLen,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'protein_before_11h',
          targetValue: n.toDouble(),
          threshold: gramsThreshold,
          severity: (1.0 - (hitDays / signalWindowLen)).clamp(0.1, 0.60),
          familiarity: hitDays > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '${gramsThreshold.round()}'},
        );

      case 'distinct_vegetables':
      case 'distinct_fruits':
        final defC = (spec.params['defaultCount'] as num?)?.round() ?? 4;
        final minC = (spec.params['minCount'] as num?)?.round() ?? 2;
        final maxC = (spec.params['maxCount'] as num?)?.round() ?? 7;
        final count = (defC + staircase).clamp(minC, maxC);
        final sev = spec.metric == 'distinct_vegetables' ? 0.45 : 0.40;
        return (
          targetMetric: spec.metric,
          targetValue: count.toDouble(),
          threshold: count.toDouble(),
          severity: sev,
          familiarity: 0.5,
          vars: {'n': '$count', 'target': '$count'},
        );

      case 'meals_6g_fiber':
        final mealsPerDay = (spec.params['mealsPerDay'] as num?)?.round() ?? 3;
        final gramsPerMeal =
            (spec.params['gramsPerMeal'] as num?)?.toDouble() ?? 6.0;
        final hitDays = recentSignals
            .where((d) => d.mealsWith6gFiber >= mealsPerDay)
            .length;
        final n = calibrateDays(
          baselineShare: hitDays / signalWindowLen,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'meals_6g_fiber',
          targetValue: n.toDouble(),
          threshold: gramsPerMeal,
          severity: ((25.0 - avgF) / 25.0).clamp(0.1, 0.60),
          familiarity: hitDays > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '${gramsPerMeal.round()}'},
        );

      case 'homestyle_oil_day':
        final hitDays = recentSignals
            .where((d) => d.hasOnlyLowOrStandardOil)
            .length;
        final n = calibrateDays(
          baselineShare: hitDays / signalWindowLen,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'homestyle_oil_day',
          targetValue: n.toDouble(),
          threshold: 1.0,
          severity: (1.0 - (hitDays / signalWindowLen)).clamp(0.15, 0.8),
          familiarity: hitDays > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '$n'},
        );

      case 'weekend_within_10pct':
        final fixedDays = (spec.params['fixedDays'] as num?)?.toDouble() ?? 3.0;
        final tolPct =
            (spec.params['tolerancePct'] as num?)?.toDouble() ?? 10.0;
        final overshoot = snapshot.nutrition7d.weekendOvershootPct ?? 15.0;
        return (
          targetMetric: 'weekend_within_10pct',
          targetValue: fixedDays,
          threshold: tolPct,
          severity: (overshoot / 40.0).clamp(0.25, 0.95),
          familiarity: 0.5,
          vars: {'n': '${fixedDays.round()}', 'target': '${tolPct.round()}'},
        );

      case 'daily_steps':
        final maxSteps = (spec.params['maxSteps'] as num?)?.round() ?? 10000;
        final avg21 = snapshot.steps.avgSteps21d ?? 6500.0;
        final stepTarget = (((avg21 * 1.12) / 500.0).round() * 500).clamp(
          4000,
          maxSteps,
        );
        final hitDays = recentSignals
            .where((d) => (d.steps ?? 0) >= stepTarget)
            .length;
        final n = calibrateDays(
          baselineShare: hitDays / signalWindowLen,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'daily_steps',
          targetValue: n.toDouble(),
          threshold: stepTarget.toDouble(),
          severity: ((10000.0 - avg21) / 10000.0).clamp(0.15, 0.85),
          familiarity: 1.0,
          vars: {'n': '$n', 'steps': '$stepTarget', 'target': '$stepTarget'},
        );

      case 'distinct_workout_days':
        final minC = (spec.params['minCount'] as num?)?.round() ?? 2;
        final maxC = (spec.params['maxCount'] as num?)?.round() ?? 6;
        final wDays = snapshot.workouts.distinctWorkoutDays7d;
        final n = (wDays + 1 + staircase).clamp(minC, maxC);
        return (
          targetMetric: 'distinct_workout_days',
          targetValue: n.toDouble(),
          threshold: 1.0,
          severity: ((4.0 - wDays) / 4.0 * 0.50).clamp(0.1, 0.50),
          familiarity: wDays > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '$n'},
        );

      case 'dinner_protein_30g':
        final threshold =
            (spec.params['threshold'] as num?)?.toDouble() ?? 30.0;
        final n = calibrateDays(
          baselineShare: 0.4,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'dinner_protein_30g',
          targetValue: n.toDouble(),
          threshold: threshold,
          severity: ((1.0 - (avgP / safeProteinTarget)) * 0.80).clamp(
            0.2,
            0.85,
          ),
          familiarity: avgP > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '${threshold.round()}'},
        );

      case 'balanced_dinner_40pct':
        final maxPct = (spec.params['maxPct'] as num?)?.toDouble() ?? 40.0;
        final n = calibrateDays(
          baselineShare: 0.4,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'balanced_dinner_40pct',
          targetValue: n.toDouble(),
          threshold: maxPct,
          severity: 0.45,
          familiarity: loggedDays > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '${maxPct.round()}'},
        );

      case 'balanced_breakfast_meal':
        final minProteinG =
            (spec.params['minProteinG'] as num?)?.toDouble() ?? 20.0;
        final n = calibrateDays(
          baselineShare: 0.4,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'balanced_breakfast_meal',
          targetValue: n.toDouble(),
          threshold: minProteinG,
          severity: 0.50,
          familiarity: loggedDays > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '${minProteinG.round()}'},
        );

      case 'zero_sugary_drinks':
        final n = calibrateDays(
          baselineShare: 0.5,
          minDays: minDays,
          maxDays: maxDays,
        );
        return (
          targetMetric: 'zero_sugary_drinks',
          targetValue: n.toDouble(),
          threshold: 1.0,
          severity: 0.42,
          familiarity: loggedDays > 0 ? 1.0 : 0.0,
          vars: {'n': '$n', 'target': '$n'},
        );

      case 'full_body_measurement':
        final fixedCount =
            (spec.params['fixedCount'] as num?)?.toDouble() ?? 1.0;
        final circCount =
            (spec.params['circumferenceCount'] as num?)?.toDouble() ?? 6.0;
        final daysSince = snapshot.anthropometrics.daysSinceFullScan ?? 35;
        return (
          targetMetric: 'full_body_measurement',
          targetValue: fixedCount,
          threshold: circCount,
          severity: (daysSince / 90.0).clamp(0.2, 0.45),
          familiarity: 0.5,
          vars: {
            'n': '${fixedCount.round()}',
            'target': '${circCount.round()}',
          },
        );

      default:
        return _calibrateGenericHabit(
          spec: spec,
          loggedDays: loggedDays,
          staircase: staircase,
          isFirstWeek: isFirstWeek,
        );
    }
  }

  /// Calibrates a wildcard [ChallengeTemplateSpec] from snapshot telemetry and
  /// `spec.params`.
  static WildcardCalibrationResult calibrateWildcard({
    required ChallengeTemplateSpec spec,
    required AllDataWeeklySnapshot snapshot,
    required double safeProteinTarget,
    required double safeKcalTarget,
  }) {
    final extraPayload = Map<String, Object?>.from(spec.params);
    final vars = <String, String>{};
    final targetValue = (spec.params['targetValue'] as num?)?.toDouble() ?? 1.0;

    switch (spec.metric) {
      case 'precision_day':
        extraPayload['kcalTarget'] = safeKcalTarget.roundToDouble();
        extraPayload['proteinTargetG'] = safeProteinTarget.roundToDouble();
        break;
      case 'protein_125pct_day':
        final mult = (spec.params['multiplier'] as num?)?.toDouble() ?? 1.25;
        final surgeG = (safeProteinTarget * mult).round();
        extraPayload['proteinTargetG'] = surgeG;
        vars['target'] = '$surgeG';
        break;
      case 'protein_morning_early_night':
        extraPayload['morningProteinG'] =
            (spec.params['morningProteinG'] as num?)?.toDouble() ?? 25.0;
        extraPayload['cutoffHour'] =
            (spec.params['cutoffHour'] as num?)?.toInt() ?? 21;
        break;
      case 'three_logged_meals_day':
        extraPayload['minProteinPerMealG'] =
            (spec.params['minProteinPerMealG'] as num?)?.toDouble() ?? 15.0;
        break;
      case 'step_burst_day':
        final bestSteps = snapshot.steps.maxSteps7d ?? 8500;
        final maxSteps = (spec.params['maxSteps'] as num?)?.round() ?? 12000;
        final burstTarget = math.min(
          maxSteps,
          ((bestSteps * 1.10) / 500).round() * 500,
        );
        extraPayload['stepsTarget'] = burstTarget;
        vars['steps'] = '$burstTarget';
        vars['target'] = '$burstTarget';
        break;
      case 'workout_carb_refuel_day':
        final mult =
            (spec.params['kcalMultiplier'] as num?)?.toDouble() ?? 1.15;
        final refuelKcal = (safeKcalTarget * mult).round();
        extraPayload['kcalTarget'] = refuelKcal;
        vars['kcalTarget'] = '$refuelKcal';
        vars['target'] = '$refuelKcal';
        break;
      case 'protein_first_feast_day':
        final firstG =
            (spec.params['firstMealProteinG'] as num?)?.round() ?? 30;
        final mult =
            (spec.params['dailyMultiplier'] as num?)?.toDouble() ?? 1.25;
        final surgeG = (safeProteinTarget * mult).round();
        extraPayload['firstMealProteinG'] = firstG;
        extraPayload['proteinTargetG'] = surgeG;
        vars['firstMealProteinG'] = '$firstG';
        vars['target'] = '$surgeG';
        break;
      default:
        break;
    }

    return (targetValue: targetValue, extraPayload: extraPayload, vars: vars);
  }

  static HabitCalibrationResult _calibrateGenericHabit({
    required ChallengeTemplateSpec spec,
    required int loggedDays,
    required int staircase,
    required bool isFirstWeek,
  }) {
    final baseSeverity =
        (spec.params['defaultSeverity'] as num?)?.toDouble() ??
        (1.0 - (loggedDays / 7.0)).clamp(0.30, 0.75);
    final familiarity = loggedDays > 0 ? 1.0 : 0.0;

    switch (spec.ruleKind) {
      case ChallengeRuleKind.daysHit:
        final fixed = (spec.params['fixedDays'] as num?)?.round();
        final minD = (spec.params['minDays'] as num?)?.round() ?? 3;
        final maxD = (spec.params['maxDays'] as num?)?.round() ?? 6;
        final defD = (spec.params['defaultDays'] as num?)?.round() ?? 4;
        final n =
            fixed ??
            (isFirstWeek
                ? math.min(4, defD)
                : (defD + staircase).clamp(minD, maxD));
        final thresh = (spec.params['threshold'] as num?)?.toDouble() ?? 1.0;
        return (
          targetMetric: spec.metric,
          targetValue: n.toDouble(),
          threshold: thresh,
          severity: baseSeverity,
          familiarity: familiarity,
          vars: {
            'n': '$n',
            'target': (spec.params['target'] ?? thresh.round()).toString(),
          },
        );

      case ChallengeRuleKind.distinctCount:
      case ChallengeRuleKind.eventCount:
        final fixed = (spec.params['fixedCount'] as num?)?.round();
        final minC =
            (spec.params['minCount'] as num?)?.round() ??
            (spec.params['minDays'] as num?)?.round() ??
            2;
        final maxC =
            (spec.params['maxCount'] as num?)?.round() ??
            (spec.params['maxDays'] as num?)?.round() ??
            6;
        final defC =
            (spec.params['defaultCount'] as num?)?.round() ??
            (spec.params['defaultDays'] as num?)?.round() ??
            3;
        final c = fixed ?? (defC + staircase).clamp(minC, maxC);
        final thresh =
            (spec.params['threshold'] as num?)?.toDouble() ?? c.toDouble();
        return (
          targetMetric: spec.metric,
          targetValue: c.toDouble(),
          threshold: thresh,
          severity: baseSeverity,
          familiarity: familiarity,
          vars: {'n': '$c', 'target': '$c'},
        );

      case ChallengeRuleKind.weeklyTotal:
        final target =
            (spec.params['target'] as num?)?.toDouble() ??
            (spec.params['minWeeklyG'] as num?)?.toDouble() ??
            100.0;
        return (
          targetMetric: spec.metric,
          targetValue: target,
          threshold: target,
          severity: baseSeverity,
          familiarity: familiarity,
          vars: {
            'total': '${target.round()}',
            'target': '${target.round()}',
            'n': '${target.round()}',
          },
        );

      case ChallengeRuleKind.singleDay:
        final thresh = (spec.params['threshold'] as num?)?.toDouble() ?? 1.0;
        return (
          targetMetric: spec.metric,
          targetValue: 1.0,
          threshold: thresh,
          severity: baseSeverity,
          familiarity: familiarity,
          vars: {'n': '1', 'target': '${thresh.round()}'},
        );
    }
  }
}
