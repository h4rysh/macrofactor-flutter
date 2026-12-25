import 'package:sique/domain/algorithms/day_intake_classifier.dart';
import 'package:sique/domain/algorithms/macro_allocation_service.dart';
import 'package:sique/domain/algorithms/weekly_checkin_engine.dart';
import 'package:sique/domain/algorithms/weekly_program_builder.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/expenditure_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

export 'package:sique/domain/algorithms/weekly_checkin_engine.dart'
    show AdjustmentStatus, CheckInRecommendation, DampedAdjustmentResult;

/// Compatibility facade delegating to [MacroAllocationService],
/// [WeeklyProgramBuilder], and [WeeklyCheckInEngine].
class CoachingEngine {
  const CoachingEngine._();

  /// Delegates to [MacroAllocationService.calculateDailyAverageCalories].
  static double calculateDailyAverageCalories({
    required UserProfile profile,
    required double expenditureKcal,
    double? previousAvgCalories,
    bool applyReverseRamp = true,
  }) {
    return MacroAllocationService.calculateDailyAverageCalories(
      profile: profile,
      expenditureKcal: expenditureKcal,
      previousAvgCalories: previousAvgCalories,
      applyReverseRamp: applyReverseRamp,
    );
  }

  /// Delegates to [MacroAllocationService.computeDayMacros].
  static MacroTarget computeDayMacros({
    required double calories,
    required double weightKg,
    required MacroProgramStyle style,
    required ProteinPreference proteinPref,
    bool isWorkoutDay = false,
    double? carbShareOverride,
  }) {
    return MacroAllocationService.computeDayMacros(
      calories: calories,
      weightKg: weightKg,
      style: style,
      proteinPref: proteinPref,
      isWorkoutDay: isWorkoutDay,
      carbShareOverride: carbShareOverride,
    );
  }

  /// Delegates to [WeeklyProgramBuilder.buildWeeklyProgram].
  static WeeklyMacroProgram buildWeeklyProgram({
    required UserProfile profile,
    required double expenditureKcal,
    required MacroProgramStyle style,
    required DayAllocationType allocationType,
    required Set<int> workoutDays,
    DateTime? programStartDate,
    DateTime? lastCheckInDate,
    int checkInDayOfWeek = 1,
    double? customDailyAverage,
    double? carbShareOverride,
    double? previousAvgCalories,
    bool applyReverseRamp = true,
  }) {
    return WeeklyProgramBuilder.buildWeeklyProgram(
      profile: profile,
      expenditureKcal: expenditureKcal,
      style: style,
      allocationType: allocationType,
      workoutDays: workoutDays,
      programStartDate: programStartDate,
      lastCheckInDate: lastCheckInDate,
      checkInDayOfWeek: checkInDayOfWeek,
      customDailyAverage: customDailyAverage,
      carbShareOverride: carbShareOverride,
      previousAvgCalories: previousAvgCalories,
      applyReverseRamp: applyReverseRamp,
    );
  }

  /// Delegates to [WeeklyProgramBuilder.rebalanceRemainingWeek].
  static WeeklyMacroProgram rebalanceRemainingWeek({
    required WeeklyMacroProgram currentProgram,
    required UserProfile profile,
    required double consumedCaloriesSoFar,
    required int completedDaysCount,
    double excludedWildcardSavingsKcal = 0.0,
    double? baselineDailyCalories,
  }) {
    return WeeklyProgramBuilder.rebalanceRemainingWeek(
      currentProgram: currentProgram,
      profile: profile,
      consumedCaloriesSoFar: consumedCaloriesSoFar,
      completedDaysCount: completedDaysCount,
      excludedWildcardSavingsKcal: excludedWildcardSavingsKcal,
      baselineDailyCalories: baselineDailyCalories,
    );
  }

  /// Delegates to [WeeklyCheckInEngine.computeDampedAdjustment].
  static DampedAdjustmentResult computeDampedAdjustment({
    required double currentAvgCalories,
    required double unconstrainedTargetCalories,
    required double kalmanConfidence,
    required double calorieFloor,
    required bool silentRecompActive,
  }) {
    return WeeklyCheckInEngine.computeDampedAdjustment(
      currentAvgCalories: currentAvgCalories,
      unconstrainedTargetCalories: unconstrainedTargetCalories,
      kalmanConfidence: kalmanConfidence,
      calorieFloor: calorieFloor,
      silentRecompActive: silentRecompActive,
    );
  }

  /// Delegates to [WeeklyCheckInEngine.evaluateWeeklyCheckIn].
  static CheckInRecommendation evaluateWeeklyCheckIn({
    required WeeklyMacroProgram currentProgram,
    required UserProfile profile,
    required double currentExpenditureKcal,
    required DateTime currentDate,
    double kalmanConfidence = 1.0,
    bool silentRecompActive = false,
  }) {
    return WeeklyCheckInEngine.evaluateWeeklyCheckIn(
      currentProgram: currentProgram,
      profile: profile,
      currentExpenditureKcal: currentExpenditureKcal,
      currentDate: currentDate,
      kalmanConfidence: kalmanConfidence,
      silentRecompActive: silentRecompActive,
    );
  }

  /// Delegates to [WeeklyCheckInEngine.evaluateWeeklyCheckInV2].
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
    return WeeklyCheckInEngine.evaluateWeeklyCheckInV2(
      snapshot: snapshot,
      currentProgram: currentProgram,
      expenditureState: expenditureState,
      profile: profile,
      proposedChallenges: proposedChallenges,
      currentDate: currentDate,
      driverSummary: driverSummary,
      excludedPartialDaysCount: excludedPartialDaysCount,
    );
  }
}
