import 'dart:math' as math;
import 'package:clock/clock.dart';
import 'package:meta/meta.dart';
import 'package:sique/domain/algorithms/day_intake_classifier.dart';
import 'package:sique/domain/algorithms/expenditure_kalman_v4.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

/// Lifecycle status of a weekly metabolic calorie adjustment.
enum AdjustmentStatus {
  adjusted,
  clamped,
  deadbandHold,
  silentRecompHold,
}

/// Result payload of flux-damped metabolic adjustments.
@immutable
class DampedAdjustmentResult {
  const DampedAdjustmentResult({
    required this.recommendedCalories,
    required this.appliedDelta,
    required this.rawDelta,
    required this.status,
    required this.reason,
    this.wasClamped = false,
  });

  final double recommendedCalories;
  final double appliedDelta;
  final double rawDelta;
  final AdjustmentStatus status;
  final String reason;
  final bool wasClamped;
}

/// Recommendation payload generated during a coaching check-in.
@immutable
class CheckInRecommendation {
  const CheckInRecommendation({
    required this.isDue,
    required this.daysUntilNextCheckIn,
    required this.currentExpenditureKcal,
    required this.previousAverageCalories,
    required this.recommendedAverageCalories,
    required this.calorieDelta,
    required this.metabolicInsight,
    required this.suggestedProgram,
    this.rawCalorieDelta,
    this.dampedCalorieDelta,
    this.wasClamped = false,
    this.silentRecompDetected = false,
  });

  final bool isDue;
  final int daysUntilNextCheckIn;
  final double currentExpenditureKcal;
  final double previousAverageCalories;
  final double recommendedAverageCalories;
  final double calorieDelta;
  final String metabolicInsight;
  final WeeklyMacroProgram suggestedProgram;
  final double? rawCalorieDelta;
  final double? dampedCalorieDelta;
  final bool wasClamped;
  final bool silentRecompDetected;
}

/// Core reverse-engineered coaching engine for Sique.
/// Implements program styles, day shifting (with weekly energy conservation),
/// and algorithmic weekly metabolic check-in recalculations.
class CoachingEngine {
  const CoachingEngine._();

  static const List<String> _dayNames = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun'
  ];

  /// Calculates baseline daily average calories for a user profile and Bayesian expenditure.
  /// Honors Manual custom calories, active Diet Breaks (1.0x TDEE maintenance),
  /// and Reverse Diet weekly ramp pacing when climbing back toward expenditure.
  static double calculateDailyAverageCalories({
    required UserProfile profile,
    required double expenditureKcal,
    double? previousAvgCalories,
    bool applyReverseRamp = true,
  }) {
    if (profile.customCalories != null && profile.customCalories!.isFinite) {
      return profile.customCalories!.clamp(400.0, 10000.0).roundToDouble();
    }

    if (profile.isInDietBreak) {
      return expenditureKcal
          .clamp(profile.calorieFloor, 6500.0)
          .roundToDouble();
    }

    if (profile.reverseDietPacing != 'none' &&
        previousAvgCalories != null &&
        previousAvgCalories > 0) {
      if (previousAvgCalories >= expenditureKcal) {
        return expenditureKcal
            .clamp(profile.calorieFloor, 6500.0)
            .roundToDouble();
      }
      if (!applyReverseRamp) {
        final upper = math.max(profile.calorieFloor, expenditureKcal);
        return previousAvgCalories
            .clamp(profile.calorieFloor, upper)
            .roundToDouble();
      }
      final rampPct = switch (profile.reverseDietPacing) {
        'conservative' => 0.025,
        'moderate' => 0.05,
        'aggressive' => 0.08,
        _ => 0.0,
      };
      if (rampPct > 0) {
        final ramped = math.min(
          expenditureKcal,
          previousAvgCalories * (1.0 + rampPct),
        );
        return ramped.clamp(profile.calorieFloor, 6500.0).roundToDouble();
      }
    }

    double dailyEnergyDeltaKcal;
    switch (profile.goalType) {
      case GoalType.fatLoss:
        final weeklyKgLoss = profile.currentWeightKg *
            (profile.weeklyRateOfChangePct.abs() / 100.0);
        dailyEnergyDeltaKcal = -(weeklyKgLoss * 1100.0);
        break;
      case GoalType.maintenance:
        dailyEnergyDeltaKcal = 0.0;
        break;
      case GoalType.muscleGain:
        final weeklyKgGain = profile.currentWeightKg *
            (profile.weeklyRateOfChangePct.abs() / 100.0);
        dailyEnergyDeltaKcal = (weeklyKgGain * 1100.0);
        break;
    }

    final rawTarget = expenditureKcal + dailyEnergyDeltaKcal;
    return rawTarget.clamp(profile.calorieFloor, 6500.0).roundToDouble();
  }

  /// Calculates daily macronutrients based on caloric budget, body mass, and program style.
  /// When [carbShareOverride] is provided (e.g. Collaborative mode slider in `[0.2, 0.85]`),
  /// distributes non-protein calories smoothly by that carb-to-fat ratio.
  static MacroTarget computeDayMacros({
    required double calories,
    required double weightKg,
    required MacroProgramStyle style,
    required ProteinPreference proteinPref,
    bool isWorkoutDay = false,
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
          // Protein: standard tier (1.6 - 2.4 g/kg)
          proteinGrams = (proteinPref.gramsPerKg * weightKg).roundToDouble();
          // Fat: ~28% of calories
          final fatCalories = calories * 0.28;
          fatGrams = (fatCalories / 9.0).roundToDouble();
          break;

        case MacroProgramStyle.lowFat:
          proteinGrams = (proteinPref.gramsPerKg * weightKg).roundToDouble();
          // Fat minimized to ~18% of calories
          final fatCalories = calories * 0.18;
          fatGrams = (fatCalories / 9.0).roundToDouble();
          break;

        case MacroProgramStyle.lowCarb:
          proteinGrams = (proteinPref.gramsPerKg * weightKg).roundToDouble();
          // Carbs restricted to 20% of calories or 40-140g
          final carbCals = calories * 0.20;
          carbsGrams = (carbCals / 4.0).clamp(40.0, 140.0).roundToDouble();
          final remForFat =
              calories - (proteinGrams * 4.0) - (carbsGrams * 4.0);
          fatGrams = (remForFat / 9.0).roundToDouble();
          break;

        case MacroProgramStyle.keto:
          proteinGrams = (proteinPref.gramsPerKg * weightKg).roundToDouble();
          // Strict carb ceiling: 25g - 45g net carbs
          carbsGrams =
              (calories * 0.05 / 4.0).clamp(25.0, 45.0).roundToDouble();
          final remForFat =
              calories - (proteinGrams * 4.0) - (carbsGrams * 4.0);
          fatGrams = (remForFat / 9.0).roundToDouble();
          break;

        case MacroProgramStyle.highProtein:
          // Elevated protein: 2.4 - 2.8 g/kg
          final elevatedFactor =
              (proteinPref.gramsPerKg * 1.25).clamp(2.4, 2.8);
          proteinGrams = (elevatedFactor * weightKg).roundToDouble();
          final fatCalories = calories * 0.25;
          fatGrams = (fatCalories / 9.0).roundToDouble();
          break;
      }
    }

    if (carbShareOverride == null &&
        (style == MacroProgramStyle.keto ||
            style == MacroProgramStyle.lowCarb)) {
      final carbCap = style == MacroProgramStyle.keto ? 35.0 : 120.0;
      carbsGrams = carbsGrams.clamp(0.0, carbCap);
      final minProteinCals = minProteinGrams * 4.0;
      final minFatCals = minFatGrams * 9.0;
      final availableForProteinFat =
          math.max(0.0, calories - (carbsGrams * 4.0));
      if (availableForProteinFat < (minProteinCals + minFatCals)) {
        final floorCals = minProteinCals + minFatCals;
        final scale = floorCals > 0
            ? (availableForProteinFat / floorCals).clamp(0.3, 1.0)
            : 1.0;
        proteinGrams =
            math.max(30.0, (minProteinGrams * scale).roundToDouble());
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
          final scale =
              (maxAvailableForProteinFat / baseFloorCals).clamp(0.4, 1.0);
          proteinGrams =
              math.max(30.0, (minProteinGrams * scale).roundToDouble());
          fatGrams = math.max(20.0, (minFatGrams * scale).roundToDouble());
        } else {
          final excess = currentProteinFatCals - baseFloorCals;
          final allowedSurplus = maxAvailableForProteinFat - baseFloorCals;
          final scale = (allowedSurplus / excess).clamp(0.0, 1.0);
          proteinGrams =
              (minProteinGrams + (proteinGrams - minProteinGrams) * scale)
                  .roundToDouble();
          fatGrams =
              (minFatGrams + (fatGrams - minFatGrams) * scale).roundToDouble();
        }
      }

      final remForCarbs = calories - (proteinGrams * 4.0) - (fatGrams * 9.0);
      carbsGrams = math.max(0.0, (remForCarbs / 4.0).roundToDouble());
    }

    final targetCals = calories.roundToDouble();
    var p = proteinGrams.clamp(30.0, 1000.0).roundToDouble();
    var f = fatGrams.clamp(20.0, 1000.0).roundToDouble();
    var c = carbsGrams.clamp(0.0, 2000.0).roundToDouble();

    // Reconcile integer macro targets so that |4P + 9F + 4C - calories| <= 2.0 kcal
    // (while respecting P >= 30, F >= 20, C >= 0).
    // Adjust carbohydrate grams (or fat grams if carbs would be negative)
    // by the residual difference divided by 4 (or 9).
    var residual = targetCals - ((p * 4.0) + (f * 9.0) + (c * 4.0));
    if (residual.abs() > 2.0) {
      final carbAdjustment = (residual / 4.0).roundToDouble();
      if (c + carbAdjustment >= 0.0) {
        c += carbAdjustment;
      } else {
        // Carbs would be negative: clamp carbs to 0 and adjust fat with residual
        c = 0.0;
        residual = targetCals - ((p * 4.0) + (f * 9.0));
        final fatAdjustment = (residual / 9.0).roundToDouble();
        f = math.max(20.0, f + fatAdjustment);
      }
    }

    // Guard pass to ensure |4P + 9F + 4C - calories| <= 2.0 kcal
    int guardIterations = 0;
    while (((p * 4.0) + (f * 9.0) + (c * 4.0) - targetCals).abs() > 2.0 &&
        guardIterations < 20) {
      guardIterations++;
      final diff = targetCals - ((p * 4.0) + (f * 9.0) + (c * 4.0));
      if (diff > 2.0) {
        c += 1.0;
      } else if (diff < -2.0) {
        if (c >= 1.0) {
          c -= 1.0;
        } else if (f > 20.0) {
          f -= 1.0;
        } else if (p > 30.0) {
          p -= 1.0;
        } else {
          break;
        }
      }
    }

    return MacroTarget(
      calories: targetCals,
      proteinGrams: p,
      carbsGrams: c,
      fatGrams: f,
    );
  }

  /// Builds a complete 7-day WeeklyMacroProgram preserving the weekly energy budget.
  static WeeklyMacroProgram buildWeeklyProgram({
    required UserProfile profile,
    required double expenditureKcal,
    required MacroProgramStyle style,
    required DayAllocationType allocationType,
    required Set<int> workoutDays,
    DateTime? programStartDate,
    DateTime? lastCheckInDate,
    int checkInDayOfWeek = 1, // Default Monday
    double? customDailyAverage,
    double? carbShareOverride,
    double? previousAvgCalories,
    bool applyReverseRamp = true,
  }) {
    final validWorkoutDays = workoutDays.where((d) => d >= 1 && d <= 7).toSet();
    final dailyAvgCalories = customDailyAverage ??
        calculateDailyAverageCalories(
          profile: profile,
          expenditureKcal: expenditureKcal,
          previousAvgCalories: previousAvgCalories,
          applyReverseRamp: applyReverseRamp,
        );

    final totalWeeklyBudget = dailyAvgCalories * 7.0;
    final List<DayMacroTarget> days = [];

    // Distribute calories per day based on allocation type
    final Map<int, double> dayCaloriesMap = {};

    switch (allocationType) {
      case DayAllocationType.even:
        for (int day = 1; day <= 7; day++) {
          dayCaloriesMap[day] = dailyAvgCalories;
        }
        break;

      case DayAllocationType.shiftedWorkout:
        final numWorkoutDays = validWorkoutDays.length;
        if (numWorkoutDays == 0 || numWorkoutDays == 7) {
          // If all days or no days are workouts, shift is meaningless -> even
          for (int day = 1; day <= 7; day++) {
            dayCaloriesMap[day] =
                math.max(profile.calorieFloor, dailyAvgCalories);
          }
        } else {
          final numRestDays = 7 - numWorkoutDays;
          final maxRestReduction =
              math.max(0.0, dailyAvgCalories - profile.calorieFloor);
          var workoutBoost = (dailyAvgCalories * 0.09).clamp(150.0, 300.0);
          var totalWorkoutSurplus = workoutBoost * numWorkoutDays;
          var restDayReduction = totalWorkoutSurplus / numRestDays;

          if (restDayReduction > maxRestReduction) {
            restDayReduction = maxRestReduction;
            workoutBoost = numWorkoutDays > 0
                ? (restDayReduction * numRestDays) / numWorkoutDays
                : 0.0;
          }

          final workoutCals = math.max(
            profile.calorieFloor,
            (dailyAvgCalories + workoutBoost).roundToDouble(),
          );
          final restCals = math.max(
            profile.calorieFloor,
            (dailyAvgCalories - restDayReduction).roundToDouble(),
          );

          // Apply and ensure conservation by absorbing rounding in Sunday
          double assignedSum = 0.0;
          for (int day = 1; day <= 7; day++) {
            final isWorkout = validWorkoutDays.contains(day);
            final cals = isWorkout ? workoutCals : restCals;
            dayCaloriesMap[day] = cals;
            assignedSum += cals;
          }

          // Adjust Sunday so sum exactly equals totalWeeklyBudget, strictly respecting floor
          final delta = totalWeeklyBudget - assignedSum;
          final sundayTarget =
              ((dayCaloriesMap[7] ?? dailyAvgCalories) + delta).roundToDouble();
          if (sundayTarget >= profile.calorieFloor) {
            dayCaloriesMap[7] = sundayTarget;
          } else {
            dayCaloriesMap[7] = profile.calorieFloor;
            var remainingDeficit = profile.calorieFloor - sundayTarget;
            // Redistribute remaining deficit across non-floor days (from Sat down to Mon)
            for (int day = 6; day >= 1 && remainingDeficit > 0; day--) {
              final current = dayCaloriesMap[day] ?? dailyAvgCalories;
              final canReduce = current - profile.calorieFloor;
              if (canReduce > 0) {
                final reduction = math.min(canReduce, remainingDeficit);
                dayCaloriesMap[day] = (current - reduction).roundToDouble();
                remainingDeficit -= reduction;
              }
            }
          }
        }
        break;

      case DayAllocationType.weekendShift:
        // Friday (5), Saturday (6), Sunday (7) get +220 kcal
        const weekendDays = {5, 6, 7};
        final maxWeekdayReduction =
            math.max(0.0, dailyAvgCalories - profile.calorieFloor);
        var weekendBoost = 220.0;
        var totalWeekendSurplus = weekendBoost * 3.0; // 660 kcal
        var weekdayReduction = totalWeekendSurplus / 4.0; // 165 kcal

        if (weekdayReduction > maxWeekdayReduction) {
          weekdayReduction = maxWeekdayReduction;
          weekendBoost = (weekdayReduction * 4.0) / 3.0;
        }

        double assignedWeekendSum = 0.0;
        for (int day = 1; day <= 7; day++) {
          if (weekendDays.contains(day)) {
            dayCaloriesMap[day] = math.max(
              profile.calorieFloor,
              (dailyAvgCalories + weekendBoost).roundToDouble(),
            );
          } else {
            dayCaloriesMap[day] = math.max(
              profile.calorieFloor,
              (dailyAvgCalories - weekdayReduction).roundToDouble(),
            );
          }
          assignedWeekendSum += dayCaloriesMap[day]!;
        }

        // Adjust Sunday so sum exactly equals totalWeeklyBudget, strictly respecting floor
        final weekendDelta = totalWeeklyBudget - assignedWeekendSum;
        final sundayWeekendTarget =
            ((dayCaloriesMap[7] ?? dailyAvgCalories) + weekendDelta)
                .roundToDouble();
        if (sundayWeekendTarget >= profile.calorieFloor) {
          dayCaloriesMap[7] = sundayWeekendTarget;
        } else {
          dayCaloriesMap[7] = profile.calorieFloor;
          var remainingDeficit = profile.calorieFloor - sundayWeekendTarget;
          for (int day = 6; day >= 1 && remainingDeficit > 0; day--) {
            final current = dayCaloriesMap[day] ?? dailyAvgCalories;
            final canReduce = current - profile.calorieFloor;
            if (canReduce > 0) {
              final reduction = math.min(canReduce, remainingDeficit);
              dayCaloriesMap[day] = (current - reduction).roundToDouble();
              remainingDeficit -= reduction;
            }
          }
        }
        break;

      case DayAllocationType.custom:
        for (int day = 1; day <= 7; day++) {
          dayCaloriesMap[day] =
              math.max(profile.calorieFloor, dailyAvgCalories);
        }
        break;
    }

    // Build the 7 DayMacroTargets
    final isManualCustom = profile.programMode == ProgramMode.manual &&
        profile.customProteinGrams != null &&
        profile.customCarbsGrams != null &&
        profile.customFatGrams != null;

    for (int day = 1; day <= 7; day++) {
      final isWorkout = validWorkoutDays.contains(day);
      final MacroTarget macros;
      if (isManualCustom) {
        // Honor exact Manual calories and macros uniformly without floor clamping or day-shifting.
        macros = MacroTarget(
          calories: dailyAvgCalories,
          proteinGrams: profile.customProteinGrams!,
          carbsGrams: profile.customCarbsGrams!,
          fatGrams: profile.customFatGrams!,
        );
      } else {
        final rawDayCals = dayCaloriesMap[day] ?? dailyAvgCalories;
        final cals = (profile.programMode == ProgramMode.manual &&
                profile.customCalories != null)
            ? rawDayCals
            : math.max(profile.calorieFloor, rawDayCals);
        macros = computeDayMacros(
          calories: cals,
          weightKg: profile.currentWeightKg,
          style: style,
          proteinPref: profile.proteinPreference,
          isWorkoutDay: isWorkout,
          carbShareOverride: carbShareOverride,
        );
      }

      days.add(DayMacroTarget(
        dayOfWeek: day,
        dayName: _dayNames[day - 1],
        isWorkoutDay: isWorkout,
        calories: macros.calories,
        proteinGrams: macros.proteinGrams,
        carbsGrams: macros.carbsGrams,
        fatGrams: macros.fatGrams,
      ));
    }

    final now = clock.now();
    return WeeklyMacroProgram(
      id: 'prog_${now.millisecondsSinceEpoch}',
      style: style,
      mode: profile.programMode,
      allocationType: allocationType,
      workoutDays: validWorkoutDays,
      dailyAverageCalories: dailyAvgCalories,
      days: days,
      createdAt: programStartDate ?? now,
      lastCheckInDate: lastCheckInDate ?? now,
      checkInDayOfWeek: checkInDayOfWeek,
      carbShareOverride: carbShareOverride,
    );
  }

  /// Computes physiological flux-damped calorie adjustment.
  /// Applies a confidence-weighted attenuation, a 20 kcal cognitive deadband,
  /// asymmetric clamping ([-100 kcal, +150 kcal]), and silent recomposition protection.
  static DampedAdjustmentResult computeDampedAdjustment({
    required double currentAvgCalories,
    required double unconstrainedTargetCalories,
    required double kalmanConfidence,
    required double calorieFloor,
    required bool silentRecompActive,
  }) {
    final rawDelta = unconstrainedTargetCalories - currentAvgCalories;

    // 1. Silent Recomposition Guard Override
    if (silentRecompActive && rawDelta < 0) {
      return DampedAdjustmentResult(
        recommendedCalories: currentAvgCalories,
        appliedDelta: 0.0,
        rawDelta: rawDelta,
        status: AdjustmentStatus.silentRecompHold,
        reason:
            'Waist circumference decreased despite scale weight plateau. Calories held to preserve muscle gain.',
      );
    }

    // 2. Cognitive Deadband Filter (Disregard noise < 20 kcal unless below floor)
    if (rawDelta.abs() < 20.0 && currentAvgCalories >= calorieFloor) {
      return DampedAdjustmentResult(
        recommendedCalories: currentAvgCalories,
        appliedDelta: 0.0,
        rawDelta: rawDelta,
        status: AdjustmentStatus.deadbandHold,
        reason:
            'Your metabolism is tracking steadily within optimal tolerance (delta < 20 kcal). Your current program remains optimal.',
      );
    }

    // 3. Confidence Attenuation Factor: Gamma in [0.5, 1.0]
    final gamma = 0.5 + (0.5 * kalmanConfidence.clamp(0.0, 1.0));
    var scaledDelta = rawDelta * gamma;

    // 4. Asymmetric Physiological Clamping: [-100 kcal, +150 kcal]
    bool wasClamped = false;
    if (scaledDelta < -100.0) {
      scaledDelta = -100.0;
      wasClamped = true;
    } else if (scaledDelta > 150.0) {
      scaledDelta = 150.0;
      wasClamped = true;
    }

    // 5. Physiological Floor Protection
    var finalTarget = (currentAvgCalories + scaledDelta).roundToDouble();
    if (finalTarget < calorieFloor) {
      finalTarget = calorieFloor;
      scaledDelta = calorieFloor - currentAvgCalories;
      wasClamped = true;
    }

    final String reason;
    if (wasClamped) {
      reason = scaledDelta > 0
          ? 'Your dynamic expenditure has risen (+${scaledDelta.round()} kcal/day). Adjustment safety-damped to prevent metabolic whiplash.'
          : 'Your metabolic adaptation suggests an adjustment (${scaledDelta.round()} kcal/day). Adjustment safety-damped to prevent metabolic whiplash.';
    } else if (scaledDelta > 0) {
      reason =
          'Your dynamic expenditure has risen to ${finalTarget.round()} kcal/day (+${scaledDelta.round()} kcal intake recommended).';
    } else {
      reason =
          'Your metabolic adaptation suggests a target adjustment of ${scaledDelta.round()} kcal/day to stay on pace.';
    }

    return DampedAdjustmentResult(
      recommendedCalories: finalTarget,
      appliedDelta: scaledDelta,
      rawDelta: rawDelta,
      status: wasClamped ? AdjustmentStatus.clamped : AdjustmentStatus.adjusted,
      wasClamped: wasClamped,
      reason: reason,
    );
  }

  /// Evaluates weekly check-in status and calculates new metabolic adjustments.
  static CheckInRecommendation evaluateWeeklyCheckIn({
    required WeeklyMacroProgram currentProgram,
    required UserProfile profile,
    required double currentExpenditureKcal,
    required DateTime currentDate,
    double kalmanConfidence = 1.0,
    bool silentRecompActive = false,
  }) {
    if (profile.programMode == ProgramMode.manual) {
      return CheckInRecommendation(
        isDue: false,
        daysUntilNextCheckIn: 7,
        currentExpenditureKcal: currentExpenditureKcal,
        previousAverageCalories: currentProgram.dailyAverageCalories,
        recommendedAverageCalories: currentProgram.dailyAverageCalories,
        calorieDelta: 0.0,
        metabolicInsight:
            'Manual mode active — your custom calorie & macro targets remain locked while expenditure tracks silently.',
        suggestedProgram: currentProgram,
        rawCalorieDelta: 0.0,
        dampedCalorieDelta: 0.0,
      );
    }

    final currentDay =
        DateTime(currentDate.year, currentDate.month, currentDate.day);
    final lastDay = DateTime(
      currentProgram.lastCheckInDate.year,
      currentProgram.lastCheckInDate.month,
      currentProgram.lastCheckInDate.day,
    );
    final daysSinceCheckIn = currentDay.difference(lastDay).inDays;
    final isDue = daysSinceCheckIn >= 7;
    final daysUntilNext = isDue ? 0 : (7 - daysSinceCheckIn).clamp(0, 7);

    // Compute raw unconstrained target from Bayesian expenditure & periodization
    final rawTarget = calculateDailyAverageCalories(
      profile: profile,
      expenditureKcal: currentExpenditureKcal,
      previousAvgCalories: currentProgram.dailyAverageCalories,
    );

    // Apply Confidence-Weighted Flux Damping Operator
    final damped = computeDampedAdjustment(
      currentAvgCalories: currentProgram.dailyAverageCalories,
      unconstrainedTargetCalories: rawTarget,
      kalmanConfidence: kalmanConfidence,
      calorieFloor: profile.calorieFloor,
      silentRecompActive: silentRecompActive,
    );

    final insight = _resolveBaseInsight(profile: profile, damped: damped);

    final suggestedProgram = buildWeeklyProgram(
      profile: profile,
      expenditureKcal: currentExpenditureKcal,
      style: currentProgram.style,
      allocationType: currentProgram.allocationType,
      workoutDays: currentProgram.workoutDays,
      programStartDate: currentProgram.createdAt,
      lastCheckInDate: currentDate,
      checkInDayOfWeek: currentProgram.checkInDayOfWeek,
      customDailyAverage: damped.recommendedCalories,
      carbShareOverride: profile.programMode == ProgramMode.collaborative
          ? currentProgram.carbShareOverride
          : null,
    );

    return CheckInRecommendation(
      isDue: isDue,
      daysUntilNextCheckIn: daysUntilNext,
      currentExpenditureKcal: currentExpenditureKcal,
      previousAverageCalories: currentProgram.dailyAverageCalories,
      recommendedAverageCalories: damped.recommendedCalories,
      calorieDelta: damped.appliedDelta,
      metabolicInsight: insight,
      suggestedProgram: suggestedProgram,
      rawCalorieDelta: damped.rawDelta,
      dampedCalorieDelta: damped.appliedDelta,
      wasClamped: damped.wasClamped,
      silentRecompDetected: silentRecompActive,
    );
  }

  /// Rebalances the remaining days of the current 7-day week when actual intake
  /// deviated from plan (e.g. a high-calorie social dinner), smoothing the deficit
  /// without extreme crash-dieting, losing protein floors, or redistributing
  /// [excludedWildcardSavingsKcal] earned on completed low-calorie wildcard days.
  static WeeklyMacroProgram rebalanceRemainingWeek({
    required WeeklyMacroProgram currentProgram,
    required UserProfile profile,
    required double consumedCaloriesSoFar,
    required int completedDaysCount,
    double excludedWildcardSavingsKcal = 0.0,
  }) {
    final remainingDays = (7 - completedDaysCount).clamp(1, 6);
    final totalWeeklyBudget = currentProgram.dailyAverageCalories * 7.0;
    final adjustedConsumed =
        consumedCaloriesSoFar + math.max(0.0, excludedWildcardSavingsKcal);
    final rawRemainingDaily =
        (totalWeeklyBudget - adjustedConsumed) / remainingDays;
    final upperBound = math.max(
      profile.calorieFloor,
      currentProgram.dailyAverageCalories * 1.30,
    );
    final safeRemainingDaily = rawRemainingDaily.clamp(
      profile.calorieFloor,
      upperBound,
    );
    return buildWeeklyProgram(
      profile: profile,
      expenditureKcal: safeRemainingDaily,
      style: currentProgram.style,
      allocationType: currentProgram.allocationType,
      workoutDays: currentProgram.workoutDays,
      programStartDate: currentProgram.createdAt,
      lastCheckInDate: currentProgram.lastCheckInDate,
      checkInDayOfWeek: currentProgram.checkInDayOfWeek,
      customDailyAverage: safeRemainingDaily,
      carbShareOverride: profile.programMode == ProgramMode.collaborative
          ? currentProgram.carbShareOverride
          : null,
    );
  }

  /// Evaluates a multi-signal weekly check-in (V2) using the 14-day smoothed
  /// weight trend, 14-day goal-start and diet-break/refeed cooldowns, the
  /// `<= 0.5%/wk` rate floor guard, Manual target locking, and frozen
  /// modification branches for pure in-memory chip toggling.
  static CheckInRecommendationV2 evaluateWeeklyCheckInV2({
    required AllDataWeeklySnapshot snapshot,
    required WeeklyMacroProgram currentProgram,
    required ExpenditureState expenditureState,
    required UserProfile profile,
    List<WeeklyChallengeModel> proposedChallenges = const [],
    DateTime? currentDate,
    ExpenditureDriverSummary? driverSummary,
    int? excludedPartialDaysCount,
  }) {
    final evalDate = currentDate ?? snapshot.asOfDate;
    final currentDay = DateTime(evalDate.year, evalDate.month, evalDate.day);
    final programLastCheckIn = currentProgram.lastCheckInDate;
    final cooldownLastCheckIn = snapshot.cooldowns.lastCheckInDate;
    final lastCheckInRaw = (cooldownLastCheckIn != null &&
            cooldownLastCheckIn.isAfter(programLastCheckIn))
        ? cooldownLastCheckIn
        : programLastCheckIn;
    final lastDay = DateTime(
      lastCheckInRaw.year,
      lastCheckInRaw.month,
      lastCheckInRaw.day,
    );
    final daysSinceCheckIn = currentDay.difference(lastDay).inDays;
    final isDue = daysSinceCheckIn >= 7;
    final daysUntilNext = isDue ? 0 : (7 - daysSinceCheckIn).clamp(0, 7);

    final partialExcludedCount = excludedPartialDaysCount ??
        driverSummary?.partialSuspectDaysCount ??
        math.max(
          0,
          snapshot.nutrition7d.loggedDays - snapshot.nutrition7d.completeDays,
        );

    final goalStartDate =
        snapshot.cooldowns.programCreatedAt ?? currentProgram.createdAt;
    final inGoalStartCooldown = snapshot.cooldowns.isIn14dGoalStartCooldown ||
        _isWithin14Days(currentDay, goalStartDate);
    final inDietBreakOrRefeedCooldown =
        snapshot.cooldowns.isIn14dDietBreakOrRefeedCooldown ||
            _isWithin14Days(
              currentDay,
              snapshot.cooldowns.lastDietBreakOrRefeedDate,
            ) ||
            profile.isInDietBreak ||
            profile.reverseDietPacing != 'none';
    final inAny14dCooldown = inGoalStartCooldown || inDietBreakOrRefeedCooldown;

    final challengeSeed = fnv1a32FromParts([
      profile.id,
      snapshot.asOfDateStr,
      currentProgram.id,
      proposedChallenges.map((c) => c.id).join(','),
    ]);
    final frozenProgramId = 'prog_${currentDay.millisecondsSinceEpoch}_'
        '${fnv1a32FromParts([
          profile.id,
          snapshot.asOfDateStr,
          currentProgram.id
        ])}';

    if (profile.programMode == ProgramMode.manual) {
      const manualInsight =
          'Manual mode active — your custom calorie & macro targets remain '
          'locked while expenditure and weekly challenges track on schedule.';
      final signalSummary = _buildSignalSummary(
        snapshot: snapshot,
        expenditureState: expenditureState,
        excludedPartialDaysCount: partialExcludedCount,
        inGoalStartCooldown: inGoalStartCooldown,
        inDietBreakOrRefeedCooldown: inDietBreakOrRefeedCooldown,
        proteinProtectionTriggered: false,
        deficitSoftened: false,
        rateFloorGuardTriggered: false,
      );
      final frozenBaseline = CheckInFrozenBaseline(
        profile: profile,
        currentProgram: currentProgram,
        evaluationDate: evalDate,
        expenditureKcal: expenditureState.expenditureKcal,
        kalmanConfidence: expenditureState.confidence,
        silentRecompActive: snapshot.anthropometrics.silentRecompActive,
        baseRecommendedAverageCalories: currentProgram.dailyAverageCalories,
        baseProteinPreference: profile.proteinPreference,
        baseWeeklyRateOfChangePct: profile.weeklyRateOfChangePct,
        baseAllocationType: currentProgram.allocationType,
        baseWorkoutDays: currentProgram.workoutDays,
        rateFloorGuardTriggered: false,
        baseRawCalorieDelta: 0.0,
        baseDampedCalorieDelta: 0.0,
        baseWasClamped: false,
        frozenProgramId: currentProgram.id,
        baseMetabolicInsight: manualInsight,
      );
      return CheckInRecommendationV2(
        isDue: isDue,
        daysUntilNextCheckIn: daysUntilNext,
        programMode: ProgramMode.manual,
        currentExpenditureKcal: expenditureState.expenditureKcal,
        previousAverageCalories: currentProgram.dailyAverageCalories,
        recommendedAverageCalories: currentProgram.dailyAverageCalories,
        calorieDelta: 0.0,
        rawCalorieDelta: 0.0,
        dampedCalorieDelta: 0.0,
        wasClamped: false,
        silentRecompDetected: snapshot.anthropometrics.silentRecompActive,
        metabolicInsight: manualInsight,
        suggestedProgram: currentProgram,
        suggestedProfile: profile,
        signalSummary: signalSummary,
        proteinProtectionEnabled: false,
        workoutSyncEnabled: false,
        weekendShiftEnabled: false,
        deficitSoftened: false,
        rateFloorGuardTriggered: false,
        excludedPartialDaysCount: partialExcludedCount,
        proposedChallenges: proposedChallenges,
        challengeSeed: challengeSeed,
        frozenBaseline: frozenBaseline,
      );
    }

    final velocity14dPct = snapshot.weightTrend.weeklyTrendVelocity14dPct;
    final lossVelocity14dPct = velocity14dPct != null ? -velocity14dPct : 0.0;
    final isCoached = profile.programMode == ProgramMode.coached;
    final isRapidFatLoss = isCoached &&
        profile.goalType == GoalType.fatLoss &&
        !inAny14dCooldown &&
        lossVelocity14dPct > 1.0;

    final protection = _evaluateProteinAndRateProtection(
      profile: profile,
      currentProgram: currentProgram,
      snapshot: snapshot,
      expenditureKcal: expenditureState.expenditureKcal,
      isCoached: isCoached,
      inAny14dCooldown: inAny14dCooldown,
      isRapidFatLoss: isRapidFatLoss,
      lossVelocity14dPct: lossVelocity14dPct,
    );

    final double baseCalories;
    final double baseRawDelta;
    final double baseDampedDelta;
    final bool baseWasClamped;
    final String baseInsight;
    if (protection.rateFloorGuardTriggered) {
      baseCalories = currentProgram.dailyAverageCalories;
      baseRawDelta = 0.0;
      baseDampedDelta = 0.0;
      baseWasClamped = false;
      baseInsight = protection.disagreementNotice!;
    } else {
      final rawTarget = calculateDailyAverageCalories(
        profile: profile,
        expenditureKcal: expenditureState.expenditureKcal,
        previousAvgCalories: currentProgram.dailyAverageCalories,
      );
      final damped = computeDampedAdjustment(
        currentAvgCalories: currentProgram.dailyAverageCalories,
        unconstrainedTargetCalories: rawTarget,
        kalmanConfidence: expenditureState.confidence,
        calorieFloor: profile.calorieFloor,
        silentRecompActive: snapshot.anthropometrics.silentRecompActive,
      );
      baseCalories = damped.recommendedCalories;
      baseRawDelta = damped.rawDelta;
      baseDampedDelta = damped.appliedDelta;
      baseWasClamped = damped.wasClamped;
      baseInsight = _resolveBaseInsight(profile: profile, damped: damped);
    }

    final activeWeekdays = snapshot.workouts.activeWeekdays7d
        .where((d) => d >= 1 && d <= 7)
        .toSet();
    final shouldOfferWorkoutSync = isCoached &&
        activeWeekdays.isNotEmpty &&
        activeWeekdays.length < 7 &&
        !_sameIntSet(activeWeekdays, currentProgram.workoutDays);
    final syncedWorkoutDays = shouldOfferWorkoutSync ? activeWeekdays : null;

    final overshootPct = snapshot.nutrition7d.weekendOvershootPct;
    final weekendDelta = snapshot.nutrition7d.weekendCalorieDelta;
    final shouldOfferWeekendShift = isCoached &&
        !profile.isInDietBreak &&
        currentProgram.allocationType != DayAllocationType.weekendShift &&
        overshootPct != null &&
        overshootPct >= 12.0 &&
        (weekendDelta == null || weekendDelta >= 150.0);

    final hasProteinOption =
        protection.deficitSoftened || protection.adaptedProteinPref != null;
    final modifications = <CheckInModificationOption>[
      if (hasProteinOption)
        CheckInModificationOption(
          kind: CheckInModificationKind.proteinProtection,
          title: protection.deficitSoftened
              ? 'Protein Protection & Deficit Reduction (-0.25%/wk)'
              : 'Protein Protection',
          description: protection.proteinInsight ??
              'Step protein tier up to preserve lean body mass.',
          isEnabled: true,
          calorieEffectKcal: protection.softenedCalories != null
              ? (protection.softenedCalories! - baseCalories)
              : 0.0,
        ),
      if (shouldOfferWorkoutSync)
        const CheckInModificationOption(
          kind: CheckInModificationKind.workoutSync,
          title: 'Workout-Day Sync',
          description:
              'Align training days with your 7-day logged workout pattern.',
          isEnabled: true,
        ),
      if (shouldOfferWeekendShift)
        const CheckInModificationOption(
          kind: CheckInModificationKind.weekendShift,
          title: 'Weekend Shift',
          description:
              'Allocate +220 kcal Fri-Sun while balancing Mon-Thu within budget.',
          isEnabled: true,
        ),
    ];

    final signalSummary = _buildSignalSummary(
      snapshot: snapshot,
      expenditureState: expenditureState,
      excludedPartialDaysCount: partialExcludedCount,
      inGoalStartCooldown: inGoalStartCooldown,
      inDietBreakOrRefeedCooldown: inDietBreakOrRefeedCooldown,
      proteinProtectionTriggered: hasProteinOption,
      deficitSoftened: protection.deficitSoftened,
      rateFloorGuardTriggered: protection.rateFloorGuardTriggered,
    );

    final frozenBaseline = CheckInFrozenBaseline(
      profile: profile,
      currentProgram: currentProgram,
      evaluationDate: evalDate,
      expenditureKcal: expenditureState.expenditureKcal,
      kalmanConfidence: expenditureState.confidence,
      silentRecompActive: snapshot.anthropometrics.silentRecompActive,
      baseRecommendedAverageCalories: baseCalories,
      softenedRecommendedAverageCalories: protection.softenedCalories,
      baseProteinPreference: profile.proteinPreference,
      adaptedProteinPreference: protection.adaptedProteinPref,
      baseWeeklyRateOfChangePct: profile.weeklyRateOfChangePct,
      softenedWeeklyRateOfChangePct: protection.softenedRatePct,
      baseAllocationType: currentProgram.allocationType,
      baseWorkoutDays: currentProgram.workoutDays,
      syncedWorkoutDays: syncedWorkoutDays,
      rateFloorGuardTriggered: protection.rateFloorGuardTriggered,
      baseRawCalorieDelta: baseRawDelta,
      baseDampedCalorieDelta: baseDampedDelta,
      baseWasClamped: baseWasClamped,
      frozenProgramId: frozenProgramId,
      baseMetabolicInsight: baseInsight,
      proteinProtectionInsight: protection.proteinInsight,
    );

    final seedRecommendation = CheckInRecommendationV2(
      isDue: isDue,
      daysUntilNextCheckIn: daysUntilNext,
      programMode: profile.programMode,
      currentExpenditureKcal: expenditureState.expenditureKcal,
      previousAverageCalories: currentProgram.dailyAverageCalories,
      recommendedAverageCalories: baseCalories,
      calorieDelta: baseDampedDelta,
      rawCalorieDelta: baseRawDelta,
      dampedCalorieDelta: baseDampedDelta,
      wasClamped: baseWasClamped,
      silentRecompDetected: snapshot.anthropometrics.silentRecompActive,
      metabolicInsight: baseInsight,
      suggestedProgram: currentProgram,
      suggestedProfile: profile,
      signalSummary: signalSummary,
      availableModifications: modifications,
      proteinProtectionEnabled: hasProteinOption,
      workoutSyncEnabled: shouldOfferWorkoutSync,
      weekendShiftEnabled: shouldOfferWeekendShift,
      deficitSoftened: protection.deficitSoftened,
      rateFloorGuardTriggered: protection.rateFloorGuardTriggered,
      intakeWeightDisagreementNotice: protection.disagreementNotice,
      excludedPartialDaysCount: partialExcludedCount,
      proposedChallenges: proposedChallenges,
      challengeSeed: challengeSeed,
      frozenBaseline: frozenBaseline,
    );

    return seedRecommendation.withModifications(
      proteinProtectionEnabled: hasProteinOption,
      workoutSyncEnabled: shouldOfferWorkoutSync,
      weekendShiftEnabled: shouldOfferWeekendShift,
    );
  }

  static String _resolveBaseInsight({
    required UserProfile profile,
    required DampedAdjustmentResult damped,
  }) {
    if (profile.isInDietBreak) {
      return 'Diet Break active — maintenance calories '
          '(${damped.recommendedCalories.round()} kcal/day) help restore '
          'hormonal & training recovery.';
    }
    if (profile.reverseDietPacing != 'none' && damped.appliedDelta > 0) {
      return 'Reverse Diet (${profile.reverseDietPacing}) ramping intake by '
          '+${damped.appliedDelta.round()} kcal/day toward estimated expenditure.';
    }
    return damped.reason;
  }

  static bool _isWithin14Days(DateTime currentDay, DateTime? since) {
    if (since == null) return false;
    final sinceDay = DateTime(since.year, since.month, since.day);
    final days = currentDay.difference(sinceDay).inDays;
    return days >= 0 && days < 14;
  }

  static bool _sameIntSet(Set<int> a, Set<int> b) {
    if (a.length != b.length) return false;
    for (final v in a) {
      if (!b.contains(v)) return false;
    }
    return true;
  }

  static ProteinPreference _stepUpProteinPreference(ProteinPreference current) {
    return switch (current) {
      ProteinPreference.moderate => ProteinPreference.high,
      ProteinPreference.high => ProteinPreference.extraHigh,
      ProteinPreference.extraHigh => ProteinPreference.extraHigh,
    };
  }

  static ({
    bool deficitSoftened,
    bool rateFloorGuardTriggered,
    String? disagreementNotice,
    double? softenedRatePct,
    double? softenedCalories,
    ProteinPreference? adaptedProteinPref,
    String? proteinInsight,
  }) _evaluateProteinAndRateProtection({
    required UserProfile profile,
    required WeeklyMacroProgram currentProgram,
    required AllDataWeeklySnapshot snapshot,
    required double expenditureKcal,
    required bool isCoached,
    required bool inAny14dCooldown,
    required bool isRapidFatLoss,
    required double lossVelocity14dPct,
  }) {
    final currentRateAbs = profile.weeklyRateOfChangePct.abs();
    if (isRapidFatLoss) {
      if (currentRateAbs > 0.5) {
        final softenedAbs = math.max(0.25, currentRateAbs - 0.25);
        final softenedRatePct =
            profile.weeklyRateOfChangePct <= 0 ? -softenedAbs : softenedAbs;
        final nextProtein = _stepUpProteinPreference(profile.proteinPreference);
        final softenedProfile = profile.copyWith(
          weeklyRateOfChangePct: softenedRatePct,
          proteinPreference: nextProtein,
        );
        final rawSoftenedCals = calculateDailyAverageCalories(
          profile: softenedProfile,
          expenditureKcal: expenditureKcal,
          previousAvgCalories: currentProgram.dailyAverageCalories,
        );
        final upperBound =
            math.max(profile.calorieFloor, expenditureKcal.roundToDouble());
        final softenedCalories = rawSoftenedCals
            .clamp(profile.calorieFloor, upperBound)
            .roundToDouble();
        final insight = '14-day weight loss '
            '(${lossVelocity14dPct.toStringAsFixed(2)}%/wk) exceeded 1.0%/wk. '
            'Deficit softened by 0.25%/wk to '
            '${softenedAbs.toStringAsFixed(2)}%/wk '
            '(${softenedCalories.round()} kcal/day) with '
            '${nextProtein.displayName} protein protection.';
        return (
          deficitSoftened: true,
          rateFloorGuardTriggered: false,
          disagreementNotice: null,
          softenedRatePct: softenedRatePct,
          softenedCalories: softenedCalories,
          adaptedProteinPref:
              nextProtein != profile.proteinPreference ? nextProtein : null,
          proteinInsight: insight,
        );
      }

      final notice = 'Intake and weight trend disagree: 14-day trend loss '
          '(${lossVelocity14dPct.toStringAsFixed(2)}%/wk) exceeds your '
          '${currentRateAbs.toStringAsFixed(2)}%/wk target. Rate and calories '
          'were left unchanged — verify food log completeness and weigh-in '
          'consistency.';
      final bumpedProtein = profile.proteinPreference.gramsPerKg < 2.0
          ? ProteinPreference.high
          : null;
      return (
        deficitSoftened: false,
        rateFloorGuardTriggered: true,
        disagreementNotice: notice,
        softenedRatePct: null,
        softenedCalories: null,
        adaptedProteinPref: bumpedProtein,
        proteinInsight: bumpedProtein != null ? notice : null,
      );
    }

    if (isCoached && !inAny14dCooldown) {
      final proteinPct = snapshot.nutrition7d.proteinCompliancePct;
      final lowProteinCompliance = snapshot.nutrition7d.loggedDays >= 3 &&
          proteinPct != null &&
          proteinPct < 85.0;
      final bicepsDip = snapshot.anthropometrics.bicepsDeltaCm != null &&
          snapshot.anthropometrics.bicepsDeltaCm! <= -0.3;
      final thighDip = snapshot.anthropometrics.thighDeltaCm != null &&
          snapshot.anthropometrics.thighDeltaCm! <= -0.5;

      if ((lowProteinCompliance || bicepsDip || thighDip) &&
          profile.proteinPreference != ProteinPreference.extraHigh) {
        final nextProtein = _stepUpProteinPreference(profile.proteinPreference);
        final insight = lowProteinCompliance
            ? '7-day protein compliance (${proteinPct.round()}%) was below '
                '85%; stepping protein target to ${nextProtein.displayName}.'
            : 'Limb circumference dip detected; stepping protein target to '
                '${nextProtein.displayName} to protect lean mass.';
        return (
          deficitSoftened: false,
          rateFloorGuardTriggered: false,
          disagreementNotice: null,
          softenedRatePct: null,
          softenedCalories: null,
          adaptedProteinPref: nextProtein,
          proteinInsight: insight,
        );
      }
    }

    return (
      deficitSoftened: false,
      rateFloorGuardTriggered: false,
      disagreementNotice: null,
      softenedRatePct: null,
      softenedCalories: null,
      adaptedProteinPref: null,
      proteinInsight: null,
    );
  }

  static CheckInSignalSummary _buildSignalSummary({
    required AllDataWeeklySnapshot snapshot,
    required ExpenditureState expenditureState,
    required int excludedPartialDaysCount,
    required bool inGoalStartCooldown,
    required bool inDietBreakOrRefeedCooldown,
    required bool proteinProtectionTriggered,
    required bool deficitSoftened,
    required bool rateFloorGuardTriggered,
  }) {
    final drivers = <CheckInDriverSignal>[
      CheckInDriverSignal(
        key: 'expenditure',
        title: 'Estimated Expenditure',
        valueLabel: '${expenditureState.expenditureKcal.round()} kcal',
        detail:
            'Confidence ${(expenditureState.confidence * 100).round()}% from '
            'energy balance.',
        isPositive: expenditureState.confidence >= 0.70,
      ),
      if (snapshot.weightTrend.weeklyTrendVelocity14dPct != null)
        CheckInDriverSignal(
          key: 'trend_14d',
          title: '14-Day Weight Trend',
          valueLabel:
              '${snapshot.weightTrend.weeklyTrendVelocity14dPct!.toStringAsFixed(2)}%/wk',
          detail:
              '${snapshot.weightTrend.weighInCount14d} weigh-ins in trailing 14d.',
          isWarning: snapshot.weightTrend.weeklyTrendVelocity14dPct! < -1.0,
        ),
      if (snapshot.nutrition7d.proteinCompliancePct != null)
        CheckInDriverSignal(
          key: 'protein_compliance',
          title: 'Protein Compliance (7d)',
          valueLabel: '${snapshot.nutrition7d.proteinCompliancePct!.round()}%',
          detail: '${snapshot.nutrition7d.avgProteinG.round()}g/day average.',
          isWarning: snapshot.nutrition7d.proteinCompliancePct! < 85.0,
          isPositive: snapshot.nutrition7d.proteinCompliancePct! >= 95.0,
        ),
      if (excludedPartialDaysCount > 0)
        CheckInDriverSignal(
          key: 'excluded_days',
          title: 'Excluded Partial Days',
          valueLabel: excludedPartialDaysCount == 1
              ? '1 day excluded'
              : '$excludedPartialDaysCount days excluded',
          detail: 'Partial logs masked from TDEE updates.',
          isWarning: true,
        ),
      if (snapshot.workouts.workoutCount7d > 0)
        CheckInDriverSignal(
          key: 'workouts',
          title: 'Training (7d)',
          valueLabel: '${snapshot.workouts.workoutCount7d} sessions',
          detail:
              '${snapshot.workouts.activeKcal7d.round()} active kcal logged.',
          isPositive: true,
        ),
      if (snapshot.steps.avgSteps7d != null)
        CheckInDriverSignal(
          key: 'steps',
          title: 'Daily Steps (7d)',
          valueLabel: '${snapshot.steps.avgSteps7d!.round()} avg',
          detail: snapshot.steps.avgSteps21d != null
              ? '21d baseline ${snapshot.steps.avgSteps21d!.round()} steps/day.'
              : 'Tracking daily NEAT step cadence.',
        ),
    ];

    return CheckInSignalSummary(
      asOfDateStr: snapshot.asOfDateStr,
      expenditureKcal: expenditureState.expenditureKcal,
      expenditureConfidence: expenditureState.confidence,
      trendWeightKg: snapshot.weightTrend.latestTrendWeightKg ??
          expenditureState.trendWeightKg,
      weeklyTrendVelocity14dPct: snapshot.weightTrend.weeklyTrendVelocity14dPct,
      weighInCount7d: snapshot.weightTrend.weighInCount7d,
      weighInCount14d: snapshot.weightTrend.weighInCount14d,
      loggingAdherencePct7d: snapshot.nutrition7d.loggingAdherencePct,
      completeDays7d: snapshot.nutrition7d.completeDays,
      completeDays14d: snapshot.nutrition14d.completeDays,
      excludedPartialDaysCount: excludedPartialDaysCount,
      avgCalories7d: snapshot.nutrition7d.avgCalories,
      avgCalories14d: snapshot.nutrition14d.avgCalories,
      avgProteinG7d: snapshot.nutrition7d.avgProteinG,
      proteinCompliancePct7d: snapshot.nutrition7d.proteinCompliancePct,
      avgFiberG7d: snapshot.nutrition7d.avgFiberG,
      weekendCalorieDelta: snapshot.nutrition7d.weekendCalorieDelta,
      weekendOvershootPct: snapshot.nutrition7d.weekendOvershootPct,
      silentRecompActive: snapshot.anthropometrics.silentRecompActive,
      waistDelta14dCm: snapshot.anthropometrics.waistDelta14dCm,
      bicepsDeltaCm: snapshot.anthropometrics.bicepsDeltaCm,
      thighDeltaCm: snapshot.anthropometrics.thighDeltaCm,
      workoutCount7d: snapshot.workouts.workoutCount7d,
      activeWeekdays7d: snapshot.workouts.activeWeekdays7d,
      workoutLoadDelta7dVs21dKcal:
          snapshot.workouts.workoutLoadDelta7dVs21dKcal,
      avgSteps7d: snapshot.steps.avgSteps7d,
      avgSteps21d: snapshot.steps.avgSteps21d,
      completedFasts7d: snapshot.fastingAndNotes.completedFasts7d,
      noteContextTags14d: snapshot.fastingAndNotes.noteContextTags14d,
      isIn14dGoalStartCooldown: inGoalStartCooldown,
      isIn14dDietBreakOrRefeedCooldown: inDietBreakOrRefeedCooldown,
      proteinProtectionTriggered: proteinProtectionTriggered,
      deficitSoftened: deficitSoftened,
      rateFloorGuardTriggered: rateFloorGuardTriggered,
      drivers: drivers,
    );
  }
}
