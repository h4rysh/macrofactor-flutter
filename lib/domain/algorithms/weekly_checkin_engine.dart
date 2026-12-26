import 'dart:math' as math;

import 'package:sique/domain/algorithms/day_intake_classifier.dart';
import 'package:sique/domain/algorithms/macro_allocation_service.dart';
import 'package:sique/domain/algorithms/weekly_checkin_helpers.dart';
import 'package:sique/domain/algorithms/weekly_program_builder.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/expenditure_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

export 'package:sique/domain/algorithms/weekly_checkin_helpers.dart'
    show AdjustmentStatus, CheckInRecommendation, DampedAdjustmentResult;

/// Weekly metabolic check-in evaluation engine (V1 & V2) and flux-damped
/// calorie adjustment operator.
class WeeklyCheckInEngine {
  const WeeklyCheckInEngine._();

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

    final gamma = 0.5 + (0.5 * kalmanConfidence.clamp(0.0, 1.0));
    var scaledDelta = rawDelta * gamma;

    var wasClamped = false;
    if (scaledDelta < -100.0) {
      scaledDelta = -100.0;
      wasClamped = true;
    } else if (scaledDelta > 150.0) {
      scaledDelta = 150.0;
      wasClamped = true;
    }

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

  /// Evaluates weekly check-in status (V1) and calculates new metabolic adjustments.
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

    final currentDay = DateTime(
      currentDate.year,
      currentDate.month,
      currentDate.day,
    );
    final lastDay = DateTime(
      currentProgram.lastCheckInDate.year,
      currentProgram.lastCheckInDate.month,
      currentProgram.lastCheckInDate.day,
    );
    final daysSinceCheckIn = currentDay.difference(lastDay).inDays;
    final isDue = daysSinceCheckIn >= 7;
    final daysUntilNext = isDue ? 0 : (7 - daysSinceCheckIn).clamp(0, 7);

    final rawTarget = MacroAllocationService.calculateDailyAverageCalories(
      profile: profile,
      expenditureKcal: currentExpenditureKcal,
      previousAvgCalories: currentProgram.dailyAverageCalories,
    );

    final damped = computeDampedAdjustment(
      currentAvgCalories: currentProgram.dailyAverageCalories,
      unconstrainedTargetCalories: rawTarget,
      kalmanConfidence: kalmanConfidence,
      calorieFloor: profile.calorieFloor,
      silentRecompActive: silentRecompActive,
    );

    final insight = WeeklyCheckInHelpers.resolveBaseInsight(
      profile: profile,
      damped: damped,
    );

    final suggestedProgram = WeeklyProgramBuilder.buildWeeklyProgram(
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
    final lastCheckInRaw =
        (cooldownLastCheckIn != null &&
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

    final partialExcludedCount =
        excludedPartialDaysCount ??
        driverSummary?.partialSuspectDaysCount ??
        math.max(
          0,
          snapshot.nutrition7d.loggedDays - snapshot.nutrition7d.completeDays,
        );

    final goalStartDate =
        snapshot.cooldowns.programCreatedAt ?? currentProgram.createdAt;
    final inGoalStartCooldown =
        snapshot.cooldowns.isIn14dGoalStartCooldown ||
        WeeklyCheckInHelpers.isWithin14Days(currentDay, goalStartDate);
    final inDietBreakOrRefeedCooldown =
        snapshot.cooldowns.isIn14dDietBreakOrRefeedCooldown ||
        WeeklyCheckInHelpers.isWithin14Days(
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
    final frozenProgramId =
        'prog_${currentDay.millisecondsSinceEpoch}_'
        '${fnv1a32FromParts([profile.id, snapshot.asOfDateStr, currentProgram.id])}';

    if (profile.programMode == ProgramMode.manual) {
      return _buildManualRecommendationV2(
        snapshot: snapshot,
        currentProgram: currentProgram,
        expenditureState: expenditureState,
        profile: profile,
        evalDate: evalDate,
        isDue: isDue,
        daysUntilNext: daysUntilNext,
        partialExcludedCount: partialExcludedCount,
        inGoalStartCooldown: inGoalStartCooldown,
        inDietBreakOrRefeedCooldown: inDietBreakOrRefeedCooldown,
        proposedChallenges: proposedChallenges,
        challengeSeed: challengeSeed,
      );
    }

    final velocity14dPct = snapshot.weightTrend.weeklyTrendVelocity14dPct;
    final lossVelocity14dPct = velocity14dPct != null ? -velocity14dPct : 0.0;
    final isCoached = profile.programMode == ProgramMode.coached;
    final isRapidFatLoss =
        isCoached &&
        profile.goalType == GoalType.fatLoss &&
        !inAny14dCooldown &&
        lossVelocity14dPct > 1.0;

    final protection = WeeklyCheckInHelpers.evaluateProteinAndRateProtection(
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
      final rawTarget = MacroAllocationService.calculateDailyAverageCalories(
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
      baseInsight = WeeklyCheckInHelpers.resolveBaseInsight(
        profile: profile,
        damped: damped,
      );
    }

    final activeWeekdays = snapshot.workouts.activeWeekdays7d
        .where((d) => d >= 1 && d <= 7)
        .toSet();
    final shouldOfferWorkoutSync =
        isCoached &&
        activeWeekdays.isNotEmpty &&
        activeWeekdays.length < 7 &&
        !WeeklyCheckInHelpers.sameIntSet(
          activeWeekdays,
          currentProgram.workoutDays,
        );
    final syncedWorkoutDays = shouldOfferWorkoutSync ? activeWeekdays : null;

    final overshootPct = snapshot.nutrition7d.weekendOvershootPct;
    final weekendDelta = snapshot.nutrition7d.weekendCalorieDelta;
    final shouldOfferWeekendShift =
        isCoached &&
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
          description:
              protection.proteinInsight ??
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

    final signalSummary = WeeklyCheckInHelpers.buildSignalSummary(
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

  static CheckInRecommendationV2 _buildManualRecommendationV2({
    required AllDataWeeklySnapshot snapshot,
    required WeeklyMacroProgram currentProgram,
    required ExpenditureState expenditureState,
    required UserProfile profile,
    required DateTime evalDate,
    required bool isDue,
    required int daysUntilNext,
    required int partialExcludedCount,
    required bool inGoalStartCooldown,
    required bool inDietBreakOrRefeedCooldown,
    required List<WeeklyChallengeModel> proposedChallenges,
    required int challengeSeed,
  }) {
    const manualInsight =
        'Manual mode active — your custom calorie & macro targets remain '
        'locked while expenditure and weekly challenges track on schedule.';
    final signalSummary = WeeklyCheckInHelpers.buildSignalSummary(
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
}
