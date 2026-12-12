import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:sique/domain/algorithms/macro_allocation_service.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';

/// Builds 7-day weekly macro programs with weekly energy conservation and
/// handles mid-week calorie rebalancing.
class WeeklyProgramBuilder {
  const WeeklyProgramBuilder._();

  static const List<String> _dayNames = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  /// Builds a complete 7-day [WeeklyMacroProgram] preserving the weekly energy budget.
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
        MacroAllocationService.calculateDailyAverageCalories(
          profile: profile,
          expenditureKcal: expenditureKcal,
          previousAvgCalories: previousAvgCalories,
          applyReverseRamp: applyReverseRamp,
        );

    final totalWeeklyBudget = dailyAvgCalories * 7.0;
    final List<DayMacroTarget> days = [];
    final Map<int, double> dayCaloriesMap = {};

    switch (allocationType) {
      case DayAllocationType.even:
        for (int day = 1; day <= 7; day++) {
          dayCaloriesMap[day] = dailyAvgCalories;
        }

      case DayAllocationType.shiftedWorkout:
        final numWorkoutDays = validWorkoutDays.length;
        if (numWorkoutDays == 0 || numWorkoutDays == 7) {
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

          double assignedSum = 0.0;
          for (int day = 1; day <= 7; day++) {
            final isWorkout = validWorkoutDays.contains(day);
            final cals = isWorkout ? workoutCals : restCals;
            dayCaloriesMap[day] = cals;
            assignedSum += cals;
          }

          MacroAllocationService.conserveWeeklyBudget(
            dayCaloriesMap: dayCaloriesMap,
            totalWeeklyBudget: totalWeeklyBudget,
            assignedSum: assignedSum,
            calorieFloor: profile.calorieFloor,
            fallbackDailyCalories: dailyAvgCalories,
          );
        }

      case DayAllocationType.weekendShift:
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

        MacroAllocationService.conserveWeeklyBudget(
          dayCaloriesMap: dayCaloriesMap,
          totalWeeklyBudget: totalWeeklyBudget,
          assignedSum: assignedWeekendSum,
          calorieFloor: profile.calorieFloor,
          fallbackDailyCalories: dailyAvgCalories,
        );

      case DayAllocationType.custom:
        for (int day = 1; day <= 7; day++) {
          dayCaloriesMap[day] =
              math.max(profile.calorieFloor, dailyAvgCalories);
        }
    }

    final isManualCustom = profile.programMode == ProgramMode.manual &&
        profile.customProteinGrams != null &&
        profile.customCarbsGrams != null &&
        profile.customFatGrams != null;

    for (int day = 1; day <= 7; day++) {
      final isWorkout = validWorkoutDays.contains(day);
      final MacroTarget macros;
      if (isManualCustom) {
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
        macros = MacroAllocationService.computeDayMacros(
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
}
