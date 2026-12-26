import 'dart:math' as math;

import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';

/// Single source of truth for daily calorie targets, macronutrient allocation,
/// fallback targets, and weekly floor-conserving calorie redistribution.
class MacroAllocationService {
  const MacroAllocationService._();

  static const double ketoCarbCapGrams = 35.0;
  static const double lowCarbCapGrams = 120.0;

  /// Calculates baseline daily average calories for a user profile and Bayesian expenditure.
  /// Honors Manual custom calories (clamped to physiological [calorieFloor]),
  /// active Diet Breaks (1.0x TDEE maintenance), and Reverse Diet weekly ramp pacing.
  static double calculateDailyAverageCalories({
    required UserProfile profile,
    required double expenditureKcal,
    double? previousAvgCalories,
    bool applyReverseRamp = true,
  }) {
    final safeFloor = profile.calorieFloor.isFinite
        ? profile.calorieFloor.clamp(800.0, 6500.0)
        : 1200.0;
    if (profile.customCalories != null && profile.customCalories!.isFinite) {
      return profile.customCalories!.clamp(safeFloor, 10000.0).roundToDouble();
    }
    final safeExp = expenditureKcal.isFinite && expenditureKcal > 0
        ? expenditureKcal
        : 2000.0;

    if (profile.isInDietBreak) {
      return safeExp.clamp(safeFloor, 6500.0).roundToDouble();
    }

    if (profile.reverseDietPacing != 'none' &&
        previousAvgCalories != null &&
        previousAvgCalories > 0) {
      if (previousAvgCalories >= safeExp) {
        return safeExp.clamp(safeFloor, 6500.0).roundToDouble();
      }
      if (!applyReverseRamp) {
        final upper = math.max(safeFloor, safeExp);
        return previousAvgCalories.clamp(safeFloor, upper).roundToDouble();
      }
      final rampPct = switch (profile.reverseDietPacing) {
        'conservative' => 0.025,
        'moderate' => 0.05,
        'aggressive' => 0.08,
        _ => 0.0,
      };
      if (rampPct > 0) {
        final ramped = math.min(safeExp, previousAvgCalories * (1.0 + rampPct));
        return ramped.clamp(safeFloor, 6500.0).roundToDouble();
      }
    }

    final double dailyEnergyDeltaKcal = switch (profile.goalType) {
      GoalType.fatLoss =>
        -(profile.currentWeightKg *
            (profile.weeklyRateOfChangePct.abs() / 100.0) *
            1100.0),
      GoalType.maintenance => 0.0,
      GoalType.muscleGain =>
        (profile.currentWeightKg *
            (profile.weeklyRateOfChangePct.abs() / 100.0) *
            1100.0),
    };

    final rawTarget = safeExp + dailyEnergyDeltaKcal;
    return rawTarget.clamp(safeFloor, 6500.0).roundToDouble();
  }

  /// Calculates daily macronutrients based on caloric budget, body mass, and program style.
  /// When [carbShareOverride] is provided (e.g. Collaborative mode slider in `[0.2, 0.85]`),
  /// distributes non-protein calories smoothly by that carb-to-fat ratio.
  static MacroTarget computeDayMacros({
    required double calories,
    required double weightKg,
    required MacroProgramStyle style,
    required ProteinPreference proteinPref,
    double? carbShareOverride,
  }) {
    double proteinGrams;
    double fatGrams;
    double carbsGrams = 0.0;

    // Physiological floors
    final double minProteinGrams = math.max(30.0, weightKg * 1.0);
    final double minFatGrams = math.max(20.0, weightKg * 0.4);
    final double minCarbsGrams = switch (style) {
      MacroProgramStyle.keto => 20.0,
      MacroProgramStyle.lowCarb => 30.0,
      _ => math.max(20.0, (calories * 0.10) / 4.0),
    };

    if (carbShareOverride != null) {
      proteinGrams = (proteinPref.gramsPerKg * weightKg).roundToDouble();
      final remainingCals = math.max(0.0, calories - (proteinGrams * 4.0));
      final share = carbShareOverride.clamp(0.15, 0.85);
      carbsGrams = math.max(
        minCarbsGrams,
        ((remainingCals * share) / 4.0).roundToDouble(),
      );
      fatGrams = math.max(
        minFatGrams,
        ((remainingCals * (1.0 - share)) / 9.0).roundToDouble(),
      );
    } else {
      switch (style) {
        case MacroProgramStyle.balanced:
          proteinGrams = (proteinPref.gramsPerKg * weightKg).roundToDouble();
          fatGrams = ((calories * 0.28) / 9.0).roundToDouble();
        case MacroProgramStyle.lowFat:
          proteinGrams = (proteinPref.gramsPerKg * weightKg).roundToDouble();
          fatGrams = ((calories * 0.18) / 9.0).roundToDouble();
        case MacroProgramStyle.lowCarb:
          proteinGrams = (proteinPref.gramsPerKg * weightKg).roundToDouble();
          carbsGrams = ((calories * 0.20) / 4.0)
              .clamp(40.0, lowCarbCapGrams)
              .roundToDouble();
          final remForFat =
              calories - (proteinGrams * 4.0) - (carbsGrams * 4.0);
          fatGrams = (remForFat / 9.0).roundToDouble();
        case MacroProgramStyle.keto:
          proteinGrams = (proteinPref.gramsPerKg * weightKg).roundToDouble();
          carbsGrams = (calories * 0.05 / 4.0)
              .clamp(20.0, ketoCarbCapGrams)
              .roundToDouble();
          final remForFat =
              calories - (proteinGrams * 4.0) - (carbsGrams * 4.0);
          fatGrams = (remForFat / 9.0).roundToDouble();
        case MacroProgramStyle.highProtein:
          final elevatedFactor = (proteinPref.gramsPerKg * 1.25).clamp(
            2.4,
            2.8,
          );
          proteinGrams = (elevatedFactor * weightKg).roundToDouble();
          fatGrams = ((calories * 0.25) / 9.0).roundToDouble();
      }
    }

    if (carbShareOverride == null &&
        (style == MacroProgramStyle.keto ||
            style == MacroProgramStyle.lowCarb)) {
      final carbCap = style == MacroProgramStyle.keto
          ? ketoCarbCapGrams
          : lowCarbCapGrams;
      carbsGrams = carbsGrams.clamp(0.0, carbCap);
      final minProteinCals = minProteinGrams * 4.0;
      final minFatCals = minFatGrams * 9.0;
      final availableForProteinFat = math.max(
        0.0,
        calories - (carbsGrams * 4.0),
      );
      if (availableForProteinFat < (minProteinCals + minFatCals)) {
        final floorCals = minProteinCals + minFatCals;
        final scale = floorCals > 0
            ? (availableForProteinFat / floorCals).clamp(0.3, 1.0)
            : 1.0;
        proteinGrams = math.max(
          30.0,
          (minProteinGrams * scale).roundToDouble(),
        );
        fatGrams = math.max(20.0, (minFatGrams * scale).roundToDouble());
      } else {
        final maxAvailableForProtein = availableForProteinFat - minFatCals;
        if (proteinGrams * 4.0 > maxAvailableForProtein) {
          proteinGrams = math.max(
            minProteinGrams,
            (maxAvailableForProtein / 4.0).roundToDouble(),
          );
        }
        final remForFat = calories - (proteinGrams * 4.0) - (carbsGrams * 4.0);
        fatGrams = math.max(minFatGrams, (remForFat / 9.0).roundToDouble());
      }
      final remForCarbs = calories - (proteinGrams * 4.0) - (fatGrams * 9.0);
      carbsGrams = math
          .max(0.0, (remForCarbs / 4.0).roundToDouble())
          .clamp(0.0, carbCap);
    } else {
      final maxAvailableForProteinFat = calories - (minCarbsGrams * 4.0);
      final currentProteinFatCals = (proteinGrams * 4.0) + (fatGrams * 9.0);

      if (currentProteinFatCals > maxAvailableForProteinFat) {
        final minProteinCals = minProteinGrams * 4.0;
        final minFatCals = minFatGrams * 9.0;
        final baseFloorCals = minProteinCals + minFatCals;

        if (maxAvailableForProteinFat <= baseFloorCals) {
          final scale = (maxAvailableForProteinFat / baseFloorCals).clamp(
            0.4,
            1.0,
          );
          proteinGrams = math.max(
            30.0,
            (minProteinGrams * scale).roundToDouble(),
          );
          fatGrams = math.max(20.0, (minFatGrams * scale).roundToDouble());
        } else {
          final excess = currentProteinFatCals - baseFloorCals;
          final allowedSurplus = maxAvailableForProteinFat - baseFloorCals;
          final scale = (allowedSurplus / excess).clamp(0.0, 1.0);
          proteinGrams =
              (minProteinGrams + (proteinGrams - minProteinGrams) * scale)
                  .roundToDouble();
          fatGrams = (minFatGrams + (fatGrams - minFatGrams) * scale)
              .roundToDouble();
        }
      }

      final remForCarbs = calories - (proteinGrams * 4.0) - (fatGrams * 9.0);
      carbsGrams = math.max(0.0, (remForCarbs / 4.0).roundToDouble());
    }

    final targetCals = calories.roundToDouble();
    var p = proteinGrams.clamp(30.0, 1000.0).roundToDouble();
    var f = fatGrams.clamp(20.0, 1000.0).roundToDouble();
    var c = carbsGrams.clamp(0.0, 2000.0).roundToDouble();

    // Bounded exact residual minimization so |4P + 9F + 4C - calories| is minimized
    // without oscillating when keto hits the carb cap.
    final maxCarb = style == MacroProgramStyle.keto
        ? ketoCarbCapGrams
        : (style == MacroProgramStyle.lowCarb && carbShareOverride == null
              ? lowCarbCapGrams
              : 2000.0);
    double evalErr(double pp, double ff, double cc) =>
        (targetCals - ((pp * 4.0) + (ff * 9.0) + (cc * 4.0))).abs();

    var residual = targetCals - ((p * 4.0) + (f * 9.0) + (c * 4.0));
    if (residual.abs() > 2.0) {
      final carbAdjustment = (residual / 4.0).roundToDouble();
      final nextC = c + carbAdjustment;
      if (nextC >= 0.0 && nextC <= maxCarb) {
        c = nextC;
      } else {
        c = nextC.clamp(0.0, maxCarb);
        residual = targetCals - ((p * 4.0) + (f * 9.0) + (c * 4.0));
        final fatAdjustment = (residual / 9.0).roundToDouble();
        f = math.max(20.0, f + fatAdjustment);
      }
    }

    var bestP = p;
    var bestF = f;
    var bestC = c;
    var bestErr = evalErr(p, f, c);
    if (bestErr > 2.0) {
      for (final dp in const [0, -1, 1]) {
        for (final df in const [0, -1, 1]) {
          for (final dc in const [0, -1, 1, -2, 2]) {
            final np = (p + dp).clamp(30.0, 1000.0);
            final nf = (f + df).clamp(20.0, 1000.0);
            final nc = (c + dc).clamp(0.0, maxCarb);
            final err = evalErr(np, nf, nc);
            if (err < bestErr) {
              bestErr = err;
              bestP = np;
              bestF = nf;
              bestC = nc;
            }
          }
        }
        if (bestErr <= 2.0) break;
      }
    }
    p = bestP;
    f = bestF;
    c = bestC;

    return MacroTarget(
      calories: targetCals,
      proteinGrams: p,
      carbsGrams: c,
      fatGrams: f,
    );
  }

  /// Canonical fallback [MacroTarget] used when a weekly program has no
  /// materialized day schedule yet.
  static MacroTarget computeFallbackMacros({
    required double calories,
    double weightKg = 70.0,
    MacroProgramStyle style = MacroProgramStyle.balanced,
    ProteinPreference proteinPref = ProteinPreference.high,
  }) {
    final safeCalories = calories.isFinite && calories > 0 ? calories : 2000.0;
    final safeWeight = weightKg.isFinite && weightKg > 0 ? weightKg : 70.0;
    return computeDayMacros(
      calories: safeCalories,
      weightKg: safeWeight,
      style: style,
      proteinPref: proteinPref,
    );
  }

  /// Adjusts Sunday (day 7) so the 7-day calorie sum equals [totalWeeklyBudget],
  /// redistributing any deficit across Saturday..Monday without breaching
  /// [calorieFloor].
  static void conserveWeeklyBudget({
    required Map<int, double> dayCaloriesMap,
    required double totalWeeklyBudget,
    required double assignedSum,
    required double calorieFloor,
    required double fallbackDailyCalories,
  }) {
    final delta = totalWeeklyBudget - assignedSum;
    final sundayTarget = ((dayCaloriesMap[7] ?? fallbackDailyCalories) + delta)
        .roundToDouble();
    if (sundayTarget >= calorieFloor) {
      dayCaloriesMap[7] = sundayTarget;
      return;
    }

    dayCaloriesMap[7] = calorieFloor;
    var remainingDeficit = calorieFloor - sundayTarget;
    for (int day = 6; day >= 1 && remainingDeficit > 0; day--) {
      final current = dayCaloriesMap[day] ?? fallbackDailyCalories;
      final canReduce = current - calorieFloor;
      if (canReduce > 0) {
        final reduction = math.min(canReduce, remainingDeficit);
        dayCaloriesMap[day] = (current - reduction).roundToDouble();
        remainingDeficit -= reduction;
      }
    }
  }
}
