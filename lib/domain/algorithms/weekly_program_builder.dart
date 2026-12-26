import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:sique/domain/algorithms/macro_allocation_service.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';

/// Builds 7-day weekly macro programs with weekly energy conservation and
/// handles mid-week calorie rebalancing.
class WeeklyProgramBuilder {
  const WeeklyProgramBuilder._();

  /// Hard physiological ceiling for mid-week rebalanced daily targets.
  static const double maxRebalanceDailyKcal = 6500.0;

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
    final isManual = profile.programMode == ProgramMode.manual;
    final maxAllowedDaily = isManual ? 10000.0 : maxRebalanceDailyKcal;
    final safeFloor = isManual
        ? 400.0
        : (profile.calorieFloor.isFinite
              ? profile.calorieFloor.clamp(800.0, maxRebalanceDailyKcal)
              : 1200.0);
    final minAllowedDaily = safeFloor;
    final dailyAvgCalories =
        (customDailyAverage != null &&
            customDailyAverage.isFinite &&
            customDailyAverage > 0)
        ? customDailyAverage
              .clamp(minAllowedDaily, maxAllowedDaily)
              .roundToDouble()
        : MacroAllocationService.calculateDailyAverageCalories(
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
            dayCaloriesMap[day] = math.max(safeFloor, dailyAvgCalories);
          }
        } else {
          final numRestDays = 7 - numWorkoutDays;
          final maxRestReduction = math.max(0.0, dailyAvgCalories - safeFloor);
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
            safeFloor,
            (dailyAvgCalories + workoutBoost).roundToDouble(),
          );
          final restCals = math.max(
            safeFloor,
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
            calorieFloor: safeFloor,
            fallbackDailyCalories: dailyAvgCalories,
          );
        }

      case DayAllocationType.weekendShift:
        const weekendDays = {5, 6, 7};
        final maxWeekdayReduction = math.max(0.0, dailyAvgCalories - safeFloor);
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
              safeFloor,
              (dailyAvgCalories + weekendBoost).roundToDouble(),
            );
          } else {
            dayCaloriesMap[day] = math.max(
              safeFloor,
              (dailyAvgCalories - weekdayReduction).roundToDouble(),
            );
          }
          assignedWeekendSum += dayCaloriesMap[day]!;
        }

        MacroAllocationService.conserveWeeklyBudget(
          dayCaloriesMap: dayCaloriesMap,
          totalWeeklyBudget: totalWeeklyBudget,
          assignedSum: assignedWeekendSum,
          calorieFloor: safeFloor,
          fallbackDailyCalories: dailyAvgCalories,
        );

      case DayAllocationType.custom:
        for (int day = 1; day <= 7; day++) {
          dayCaloriesMap[day] = math.max(safeFloor, dailyAvgCalories);
        }
    }

    final isManualCustom =
        profile.programMode == ProgramMode.manual &&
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
        final cals =
            (profile.programMode == ProgramMode.manual &&
                profile.customCalories != null)
            ? rawDayCals
            : math.max(safeFloor, rawDayCals);
        macros = MacroAllocationService.computeDayMacros(
          calories: cals,
          weightKg: profile.currentWeightKg,
          style: style,
          proteinPref: profile.proteinPreference,
          carbShareOverride: carbShareOverride,
        );
      }

      days.add(
        DayMacroTarget(
          dayOfWeek: day,
          dayName: _dayNames[day - 1],
          isWorkoutDay: isWorkout,
          calories: macros.calories,
          proteinGrams: macros.proteinGrams,
          carbsGrams: macros.carbsGrams,
          fatGrams: macros.fatGrams,
        ),
      );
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
    double? baselineDailyCalories,
  }) {
    final isManual = profile.programMode == ProgramMode.manual;
    final maxDaily = isManual ? 10000.0 : maxRebalanceDailyKcal;
    final safeFloor = isManual
        ? 400.0
        : (profile.calorieFloor.isFinite
              ? profile.calorieFloor.clamp(800.0, maxRebalanceDailyKcal)
              : 1200.0);
    final rawBaseline =
        (baselineDailyCalories != null &&
            baselineDailyCalories.isFinite &&
            baselineDailyCalories > 0)
        ? baselineDailyCalories
        : (currentProgram.dailyAverageCalories.isFinite &&
                  currentProgram.dailyAverageCalories > 0
              ? currentProgram.dailyAverageCalories
              : 2000.0);
    final safeBaselineDaily = rawBaseline.clamp(safeFloor, maxDaily);
    final remainingDays = (7 - completedDaysCount).clamp(1, 6);
    final totalWeeklyBudget = safeBaselineDaily * 7.0;
    final adjustedConsumed =
        math.max(0.0, consumedCaloriesSoFar) +
        math.max(0.0, excludedWildcardSavingsKcal);
    final rawRemainingDaily =
        (totalWeeklyBudget - adjustedConsumed) / remainingDays;
    final upperBound = math.min(
      maxDaily,
      math.max(safeFloor, safeBaselineDaily * 1.30),
    );
    final safeRemainingDaily = rawRemainingDaily.isFinite
        ? rawRemainingDaily.clamp(safeFloor, upperBound).roundToDouble()
        : safeBaselineDaily;
    final rebalancedTemplate = buildWeeklyProgram(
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

    final originalDays = [...currentProgram.days]
      ..sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));
    final templateDays = [...rebalancedTemplate.days]
      ..sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));
    final clampedCompleted = completedDaysCount.clamp(0, 6);
    final remainingIndices = <int>[
      for (var i = clampedCompleted; i < templateDays.length; i++) i,
    ];
    final targetRemainingBudget = (safeRemainingDaily * remainingIndices.length)
        .roundToDouble();

    // Allocate the remaining budget *strictly* over the remaining days so
    // discarded completed-day offsets never break weekly energy conservation.
    final remainingCalorieMap = <int, double>{};
    if (remainingIndices.isNotEmpty) {
      final remainingWorkoutIndices = remainingIndices
          .where((i) => templateDays[i].isWorkoutDay)
          .toList();
      final remainingRestIndices = remainingIndices
          .where((i) => !templateDays[i].isWorkoutDay)
          .toList();
      const weekendDays = {5, 6, 7};
      final remainingWeekendIndices = remainingIndices
          .where((i) => weekendDays.contains(templateDays[i].dayOfWeek))
          .toList();
      final remainingWeekdayIndices = remainingIndices
          .where((i) => !weekendDays.contains(templateDays[i].dayOfWeek))
          .toList();

      List<int> highIndices = const [];
      List<int> lowIndices = const [];
      double targetBoost = 0.0;
      if (currentProgram.allocationType == DayAllocationType.shiftedWorkout &&
          remainingWorkoutIndices.isNotEmpty &&
          remainingRestIndices.isNotEmpty) {
        highIndices = remainingWorkoutIndices;
        lowIndices = remainingRestIndices;
        targetBoost = (safeRemainingDaily * 0.09).clamp(150.0, 300.0);
      } else if (currentProgram.allocationType ==
              DayAllocationType.weekendShift &&
          remainingWeekendIndices.isNotEmpty &&
          remainingWeekdayIndices.isNotEmpty) {
        highIndices = remainingWeekendIndices;
        lowIndices = remainingWeekdayIndices;
        targetBoost = 220.0;
      }

      if (highIndices.isNotEmpty && lowIndices.isNotEmpty) {
        final maxLowReduction = math.max(0.0, safeRemainingDaily - safeFloor);
        final maxHighBoost = math.max(0.0, upperBound - safeRemainingDaily);
        var highBoost = math.min(targetBoost, maxHighBoost);
        var lowReduction = (highBoost * highIndices.length) / lowIndices.length;
        if (lowReduction > maxLowReduction) {
          lowReduction = maxLowReduction;
          highBoost = (lowReduction * lowIndices.length) / highIndices.length;
        }
        final highCals = (safeRemainingDaily + highBoost)
            .clamp(safeFloor, upperBound)
            .roundToDouble();
        final lowCals = (safeRemainingDaily - lowReduction)
            .clamp(safeFloor, upperBound)
            .roundToDouble();
        for (final idx in highIndices) {
          remainingCalorieMap[idx] = highCals;
        }
        for (final idx in lowIndices) {
          remainingCalorieMap[idx] = lowCals;
        }
      } else {
        for (final idx in remainingIndices) {
          remainingCalorieMap[idx] = safeRemainingDaily;
        }
      }

      // Distribute any rounding remainder across remaining days within bounds.
      var assigned = remainingIndices.fold<double>(
        0.0,
        (sum, idx) => sum + (remainingCalorieMap[idx] ?? safeRemainingDaily),
      );
      var diff = (targetRemainingBudget - assigned).round();
      var guard = 0;
      while (diff != 0 && guard < 1000) {
        var adjusted = false;
        final step = diff > 0 ? 1.0 : -1.0;
        for (final idx in remainingIndices) {
          if (diff == 0) break;
          final current = remainingCalorieMap[idx] ?? safeRemainingDaily;
          final next = current + step;
          if (next >= safeFloor && next <= upperBound) {
            remainingCalorieMap[idx] = next;
            assigned += step;
            diff = (targetRemainingBudget - assigned).round();
            adjusted = true;
          }
        }
        if (!adjusted) break;
        guard++;
      }
    }

    final hasCustomManualMacros =
        isManual &&
        profile.customProteinGrams != null &&
        profile.customCarbsGrams != null &&
        profile.customFatGrams != null;
    final collabOverride = profile.programMode == ProgramMode.collaborative
        ? currentProgram.carbShareOverride
        : null;

    final mergedDays = <DayMacroTarget>[];
    for (var i = 0; i < templateDays.length; i++) {
      if (i < clampedCompleted && i < originalDays.length) {
        mergedDays.add(originalDays[i]);
      } else if (hasCustomManualMacros) {
        final dayCals = remainingCalorieMap[i] ?? safeRemainingDaily;
        final rawMacroKcal =
            (profile.customProteinGrams! * 4.0) +
            (profile.customCarbsGrams! * 4.0) +
            (profile.customFatGrams! * 9.0);
        final scale = rawMacroKcal > 0 ? (dayCals / rawMacroKcal) : 1.0;
        final baseDay = templateDays[i];
        mergedDays.add(
          DayMacroTarget(
            dayOfWeek: baseDay.dayOfWeek,
            dayName: baseDay.dayName,
            isWorkoutDay: baseDay.isWorkoutDay,
            calories: dayCals,
            proteinGrams: (profile.customProteinGrams! * scale).roundToDouble(),
            carbsGrams: (profile.customCarbsGrams! * scale).roundToDouble(),
            fatGrams: (profile.customFatGrams! * scale).roundToDouble(),
          ),
        );
      } else {
        final baseDay = templateDays[i];
        final dayCals = remainingCalorieMap[i] ?? safeRemainingDaily;
        final macros = MacroAllocationService.computeDayMacros(
          calories: dayCals,
          weightKg: profile.currentWeightKg,
          style: currentProgram.style,
          proteinPref: profile.proteinPreference,
          carbShareOverride: collabOverride,
        );
        mergedDays.add(
          DayMacroTarget(
            dayOfWeek: baseDay.dayOfWeek,
            dayName: baseDay.dayName,
            isWorkoutDay: baseDay.isWorkoutDay,
            calories: macros.calories,
            proteinGrams: macros.proteinGrams,
            carbsGrams: macros.carbsGrams,
            fatGrams: macros.fatGrams,
          ),
        );
      }
    }

    return rebalancedTemplate.copyWith(
      days: mergedDays,
      dailyAverageCalories: safeRemainingDaily,
    );
  }
}
