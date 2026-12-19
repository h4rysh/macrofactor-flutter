import 'package:meta/meta.dart';
import 'package:sique/data/local/dao/biometrics_dao.dart';
import 'package:sique/domain/models/body_measurement_entry.dart';
import 'package:sique/domain/models/lifestyle_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

/// Daily multi-signal observation for a single calendar date (`YYYY-MM-DD`).
///
/// Explicitly excludes sleep, water, and fatigue signals by design.
@immutable
class DailyNutritionRecord {
  DailyNutritionRecord({
    required this.date,
    required this.weekday,
    required this.isWeekend,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.logCount,
    Set<String> mealTypes = const {},
    Map<String, int> oilModifierCounts = const {},
    required this.hasOnlyLowOrStandardOil,
    required this.hasZeroAddedOil,
    required this.lateNightSnackCount,
    required this.proteinBefore11G,
    required this.mealsWith20gProtein,
    required this.mealsWith6gFiber,
    List<int> loggedFoodIds = const [],
    Set<String> loggedFoodCategories = const {},
    required this.produceCount,
    this.explicitDayComplete,
    required this.isComplete,
    required this.activeKcal,
    required this.workoutCount,
    required this.workoutDurationMinutes,
    this.steps,
    this.stepSource,
    this.scaleWeightKg,
    required this.hadExtendedFast,
    this.sodiumMg,
    this.sodiumCoverageRatio = 0.0,
    this.dayNote,
  })  : mealTypes = Set.unmodifiable(mealTypes),
        oilModifierCounts = Map.unmodifiable(oilModifierCounts),
        loggedFoodIds = List.unmodifiable(loggedFoodIds),
        loggedFoodCategories = Set.unmodifiable(loggedFoodCategories);

  final String date;
  final int weekday;
  final bool isWeekend;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final int logCount;
  final Set<String> mealTypes;
  final Map<String, int> oilModifierCounts;
  final bool hasOnlyLowOrStandardOil;
  final bool hasZeroAddedOil;
  final int lateNightSnackCount;
  final double proteinBefore11G;
  final int mealsWith20gProtein;
  final int mealsWith6gFiber;
  final List<int> loggedFoodIds;
  final Set<String> loggedFoodCategories;
  final int produceCount;
  final bool? explicitDayComplete;
  final bool isComplete;

  /// Active training energy computed ON READ from `workout_sessions`.
  final double activeKcal;
  final int workoutCount;
  final int workoutDurationMinutes;
  final int? steps;
  final String? stepSource;
  final double? scaleWeightKg;
  final bool hadExtendedFast;
  final double? sodiumMg;
  final double sodiumCoverageRatio;
  final String? dayNote;

  int get distinctMealSlotCount => mealTypes.length;

  Map<String, dynamic> toJson() => {
        'date': date,
        'weekday': weekday,
        'isWeekend': isWeekend,
        'calories': calories,
        'proteinG': proteinG,
        'carbsG': carbsG,
        'fatG': fatG,
        'fiberG': fiberG,
        'logCount': logCount,
        'mealTypes': mealTypes.toList()..sort(),
        'oilModifierCounts': oilModifierCounts,
        'hasOnlyLowOrStandardOil': hasOnlyLowOrStandardOil,
        'hasZeroAddedOil': hasZeroAddedOil,
        'lateNightSnackCount': lateNightSnackCount,
        'proteinBefore11G': proteinBefore11G,
        'mealsWith20gProtein': mealsWith20gProtein,
        'mealsWith6gFiber': mealsWith6gFiber,
        'loggedFoodIds': loggedFoodIds,
        'loggedFoodCategories': loggedFoodCategories.toList()..sort(),
        'produceCount': produceCount,
        'explicitDayComplete': explicitDayComplete,
        'isComplete': isComplete,
        'activeKcal': activeKcal,
        'workoutCount': workoutCount,
        'workoutDurationMinutes': workoutDurationMinutes,
        'steps': steps,
        'stepSource': stepSource,
        'scaleWeightKg': scaleWeightKg,
        'hadExtendedFast': hadExtendedFast,
        'sodiumMg': sodiumMg,
        'sodiumCoverageRatio': sodiumCoverageRatio,
        'dayNote': dayNote,
      };
}

/// Rolling macro, meal, oil, and weekday-vs-weekend intake summary over [windowDays].
@immutable
class MacroAdherenceWindow {
  MacroAdherenceWindow({
    required this.windowDays,
    required this.loggedDays,
    required this.completeDays,
    required this.loggingAdherencePct,
    required this.totalCalories,
    required this.totalProteinG,
    required this.totalCarbsG,
    required this.totalFatG,
    required this.totalFiberG,
    required this.avgCalories,
    required this.avgProteinG,
    required this.avgCarbsG,
    required this.avgFatG,
    required this.avgFiberG,
    this.proteinCompliancePct,
    required this.weekdayLoggedDays,
    required this.weekendLoggedDays,
    this.weekdayAvgCalories,
    this.weekendAvgCalories,
    this.weekendCalorieDelta,
    this.weekendOvershootPct,
    required this.lateNightSnackDays,
    Map<String, int> mealSlotCounts = const {},
    Map<String, int> oilModifierCounts = const {},
    Set<int> loggedFoodIds = const {},
    Set<String> loggedFoodCategories = const {},
  })  : mealSlotCounts = Map.unmodifiable(mealSlotCounts),
        oilModifierCounts = Map.unmodifiable(oilModifierCounts),
        loggedFoodIds = Set.unmodifiable(loggedFoodIds),
        loggedFoodCategories = Set.unmodifiable(loggedFoodCategories);

  final int windowDays;
  final int loggedDays;
  final int completeDays;
  final double loggingAdherencePct;
  final double totalCalories;
  final double totalProteinG;
  final double totalCarbsG;
  final double totalFatG;
  final double totalFiberG;
  final double avgCalories;
  final double avgProteinG;
  final double avgCarbsG;
  final double avgFatG;
  final double avgFiberG;
  final double? proteinCompliancePct;
  final int weekdayLoggedDays;
  final int weekendLoggedDays;
  final double? weekdayAvgCalories;
  final double? weekendAvgCalories;
  final double? weekendCalorieDelta;
  final double? weekendOvershootPct;
  final int lateNightSnackDays;
  final Map<String, int> mealSlotCounts;
  final Map<String, int> oilModifierCounts;
  final Set<int> loggedFoodIds;
  final Set<String> loggedFoodCategories;

  Map<String, dynamic> toJson() => {
        'windowDays': windowDays,
        'loggedDays': loggedDays,
        'completeDays': completeDays,
        'loggingAdherencePct': loggingAdherencePct,
        'totalCalories': totalCalories,
        'totalProteinG': totalProteinG,
        'totalCarbsG': totalCarbsG,
        'totalFatG': totalFatG,
        'totalFiberG': totalFiberG,
        'avgCalories': avgCalories,
        'avgProteinG': avgProteinG,
        'avgCarbsG': avgCarbsG,
        'avgFatG': avgFatG,
        'avgFiberG': avgFiberG,
        'proteinCompliancePct': proteinCompliancePct,
        'weekdayLoggedDays': weekdayLoggedDays,
        'weekendLoggedDays': weekendLoggedDays,
        'weekdayAvgCalories': weekdayAvgCalories,
        'weekendAvgCalories': weekendAvgCalories,
        'weekendCalorieDelta': weekendCalorieDelta,
        'weekendOvershootPct': weekendOvershootPct,
        'lateNightSnackDays': lateNightSnackDays,
        'mealSlotCounts': mealSlotCounts,
        'oilModifierCounts': oilModifierCounts,
        'loggedFoodIds': loggedFoodIds.toList()..sort(),
        'loggedFoodCategories': loggedFoodCategories.toList()..sort(),
      };
}

/// Per-nutrient `% RDA` summary for one of the 36 `nutrient_definitions`.
@immutable
class NutrientRdaSummary {
  const NutrientRdaSummary({
    required this.nutrientId,
    required this.slug,
    required this.displayName,
    required this.category,
    required this.unit,
    required this.avgDailyIntake,
    required this.coverageAdjustedDailyIntake,
    required this.targetRda,
    this.upperLimit,
    required this.isCustomGoal,
    required this.coverageRatio,
    required this.pctRda,
    required this.coverageAdjustedPctRda,
    required this.deficitRatio,
    required this.isEligibleDeficit,
  });

  final int nutrientId;
  final String slug;
  final String displayName;
  final String category;
  final String unit;
  final double avgDailyIntake;
  final double coverageAdjustedDailyIntake;
  final double targetRda;
  final double? upperLimit;
  final bool isCustomGoal;
  final double coverageRatio;
  final double pctRda;
  final double coverageAdjustedPctRda;
  final double deficitRatio;
  final bool isEligibleDeficit;

  Map<String, dynamic> toJson() => {
        'nutrientId': nutrientId,
        'slug': slug,
        'displayName': displayName,
        'category': category,
        'unit': unit,
        'avgDailyIntake': avgDailyIntake,
        'coverageAdjustedDailyIntake': coverageAdjustedDailyIntake,
        'targetRda': targetRda,
        'upperLimit': upperLimit,
        'isCustomGoal': isCustomGoal,
        'coverageRatio': coverageRatio,
        'pctRda': pctRda,
        'coverageAdjustedPctRda': coverageAdjustedPctRda,
        'deficitRatio': deficitRatio,
        'isEligibleDeficit': isEligibleDeficit,
      };
}

/// Windowed summary across all 36 `nutrient_definitions` with >=60% coverage gating.
@immutable
class MicronutrientWindowSummary {
  MicronutrientWindowSummary({
    required this.windowDays,
    required this.loggedDays,
    required this.meanCoveragePct,
    required List<NutrientRdaSummary> nutrients,
    required List<NutrientRdaSummary> topDeficits,
    required this.highSodiumDays,
  })  : nutrients = List.unmodifiable(nutrients),
        topDeficits = List.unmodifiable(topDeficits);

  final int windowDays;
  final int loggedDays;
  final double meanCoveragePct;
  final List<NutrientRdaSummary> nutrients;
  final List<NutrientRdaSummary> topDeficits;

  /// Count of days with high sodium intake (tracked solely for bloat variance).
  final int highSodiumDays;

  NutrientRdaSummary? byId(int nutrientId) {
    for (final n in nutrients) {
      if (n.nutrientId == nutrientId) return n;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'windowDays': windowDays,
        'loggedDays': loggedDays,
        'meanCoveragePct': meanCoveragePct,
        'nutrients': nutrients.map((n) => n.toJson()).toList(),
        'topDeficits': topDeficits.map((n) => n.toJson()).toList(),
        'highSodiumDays': highSodiumDays,
      };
}

/// Scale weight and smoothed bidirectional EWMA trend summary.
@immutable
class WeightTrendSnapshot {
  const WeightTrendSnapshot({
    this.latestScaleWeightKg,
    this.latestScaleWeightDate,
    this.latestTrendWeightKg,
    this.trendWeight7dAgoKg,
    this.trendWeight14dAgoKg,
    this.trendDelta7dKg,
    this.trendDelta14dKg,
    this.trendChange7dPct,
    this.trendChange14dPct,
    this.weeklyTrendVelocity14dPct,
    required this.weighInCount7d,
    required this.weighInCount14d,
    required this.weighInCount21d,
  });

  final double? latestScaleWeightKg;
  final String? latestScaleWeightDate;
  final double? latestTrendWeightKg;
  final double? trendWeight7dAgoKg;
  final double? trendWeight14dAgoKg;
  final double? trendDelta7dKg;
  final double? trendDelta14dKg;
  final double? trendChange7dPct;
  final double? trendChange14dPct;

  /// Normalized 14-day smoothed trend change velocity in `% bodyweight / week`.
  /// Negative values indicate weight loss; positive values indicate weight gain.
  final double? weeklyTrendVelocity14dPct;
  final int weighInCount7d;
  final int weighInCount14d;
  final int weighInCount21d;

  Map<String, dynamic> toJson() => {
        'latestScaleWeightKg': latestScaleWeightKg,
        'latestScaleWeightDate': latestScaleWeightDate,
        'latestTrendWeightKg': latestTrendWeightKg,
        'trendWeight7dAgoKg': trendWeight7dAgoKg,
        'trendWeight14dAgoKg': trendWeight14dAgoKg,
        'trendDelta7dKg': trendDelta7dKg,
        'trendDelta14dKg': trendDelta14dKg,
        'trendChange7dPct': trendChange7dPct,
        'trendChange14dPct': trendChange14dPct,
        'weeklyTrendVelocity14dPct': weeklyTrendVelocity14dPct,
        'weighInCount7d': weighInCount7d,
        'weighInCount14d': weighInCount14d,
        'weighInCount21d': weighInCount21d,
      };
}

/// Body circumference measurements, Navy BF%, WHtR, and silent recomposition status.
@immutable
class AnthropometricsSnapshot {
  const AnthropometricsSnapshot({
    this.latest,
    this.previous,
    this.waistCm,
    this.hipsCm,
    this.chestCm,
    this.neckCm,
    this.bicepsCm,
    this.thighCm,
    this.bodyFatPct,
    this.waistToHeightRatio,
    this.waistToHipRatio,
    this.smoothedWaistCm,
    this.waistDelta14dCm,
    this.waistDeltaCm,
    this.hipsDeltaCm,
    this.chestDeltaCm,
    this.neckDeltaCm,
    this.bicepsDeltaCm,
    this.thighDeltaCm,
    this.daysSinceLastMeasurement,
    this.daysSinceFullScan,
    required this.silentRecompActive,
  });

  final BodyMeasurementEntry? latest;
  final BodyMeasurementEntry? previous;
  final double? waistCm;
  final double? hipsCm;
  final double? chestCm;
  final double? neckCm;
  final double? bicepsCm;
  final double? thighCm;
  final double? bodyFatPct;
  final double? waistToHeightRatio;
  final double? waistToHipRatio;
  final double? smoothedWaistCm;
  final double? waistDelta14dCm;
  final double? waistDeltaCm;
  final double? hipsDeltaCm;
  final double? chestDeltaCm;
  final double? neckDeltaCm;
  final double? bicepsDeltaCm;
  final double? thighDeltaCm;
  final int? daysSinceLastMeasurement;
  final int? daysSinceFullScan;
  final bool silentRecompActive;

  Map<String, dynamic> toJson() => {
        'waistCm': waistCm,
        'hipsCm': hipsCm,
        'chestCm': chestCm,
        'neckCm': neckCm,
        'bicepsCm': bicepsCm,
        'thighCm': thighCm,
        'bodyFatPct': bodyFatPct,
        'waistToHeightRatio': waistToHeightRatio,
        'waistToHipRatio': waistToHipRatio,
        'smoothedWaistCm': smoothedWaistCm,
        'waistDelta14dCm': waistDelta14dCm,
        'waistDeltaCm': waistDeltaCm,
        'hipsDeltaCm': hipsDeltaCm,
        'chestDeltaCm': chestDeltaCm,
        'neckDeltaCm': neckDeltaCm,
        'bicepsDeltaCm': bicepsDeltaCm,
        'thighDeltaCm': thighDeltaCm,
        'daysSinceLastMeasurement': daysSinceLastMeasurement,
        'daysSinceFullScan': daysSinceFullScan,
        'silentRecompActive': silentRecompActive,
      };
}

/// Training activity and `activeKcal` computed ON READ from `workout_sessions`.
@immutable
class WorkoutWindowSnapshot {
  WorkoutWindowSnapshot({
    required this.workoutCount7d,
    required this.workoutDurationMinutes7d,
    required this.activeKcal7d,
    required this.workoutCount14d,
    required this.workoutDurationMinutes14d,
    required this.activeKcal14d,
    required this.workoutCount21d,
    required this.workoutDurationMinutes21d,
    required this.activeKcal21d,
    required this.sessions20MinPlus7d,
    required this.distinctWorkoutDays7d,
    Set<int> activeWeekdays7d = const {},
    required this.avgDailyActiveKcal7d,
    required this.avgDailyActiveKcal21d,
    required this.workoutLoadDelta7dVs21dKcal,
    Map<String, double> activeKcalByDate = const {},
  })  : activeWeekdays7d = Set.unmodifiable(activeWeekdays7d),
        activeKcalByDate = Map.unmodifiable(activeKcalByDate);

  final int workoutCount7d;
  final int workoutDurationMinutes7d;
  final double activeKcal7d;
  final int workoutCount14d;
  final int workoutDurationMinutes14d;
  final double activeKcal14d;
  final int workoutCount21d;
  final int workoutDurationMinutes21d;
  final double activeKcal21d;
  final int sessions20MinPlus7d;
  final int distinctWorkoutDays7d;
  final Set<int> activeWeekdays7d;
  final double avgDailyActiveKcal7d;
  final double avgDailyActiveKcal21d;
  final double workoutLoadDelta7dVs21dKcal;
  final Map<String, double> activeKcalByDate;

  Map<String, dynamic> toJson() => {
        'workoutCount7d': workoutCount7d,
        'workoutDurationMinutes7d': workoutDurationMinutes7d,
        'activeKcal7d': activeKcal7d,
        'workoutCount14d': workoutCount14d,
        'workoutDurationMinutes14d': workoutDurationMinutes14d,
        'activeKcal14d': activeKcal14d,
        'workoutCount21d': workoutCount21d,
        'workoutDurationMinutes21d': workoutDurationMinutes21d,
        'activeKcal21d': activeKcal21d,
        'sessions20MinPlus7d': sessions20MinPlus7d,
        'distinctWorkoutDays7d': distinctWorkoutDays7d,
        'activeWeekdays7d': activeWeekdays7d.toList()..sort(),
        'avgDailyActiveKcal7d': avgDailyActiveKcal7d,
        'avgDailyActiveKcal21d': avgDailyActiveKcal21d,
        'workoutLoadDelta7dVs21dKcal': workoutLoadDelta7dVs21dKcal,
        'activeKcalByDate': activeKcalByDate,
      };
}

/// Daily steps and pedometer source baseline from `daily_biometrics`.
@immutable
class StepsWindowSnapshot {
  StepsWindowSnapshot({
    required this.daysWithSteps7d,
    required this.daysWithSteps21d,
    this.avgSteps7d,
    this.medianSteps21d,
    this.avgSteps21d,
    this.maxSteps7d,
    this.latestStepSource,
    Set<String> stepSources21d = const {},
    required this.hasStepSourceSwitch21d,
    Map<String, DailyBiometricsEntry> stepsByDate = const {},
  })  : stepSources21d = Set.unmodifiable(stepSources21d),
        stepsByDate = Map.unmodifiable(stepsByDate);

  final int daysWithSteps7d;
  final int daysWithSteps21d;
  final double? avgSteps7d;

  /// Median steps over the 21-day baseline (reset at the most recent `stepSource` switch).
  final double? medianSteps21d;
  final double? avgSteps21d;
  final int? maxSteps7d;
  final String? latestStepSource;
  final Set<String> stepSources21d;
  final bool hasStepSourceSwitch21d;
  final Map<String, DailyBiometricsEntry> stepsByDate;

  Map<String, dynamic> toJson() => {
        'daysWithSteps7d': daysWithSteps7d,
        'daysWithSteps21d': daysWithSteps21d,
        'avgSteps7d': avgSteps7d,
        'medianSteps21d': medianSteps21d,
        'avgSteps21d': avgSteps21d,
        'maxSteps7d': maxSteps7d,
        'latestStepSource': latestStepSource,
        'stepSources21d': stepSources21d.toList()..sort(),
        'hasStepSourceSwitch21d': hasStepSourceSwitch21d,
      };
}

/// Intermittent fasting adherence and local day-note context signals.
@immutable
class FastingAndNotesSnapshot {
  FastingAndNotesSnapshot({
    this.activeFast,
    required this.completedFasts7d,
    required this.completedFasts14d,
    required this.completed20hFasts7d,
    Set<String> extendedFastDates21d = const {},
    Map<String, String> dayNotes14d = const {},
    Set<String> noteContextTags14d = const {},
  })  : extendedFastDates21d = Set.unmodifiable(extendedFastDates21d),
        dayNotes14d = Map.unmodifiable(dayNotes14d),
        noteContextTags14d = Set.unmodifiable(noteContextTags14d);

  final FastingSession? activeFast;
  final int completedFasts7d;
  final int completedFasts14d;
  final int completed20hFasts7d;
  final Set<String> extendedFastDates21d;
  final Map<String, String> dayNotes14d;
  final Set<String> noteContextTags14d;

  Map<String, dynamic> toJson() => {
        'hasActiveFast': activeFast != null,
        'completedFasts7d': completedFasts7d,
        'completedFasts14d': completedFasts14d,
        'completed20hFasts7d': completed20hFasts7d,
        'extendedFastDates21d': extendedFastDates21d.toList()..sort(),
        'dayNotes14d': dayNotes14d,
        'noteContextTags14d': noteContextTags14d.toList()..sort(),
      };
}

/// Recent coaching check-in, goal-start/diet-break/refeed cooldowns, and challenge state.
@immutable
class CoachingCooldownSnapshot {
  CoachingCooldownSnapshot({
    this.programCreatedAt,
    this.lastCheckInDate,
    this.lastAcceptedCheckInDate,
    this.lastDietBreakOrRefeedDate,
    required this.isIn14dGoalStartCooldown,
    required this.isIn14dDietBreakOrRefeedCooldown,
    List<CoachingCheckIn> recentCheckIns = const [],
    List<WeeklyChallengeModel> activeChallenges = const [],
    List<WeeklyChallengeModel> recentChallengeHistory28d = const [],
    Set<String> retiredChallengeTemplateIds = const {},
    this.extremeWildcardsEnabled = false,
  })  : recentCheckIns = List.unmodifiable(recentCheckIns),
        activeChallenges = List.unmodifiable(activeChallenges),
        recentChallengeHistory28d =
            List.unmodifiable(recentChallengeHistory28d),
        retiredChallengeTemplateIds =
            Set.unmodifiable(retiredChallengeTemplateIds);

  final DateTime? programCreatedAt;
  final DateTime? lastCheckInDate;
  final DateTime? lastAcceptedCheckInDate;
  final DateTime? lastDietBreakOrRefeedDate;
  final bool isIn14dGoalStartCooldown;
  final bool isIn14dDietBreakOrRefeedCooldown;
  final List<CoachingCheckIn> recentCheckIns;
  final List<WeeklyChallengeModel> activeChallenges;
  final List<WeeklyChallengeModel> recentChallengeHistory28d;
  final Set<String> retiredChallengeTemplateIds;
  final bool extremeWildcardsEnabled;

  Map<String, dynamic> toJson() => {
        'programCreatedAt': programCreatedAt?.toIso8601String(),
        'lastCheckInDate': lastCheckInDate?.toIso8601String(),
        'lastAcceptedCheckInDate': lastAcceptedCheckInDate?.toIso8601String(),
        'lastDietBreakOrRefeedDate':
            lastDietBreakOrRefeedDate?.toIso8601String(),
        'isIn14dGoalStartCooldown': isIn14dGoalStartCooldown,
        'isIn14dDietBreakOrRefeedCooldown': isIn14dDietBreakOrRefeedCooldown,
        'recentCheckInCount': recentCheckIns.length,
        'activeChallengeCount': activeChallenges.length,
        'recentChallengeHistory28dCount': recentChallengeHistory28d.length,
        'retiredChallengeTemplateIds': retiredChallengeTemplateIds.toList()
          ..sort(),
        'extremeWildcardsEnabled': extremeWildcardsEnabled,
      };
}

/// Unified, immutable, tenant-scoped multi-signal snapshot assembled for
/// weekly check-in evaluation and `2+1` challenge generation.
///
/// Explicitly excludes sleep, water, and fatigue signals everywhere.
@immutable
class AllDataWeeklySnapshot {
  AllDataWeeklySnapshot({
    required this.userId,
    required this.asOfDate,
    required this.asOfDateStr,
    required this.hasProfile,
    required this.dietType,
    Set<String> allergies = const {},
    required this.goalType,
    required this.programMode,
    required this.isMale,
    required this.heightCm,
    required this.currentWeightKg,
    required this.targetWeightKg,
    required this.weeklyRateOfChangePct,
    required this.proteinPreference,
    required this.distributionMode,
    required this.isInDietBreak,
    required this.reverseDietPacing,
    this.dailyAverageTargetKcal,
    this.proteinTargetG,
    required List<DailyNutritionRecord> dailySignals21d,
    required this.nutrition7d,
    required this.nutrition14d,
    required this.micronutrients7d,
    required this.micronutrients14d,
    required this.weightTrend,
    required this.anthropometrics,
    required this.workouts,
    required this.steps,
    required this.fastingAndNotes,
    required this.cooldowns,
    Set<int> recent30dFoodIds = const {},
    Set<String> recent30dFoodCategories = const {},
    Map<int, int> recent30dFoodLogCounts = const {},
    Set<int> activeRepeatItemFoodIds = const {},
    required this.customRecipeCount,
  })  : allergies = Set.unmodifiable(allergies),
        dailySignals21d = List.unmodifiable(dailySignals21d),
        recent30dFoodIds = Set.unmodifiable(recent30dFoodIds),
        recent30dFoodCategories = Set.unmodifiable(recent30dFoodCategories),
        recent30dFoodLogCounts = Map.unmodifiable(recent30dFoodLogCounts),
        activeRepeatItemFoodIds = Set.unmodifiable(activeRepeatItemFoodIds);

  final String userId;
  final DateTime asOfDate;
  final String asOfDateStr;
  final bool hasProfile;
  final String dietType;
  final Set<String> allergies;
  final GoalType goalType;
  final ProgramMode programMode;
  final bool isMale;
  final double heightCm;
  final double currentWeightKg;
  final double targetWeightKg;
  final double weeklyRateOfChangePct;
  final ProteinPreference proteinPreference;
  final String distributionMode;
  final bool isInDietBreak;
  final String reverseDietPacing;
  final double? dailyAverageTargetKcal;
  final double? proteinTargetG;
  final List<DailyNutritionRecord> dailySignals21d;
  final MacroAdherenceWindow nutrition7d;
  final MacroAdherenceWindow nutrition14d;
  final MicronutrientWindowSummary micronutrients7d;
  final MicronutrientWindowSummary micronutrients14d;
  final WeightTrendSnapshot weightTrend;
  final AnthropometricsSnapshot anthropometrics;
  final WorkoutWindowSnapshot workouts;
  final StepsWindowSnapshot steps;
  final FastingAndNotesSnapshot fastingAndNotes;
  final CoachingCooldownSnapshot cooldowns;
  final Set<int> recent30dFoodIds;
  final Set<String> recent30dFoodCategories;
  final Map<int, int> recent30dFoodLogCounts;
  final Set<int> activeRepeatItemFoodIds;
  final int customRecipeCount;

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'asOfDate': asOfDateStr,
        'hasProfile': hasProfile,
        'dietType': dietType,
        'allergies': allergies.toList()..sort(),
        'goalType': goalType.name,
        'programMode': programMode.name,
        'isMale': isMale,
        'heightCm': heightCm,
        'currentWeightKg': currentWeightKg,
        'targetWeightKg': targetWeightKg,
        'weeklyRateOfChangePct': weeklyRateOfChangePct,
        'proteinPreference': proteinPreference.name,
        'distributionMode': distributionMode,
        'isInDietBreak': isInDietBreak,
        'reverseDietPacing': reverseDietPacing,
        'dailyAverageTargetKcal': dailyAverageTargetKcal,
        'proteinTargetG': proteinTargetG,
        'dailySignals21d': dailySignals21d.map((d) => d.toJson()).toList(),
        'nutrition7d': nutrition7d.toJson(),
        'nutrition14d': nutrition14d.toJson(),
        'micronutrients7d': micronutrients7d.toJson(),
        'micronutrients14d': micronutrients14d.toJson(),
        'weightTrend': weightTrend.toJson(),
        'anthropometrics': anthropometrics.toJson(),
        'workouts': workouts.toJson(),
        'steps': steps.toJson(),
        'fastingAndNotes': fastingAndNotes.toJson(),
        'cooldowns': cooldowns.toJson(),
        'recent30dFoodIds': recent30dFoodIds.toList()..sort(),
        'recent30dFoodCategories': recent30dFoodCategories.toList()..sort(),
        'activeRepeatItemFoodIds': activeRepeatItemFoodIds.toList()..sort(),
        'customRecipeCount': customRecipeCount,
      };
}
