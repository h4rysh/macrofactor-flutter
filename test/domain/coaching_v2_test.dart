import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sique/domain/algorithms/coaching_engine.dart';
import 'package:sique/domain/models/expenditure_models.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

String _fmtDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

ExpenditureState _makeExpenditure({
  required DateTime date,
  double expenditureKcal = 2500.0,
  double trendWeightKg = 75.0,
  double confidence = 0.90,
}) {
  return ExpenditureState(
    date: date,
    expenditureKcal: expenditureKcal,
    trendWeightKg: trendWeightKg,
    variance: 4000.0,
    weightVariance: 0.25,
    crossCovariance: 0.0,
    confidence: confidence,
    isPaused: false,
    unloggedDaysInWindow: 0,
  );
}

AllDataWeeklySnapshot _makeSnapshot({
  required DateTime asOfDate,
  required UserProfile profile,
  double? weeklyTrendVelocity14dPct = -0.70,
  double trendWeightKg = 75.0,
  int weighInCount7d = 6,
  int weighInCount14d = 12,
  double? proteinCompliancePct = 95.0,
  double? weekendOvershootPct = 5.0,
  double? weekendCalorieDelta = 80.0,
  int loggedDays7d = 7,
  int completeDays7d = 7,
  List<DailyNutritionRecord>? dailySignals21d,
  Set<int> activeWeekdays7d = const {1, 3, 5},
  int workoutCount7d = 3,
  double? bicepsDeltaCm,
  double? thighDeltaCm,
  bool silentRecompActive = false,
  DateTime? programCreatedAt,
  DateTime? lastDietBreakOrRefeedDate,
  bool isIn14dGoalStartCooldown = false,
  bool isIn14dDietBreakOrRefeedCooldown = false,
  double? avgSteps7d = 8200.0,
  double? avgSteps21d = 8000.0,
}) {
  return AllDataWeeklySnapshot(
    userId: profile.id,
    asOfDate: asOfDate,
    asOfDateStr: _fmtDate(asOfDate),
    hasProfile: true,
    dietType: profile.dietType,
    allergies: profile.allergies,
    goalType: profile.goalType,
    programMode: profile.programMode,
    isMale: profile.isMale,
    heightCm: profile.heightCm,
    currentWeightKg: profile.currentWeightKg,
    targetWeightKg: profile.targetWeightKg,
    weeklyRateOfChangePct: profile.weeklyRateOfChangePct,
    proteinPreference: profile.proteinPreference,
    distributionMode: profile.distributionMode,
    isInDietBreak: profile.isInDietBreak,
    reverseDietPacing: profile.reverseDietPacing,
    dailyAverageTargetKcal: 1881.0,
    proteinTargetG:
        profile.proteinPreference.gramsPerKg * profile.currentWeightKg,
    dailySignals21d: dailySignals21d ?? const [],
    nutrition7d: MacroAdherenceWindow(
      windowDays: 7,
      loggedDays: loggedDays7d,
      completeDays: completeDays7d,
      loggingAdherencePct: (loggedDays7d / 7.0) * 100.0,
      totalCalories: 1881.0 * loggedDays7d,
      totalProteinG: 150.0 * loggedDays7d,
      totalCarbsG: 190.0 * loggedDays7d,
      totalFatG: 58.0 * loggedDays7d,
      totalFiberG: 26.0 * loggedDays7d,
      avgCalories: 1881.0,
      avgProteinG: 150.0,
      avgCarbsG: 190.0,
      avgFatG: 58.0,
      avgFiberG: 26.0,
      proteinCompliancePct: proteinCompliancePct,
      weekdayLoggedDays: 4,
      weekendLoggedDays: 3,
      weekdayAvgCalories: 1840.0,
      weekendAvgCalories: weekendOvershootPct != null
          ? 1840.0 * (1.0 + (weekendOvershootPct / 100.0))
          : 1920.0,
      weekendCalorieDelta: weekendCalorieDelta,
      weekendOvershootPct: weekendOvershootPct,
      lateNightSnackDays: 0,
    ),
    nutrition14d: MacroAdherenceWindow(
      windowDays: 14,
      loggedDays: loggedDays7d * 2,
      completeDays: completeDays7d * 2,
      loggingAdherencePct: 100.0,
      totalCalories: 1881.0 * 14,
      totalProteinG: 150.0 * 14,
      totalCarbsG: 190.0 * 14,
      totalFatG: 58.0 * 14,
      totalFiberG: 26.0 * 14,
      avgCalories: 1881.0,
      avgProteinG: 150.0,
      avgCarbsG: 190.0,
      avgFatG: 58.0,
      avgFiberG: 26.0,
      proteinCompliancePct: proteinCompliancePct,
      weekdayLoggedDays: 8,
      weekendLoggedDays: 6,
      weekdayAvgCalories: 1840.0,
      weekendAvgCalories: 1920.0,
      weekendCalorieDelta: weekendCalorieDelta,
      weekendOvershootPct: weekendOvershootPct,
      lateNightSnackDays: 0,
    ),
    micronutrients7d: MicronutrientWindowSummary(
      windowDays: 7,
      loggedDays: loggedDays7d,
      meanCoveragePct: 85.0,
      nutrients: const [],
      topDeficits: const [],
      highSodiumDays: 0,
    ),
    micronutrients14d: MicronutrientWindowSummary(
      windowDays: 14,
      loggedDays: loggedDays7d * 2,
      meanCoveragePct: 85.0,
      nutrients: const [],
      topDeficits: const [],
      highSodiumDays: 0,
    ),
    weightTrend: WeightTrendSnapshot(
      latestScaleWeightKg: trendWeightKg,
      latestScaleWeightDate: _fmtDate(asOfDate),
      latestTrendWeightKg: trendWeightKg,
      trendWeight7dAgoKg: trendWeightKg + 0.5,
      trendWeight14dAgoKg: trendWeightKg + 1.0,
      trendDelta7dKg: -0.5,
      trendDelta14dKg: -1.0,
      trendChange7dPct: -0.66,
      trendChange14dPct: -1.33,
      weeklyTrendVelocity14dPct: weeklyTrendVelocity14dPct,
      weighInCount7d: weighInCount7d,
      weighInCount14d: weighInCount14d,
      weighInCount21d: 18,
    ),
    anthropometrics: AnthropometricsSnapshot(
      waistCm: 84.0,
      bicepsDeltaCm: bicepsDeltaCm,
      thighDeltaCm: thighDeltaCm,
      silentRecompActive: silentRecompActive,
    ),
    workouts: WorkoutWindowSnapshot(
      workoutCount7d: workoutCount7d,
      workoutDurationMinutes7d: workoutCount7d * 50,
      activeKcal7d: workoutCount7d * 320.0,
      workoutCount14d: workoutCount7d * 2,
      workoutDurationMinutes14d: workoutCount7d * 100,
      activeKcal14d: workoutCount7d * 640.0,
      workoutCount21d: workoutCount7d * 3,
      workoutDurationMinutes21d: workoutCount7d * 150,
      activeKcal21d: workoutCount7d * 960.0,
      sessions20MinPlus7d: workoutCount7d,
      distinctWorkoutDays7d: activeWeekdays7d.length,
      activeWeekdays7d: activeWeekdays7d,
      avgDailyActiveKcal7d: (workoutCount7d * 320.0) / 7.0,
      avgDailyActiveKcal21d: (workoutCount7d * 320.0) / 7.0,
      workoutLoadDelta7dVs21dKcal: 0.0,
    ),
    steps: StepsWindowSnapshot(
      daysWithSteps7d: avgSteps7d != null ? 7 : 0,
      daysWithSteps21d: avgSteps21d != null ? 21 : 0,
      avgSteps7d: avgSteps7d,
      avgSteps21d: avgSteps21d,
      hasStepSourceSwitch21d: false,
    ),
    fastingAndNotes: FastingAndNotesSnapshot(
      completedFasts7d: 0,
      completedFasts14d: 0,
      completed20hFasts7d: 0,
    ),
    cooldowns: CoachingCooldownSnapshot(
      programCreatedAt: programCreatedAt,
      lastDietBreakOrRefeedDate: lastDietBreakOrRefeedDate,
      isIn14dGoalStartCooldown: isIn14dGoalStartCooldown,
      isIn14dDietBreakOrRefeedCooldown: isIn14dDietBreakOrRefeedCooldown,
    ),
    customRecipeCount: 0,
  );
}

WeeklyChallengeModel _makeSampleChallenge(
  DateTime asOfDate, {
  String id = 'ch_1',
}) {
  return WeeklyChallengeModel(
    id: id,
    type: ChallengeType.proteinAnchor,
    title: 'Protein Anchor',
    description: 'Hit daily protein target on 5 days.',
    targetMetric: 'days_hit',
    targetValue: 5.0,
    unit: 'days',
    weekStartDate: asOfDate,
    weekEndDate: asOfDate.add(const Duration(days: 7)),
    createdAt: asOfDate,
    templateId: 'hab_protein_anchor',
    ruleKind: 'habit',
  );
}

void main() {
  final asOf = DateTime(2026, 12, 6);

  group(
    'CoachingEngine.evaluateWeeklyCheckInV2 - Protein Protection & Rate Softening',
    () {
      test(
        '75 kg user losing >1%/wk (14d) at -0.75%/wk softens rate by -0.25%/wk, derives ~+206 kcal/day, and bumps protein tier',
        () {
          const profile = UserProfile(
            id: 'u_75',
            name: 'Aarav',
            currentWeightKg: 75.0,
            targetWeightKg: 68.0,
            heightCm: 176.0,
            age: 29,
            isMale: true,
            goalType: GoalType.fatLoss,
            programMode: ProgramMode.coached,
            weeklyRateOfChangePct: -0.75,
            proteinPreference: ProteinPreference.high,
            calorieFloor: 1400.0,
            baselineExpenditureKcal: 2500.0,
          );

          final goalStart = asOf.subtract(const Duration(days: 28));
          final program = CoachingEngine.buildWeeklyProgram(
            profile: profile,
            expenditureKcal: 2500.0,
            style: MacroProgramStyle.balanced,
            allocationType: DayAllocationType.even,
            workoutDays: const {1, 3, 5},
            programStartDate: goalStart,
            lastCheckInDate: asOf.subtract(const Duration(days: 7)),
          );
          expect(program.dailyAverageCalories, 1881.0);

          final snapshot = _makeSnapshot(
            asOfDate: asOf,
            profile: profile,
            weeklyTrendVelocity14dPct: -1.25,
            programCreatedAt: goalStart,
          );

          final rec = CoachingEngine.evaluateWeeklyCheckInV2(
            snapshot: snapshot,
            currentProgram: program,
            expenditureState: _makeExpenditure(
              date: asOf,
              expenditureKcal: 2500.0,
            ),
            profile: profile,
            proposedChallenges: [_makeSampleChallenge(asOf)],
            currentDate: asOf,
          );

          expect(rec.isDue, isTrue);
          expect(rec.daysUntilNextCheckIn, 0);
          expect(rec.deficitSoftened, isTrue);
          expect(rec.rateFloorGuardTriggered, isFalse);
          expect(rec.intakeWeightDisagreementNotice, isNull);

          // Rate softens -0.75% -> -0.50%, protein steps up High -> Extra High
          expect(
            rec.suggestedProfile.weeklyRateOfChangePct,
            closeTo(-0.50, 0.001),
          );
          expect(
            rec.suggestedProfile.proteinPreference,
            ProteinPreference.extraHigh,
          );

          // Relaxing +150 kcal ramp clamp: 75kg * 0.0025 * 1100 = +206.25 kcal/day
          // 2500 - 412.5 = 2087.5 -> 2088.0 (delta = +207 kcal from 1881)
          final expectedCalories = CoachingEngine.calculateDailyAverageCalories(
            profile: rec.suggestedProfile,
            expenditureKcal: 2500.0,
          );
          expect(rec.recommendedAverageCalories, expectedCalories);
          expect(rec.suggestedProgram.dailyAverageCalories, expectedCalories);
          expect(rec.calorieDelta, closeTo(206.25, 2.0));
          expect(rec.metabolicInsight.toLowerCase(), contains('0.25%'));
        },
      );

      test(
        'weeklyRateOfChangePct <= 0.5 with 14d loss > 1%/wk keeps rate & calories unchanged and emits disagreement notice',
        () {
          const profile = UserProfile(
            id: 'u_floor',
            name: 'Meera',
            currentWeightKg: 75.0,
            targetWeightKg: 68.0,
            heightCm: 168.0,
            age: 31,
            isMale: false,
            goalType: GoalType.fatLoss,
            programMode: ProgramMode.coached,
            weeklyRateOfChangePct: -0.50,
            proteinPreference: ProteinPreference.high,
            calorieFloor: 1300.0,
            baselineExpenditureKcal: 2500.0,
          );

          final goalStart = asOf.subtract(const Duration(days: 28));
          final program = CoachingEngine.buildWeeklyProgram(
            profile: profile,
            expenditureKcal: 2500.0,
            style: MacroProgramStyle.balanced,
            allocationType: DayAllocationType.even,
            workoutDays: const {1, 3, 5},
            programStartDate: goalStart,
            lastCheckInDate: asOf.subtract(const Duration(days: 7)),
          );

          final snapshot = _makeSnapshot(
            asOfDate: asOf,
            profile: profile,
            weeklyTrendVelocity14dPct: -1.30,
            programCreatedAt: goalStart,
          );

          final rec = CoachingEngine.evaluateWeeklyCheckInV2(
            snapshot: snapshot,
            currentProgram: program,
            expenditureState: _makeExpenditure(
              date: asOf,
              expenditureKcal: 2450.0,
            ),
            profile: profile,
            currentDate: asOf,
          );

          expect(rec.isDue, isTrue);
          expect(rec.deficitSoftened, isFalse);
          expect(rec.rateFloorGuardTriggered, isTrue);
          expect(
            rec.suggestedProfile.weeklyRateOfChangePct,
            closeTo(-0.50, 0.001),
          );
          expect(rec.recommendedAverageCalories, program.dailyAverageCalories);
          expect(
            rec.suggestedProgram.dailyAverageCalories,
            program.dailyAverageCalories,
          );
          expect(rec.calorieDelta, 0.0);
          expect(rec.intakeWeightDisagreementNotice, isNotNull);
          expect(
            rec.intakeWeightDisagreementNotice,
            contains('Intake and weight trend disagree'),
          );
        },
      );
    },
  );

  group('CoachingEngine.evaluateWeeklyCheckInV2 - 14d Cooldowns', () {
    const profile = UserProfile(
      id: 'u_cool',
      name: 'Rohan',
      currentWeightKg: 75.0,
      targetWeightKg: 68.0,
      heightCm: 176.0,
      age: 29,
      isMale: true,
      goalType: GoalType.fatLoss,
      programMode: ProgramMode.coached,
      weeklyRateOfChangePct: -0.75,
      proteinPreference: ProteinPreference.high,
      calorieFloor: 1400.0,
      baselineExpenditureKcal: 2500.0,
    );

    test(
      '14d goal-start cooldown blocks deficit softening and disagreement notice',
      () {
        final goalStart = asOf.subtract(const Duration(days: 10));
        final program = CoachingEngine.buildWeeklyProgram(
          profile: profile,
          expenditureKcal: 2500.0,
          style: MacroProgramStyle.balanced,
          allocationType: DayAllocationType.even,
          workoutDays: const {1, 3, 5},
          programStartDate: goalStart,
          lastCheckInDate: asOf.subtract(const Duration(days: 7)),
        );

        final snapshot = _makeSnapshot(
          asOfDate: asOf,
          profile: profile,
          weeklyTrendVelocity14dPct: -1.40,
          programCreatedAt: goalStart,
          isIn14dGoalStartCooldown: true,
        );

        final rec = CoachingEngine.evaluateWeeklyCheckInV2(
          snapshot: snapshot,
          currentProgram: program,
          expenditureState: _makeExpenditure(
            date: asOf,
            expenditureKcal: 2500.0,
          ),
          profile: profile,
          currentDate: asOf,
        );

        expect(rec.deficitSoftened, isFalse);
        expect(rec.rateFloorGuardTriggered, isFalse);
        expect(rec.intakeWeightDisagreementNotice, isNull);
        expect(
          rec.suggestedProfile.weeklyRateOfChangePct,
          closeTo(-0.75, 0.001),
        );
        expect(rec.suggestedProfile.proteinPreference, ProteinPreference.high);
        expect(rec.recommendedAverageCalories, program.dailyAverageCalories);
      },
    );

    test(
      '14d post-Diet-Break / post-Refeed cooldown blocks deficit softening',
      () {
        final goalStart = asOf.subtract(const Duration(days: 40));
        final recentRefeed = asOf.subtract(const Duration(days: 9));
        final program = CoachingEngine.buildWeeklyProgram(
          profile: profile,
          expenditureKcal: 2500.0,
          style: MacroProgramStyle.balanced,
          allocationType: DayAllocationType.even,
          workoutDays: const {1, 3, 5},
          programStartDate: goalStart,
          lastCheckInDate: asOf.subtract(const Duration(days: 7)),
        );

        final snapshot = _makeSnapshot(
          asOfDate: asOf,
          profile: profile,
          weeklyTrendVelocity14dPct: -1.40,
          programCreatedAt: goalStart,
          lastDietBreakOrRefeedDate: recentRefeed,
          isIn14dDietBreakOrRefeedCooldown: true,
        );

        final rec = CoachingEngine.evaluateWeeklyCheckInV2(
          snapshot: snapshot,
          currentProgram: program,
          expenditureState: _makeExpenditure(
            date: asOf,
            expenditureKcal: 2500.0,
          ),
          profile: profile,
          currentDate: asOf,
        );

        expect(rec.deficitSoftened, isFalse);
        expect(rec.rateFloorGuardTriggered, isFalse);
        expect(rec.intakeWeightDisagreementNotice, isNull);
        expect(
          rec.suggestedProfile.weeklyRateOfChangePct,
          closeTo(-0.75, 0.001),
        );
        expect(rec.suggestedProfile.proteinPreference, ProteinPreference.high);
      },
    );

    test('14d cooldown also blocks disagreement notice when rate <= 0.5%', () {
      final lowRateProfile = profile.copyWith(weeklyRateOfChangePct: -0.50);
      final goalStart = asOf.subtract(const Duration(days: 7));
      final program = CoachingEngine.buildWeeklyProgram(
        profile: lowRateProfile,
        expenditureKcal: 2500.0,
        style: MacroProgramStyle.balanced,
        allocationType: DayAllocationType.even,
        workoutDays: const {1, 3, 5},
        programStartDate: goalStart,
        lastCheckInDate: asOf.subtract(const Duration(days: 7)),
      );

      final snapshot = _makeSnapshot(
        asOfDate: asOf,
        profile: lowRateProfile,
        weeklyTrendVelocity14dPct: -1.35,
        programCreatedAt: goalStart,
        isIn14dGoalStartCooldown: true,
      );

      final rec = CoachingEngine.evaluateWeeklyCheckInV2(
        snapshot: snapshot,
        currentProgram: program,
        expenditureState: _makeExpenditure(date: asOf, expenditureKcal: 2500.0),
        profile: lowRateProfile,
        currentDate: asOf,
      );

      expect(rec.rateFloorGuardTriggered, isFalse);
      expect(rec.intakeWeightDisagreementNotice, isNull);
    });
  });

  group('CoachingEngine.evaluateWeeklyCheckInV2 - Manual Mode', () {
    test(
      'Manual mode locks targets (calorieDelta == 0) while setting isDue == true at 7d',
      () {
        const manualProfile = UserProfile(
          id: 'u_manual',
          name: 'Kavya',
          currentWeightKg: 65.0,
          targetWeightKg: 62.0,
          heightCm: 164.0,
          age: 27,
          isMale: false,
          goalType: GoalType.fatLoss,
          programMode: ProgramMode.manual,
          weeklyRateOfChangePct: -0.50,
          proteinPreference: ProteinPreference.high,
          calorieFloor: 1200.0,
          baselineExpenditureKcal: 2100.0,
          customCalories: 1750.0,
          customProteinGrams: 140.0,
          customCarbsGrams: 170.0,
          customFatGrams: 56.0,
        );

        final goalStart = asOf.subtract(const Duration(days: 30));
        final program = CoachingEngine.buildWeeklyProgram(
          profile: manualProfile,
          expenditureKcal: 2100.0,
          style: MacroProgramStyle.balanced,
          allocationType: DayAllocationType.even,
          workoutDays: const {1, 3, 5},
          programStartDate: goalStart,
          lastCheckInDate: asOf.subtract(const Duration(days: 7)),
        );

        final challenges = [_makeSampleChallenge(asOf, id: 'manual_ch_1')];
        final snapshot = _makeSnapshot(
          asOfDate: asOf,
          profile: manualProfile,
          weeklyTrendVelocity14dPct: -1.40,
          programCreatedAt: goalStart,
        );

        final rec = CoachingEngine.evaluateWeeklyCheckInV2(
          snapshot: snapshot,
          currentProgram: program,
          expenditureState: _makeExpenditure(
            date: asOf,
            expenditureKcal: 2400.0,
          ),
          profile: manualProfile,
          proposedChallenges: challenges,
          currentDate: asOf,
        );

        expect(rec.isDue, isTrue);
        expect(rec.daysUntilNextCheckIn, 0);
        expect(rec.isManualMode, isTrue);
        expect(rec.calorieDelta, 0.0);
        expect(rec.recommendedAverageCalories, program.dailyAverageCalories);
        expect(
          rec.suggestedProgram.dailyAverageCalories,
          program.dailyAverageCalories,
        );
        expect(rec.suggestedProgram.days, program.days);
        expect(rec.suggestedProfile, manualProfile);
        expect(rec.proposedChallenges.map((c) => c.id), ['manual_ch_1']);
        expect(rec.availableModifications, isEmpty);
      },
    );
  });

  group('CheckInRecommendationV2.withModifications - Frozen Branch Recompute', () {
    test(
      'toggling Coached chips recomputes calories, macros, protein & distribution deterministically from frozen baseline',
      () {
        const profile = UserProfile(
          id: 'u_frozen',
          name: 'Vikram',
          currentWeightKg: 75.0,
          targetWeightKg: 68.0,
          heightCm: 178.0,
          age: 30,
          isMale: true,
          goalType: GoalType.fatLoss,
          programMode: ProgramMode.coached,
          weeklyRateOfChangePct: -0.75,
          proteinPreference: ProteinPreference.high,
          calorieFloor: 1400.0,
          baselineExpenditureKcal: 2500.0,
        );

        final goalStart = asOf.subtract(const Duration(days: 35));
        final program = CoachingEngine.buildWeeklyProgram(
          profile: profile,
          expenditureKcal: 2500.0,
          style: MacroProgramStyle.balanced,
          allocationType: DayAllocationType.even,
          workoutDays: const {1, 3, 5},
          programStartDate: goalStart,
          lastCheckInDate: asOf.subtract(const Duration(days: 7)),
        );

        final snapshot = _makeSnapshot(
          asOfDate: asOf,
          profile: profile,
          weeklyTrendVelocity14dPct: -1.25,
          weekendOvershootPct: 22.0,
          weekendCalorieDelta: 400.0,
          activeWeekdays7d: const {2, 4, 6},
          workoutCount7d: 3,
          programCreatedAt: goalStart,
        );

        final initial = CoachingEngine.evaluateWeeklyCheckInV2(
          snapshot: snapshot,
          currentProgram: program,
          expenditureState: _makeExpenditure(
            date: asOf,
            expenditureKcal: 2500.0,
          ),
          profile: profile,
          proposedChallenges: [_makeSampleChallenge(asOf)],
          currentDate: asOf,
        );

        expect(initial.proteinProtectionEnabled, isTrue);
        expect(initial.workoutSyncEnabled, isTrue);
        expect(initial.weekendShiftEnabled, isTrue);
        expect(initial.recommendedAverageCalories, 2088.0);
        expect(
          initial.suggestedProfile.weeklyRateOfChangePct,
          closeTo(-0.50, 0.001),
        );
        expect(
          initial.suggestedProfile.proteinPreference,
          ProteinPreference.extraHigh,
        );
        expect(
          initial.suggestedProgram.allocationType,
          DayAllocationType.weekendShift,
        );
        expect(initial.suggestedProgram.workoutDays, const {2, 4, 6});

        // Toggle proteinProtection OFF -> calories & rate revert to frozen unsoftened baseline (1881, -0.75%, high)
        final noProt = initial.withModifications(
          proteinProtectionEnabled: false,
        );
        expect(noProt.proteinProtectionEnabled, isFalse);
        expect(noProt.deficitSoftened, isFalse);
        expect(noProt.recommendedAverageCalories, 1881.0);
        expect(
          noProt.suggestedProfile.weeklyRateOfChangePct,
          closeTo(-0.75, 0.001),
        );
        expect(
          noProt.suggestedProfile.proteinPreference,
          ProteinPreference.high,
        );
        expect(noProt.suggestedProgram.dailyAverageCalories, 1881.0);

        // Toggle weekendShift OFF -> allocation switches to shiftedWorkout (since workoutSync is ON)
        final workoutOnly = noProt.withModifications(
          weekendShiftEnabled: false,
        );
        expect(workoutOnly.weekendShiftEnabled, isFalse);
        expect(workoutOnly.workoutSyncEnabled, isTrue);
        expect(
          workoutOnly.suggestedProgram.allocationType,
          DayAllocationType.shiftedWorkout,
        );
        expect(workoutOnly.suggestedProgram.workoutDays, const {2, 4, 6});

        // Toggle workoutSync OFF too -> reverts to even allocation & original workoutDays {1,3,5}
        final allOff = workoutOnly.withModifications(workoutSyncEnabled: false);
        expect(allOff.suggestedProgram.allocationType, DayAllocationType.even);
        expect(allOff.suggestedProgram.workoutDays, const {1, 3, 5});

        // Toggle everything back ON -> identical to initial frozen recommendation
        final restored = allOff.withModifications(
          proteinProtectionEnabled: true,
          workoutSyncEnabled: true,
          weekendShiftEnabled: true,
        );
        expect(
          restored.recommendedAverageCalories,
          initial.recommendedAverageCalories,
        );
        expect(restored.suggestedProfile, initial.suggestedProfile);
        expect(restored.suggestedProgram.days, initial.suggestedProgram.days);
        expect(restored.suggestedProgram.id, initial.suggestedProgram.id);
      },
    );

    test(
      '<= 0.5%/wk rate floor guard stays respected across all chip toggles',
      () {
        const profile = UserProfile(
          id: 'u_floor_toggle',
          name: 'Ananya',
          currentWeightKg: 75.0,
          targetWeightKg: 68.0,
          heightCm: 165.0,
          age: 28,
          isMale: false,
          goalType: GoalType.fatLoss,
          programMode: ProgramMode.coached,
          weeklyRateOfChangePct: -0.50,
          proteinPreference:
              ProteinPreference.moderate, // < 2.0 g/kg -> can bump to high
          calorieFloor: 1300.0,
          baselineExpenditureKcal: 2500.0,
        );

        final goalStart = asOf.subtract(const Duration(days: 30));
        final program = CoachingEngine.buildWeeklyProgram(
          profile: profile,
          expenditureKcal: 2500.0,
          style: MacroProgramStyle.balanced,
          allocationType: DayAllocationType.even,
          workoutDays: const {1, 3, 5},
          programStartDate: goalStart,
          lastCheckInDate: asOf.subtract(const Duration(days: 7)),
        );

        final snapshot = _makeSnapshot(
          asOfDate: asOf,
          profile: profile,
          weeklyTrendVelocity14dPct: -1.30,
          weekendOvershootPct: 20.0,
          weekendCalorieDelta: 350.0,
          programCreatedAt: goalStart,
        );

        final initial = CoachingEngine.evaluateWeeklyCheckInV2(
          snapshot: snapshot,
          currentProgram: program,
          expenditureState: _makeExpenditure(
            date: asOf,
            expenditureKcal: 2500.0,
          ),
          profile: profile,
          currentDate: asOf,
        );

        expect(initial.rateFloorGuardTriggered, isTrue);
        expect(
          initial.recommendedAverageCalories,
          program.dailyAverageCalories,
        );
        expect(
          initial.suggestedProfile.weeklyRateOfChangePct,
          closeTo(-0.50, 0.001),
        );
        expect(
          initial.suggestedProfile.proteinPreference,
          ProteinPreference.high,
        );
        expect(
          initial.intakeWeightDisagreementNotice,
          contains('Intake and weight trend disagree'),
        );

        final toggledOff = initial.withModifications(
          proteinProtectionEnabled: false,
          weekendShiftEnabled: false,
        );
        expect(
          toggledOff.recommendedAverageCalories,
          program.dailyAverageCalories,
        );
        expect(
          toggledOff.suggestedProfile.weeklyRateOfChangePct,
          closeTo(-0.50, 0.001),
        );
        expect(
          toggledOff.suggestedProfile.proteinPreference,
          ProteinPreference.moderate,
        );
        expect(
          toggledOff.intakeWeightDisagreementNotice,
          contains('Intake and weight trend disagree'),
        );
      },
    );
  });

  group('Determinism & Audit Serialization', () {
    test(
      'fnv1a32 is deterministic and signal/mod JSON omit sleep, water & fatigue',
      () {
        expect(
          fnv1a32('user_1|2026-12-06|prog_1'),
          fnv1a32('user_1|2026-12-06|prog_1'),
        );
        expect(
          fnv1a32('user_1|2026-12-06|prog_1'),
          isNot(fnv1a32('user_2|2026-12-06|prog_1')),
        );

        const profile = UserProfile(
          id: 'u_json',
          name: 'Dev',
          currentWeightKg: 75.0,
          targetWeightKg: 70.0,
          heightCm: 175.0,
          age: 30,
          isMale: true,
          goalType: GoalType.fatLoss,
          programMode: ProgramMode.coached,
          weeklyRateOfChangePct: -0.75,
          proteinPreference: ProteinPreference.high,
          calorieFloor: 1400.0,
          baselineExpenditureKcal: 2500.0,
        );
        final goalStart = asOf.subtract(const Duration(days: 28));
        final program = CoachingEngine.buildWeeklyProgram(
          profile: profile,
          expenditureKcal: 2500.0,
          style: MacroProgramStyle.balanced,
          allocationType: DayAllocationType.even,
          workoutDays: const {1, 3, 5},
          programStartDate: goalStart,
          lastCheckInDate: asOf.subtract(const Duration(days: 7)),
        );
        final snapshot = _makeSnapshot(
          asOfDate: asOf,
          profile: profile,
          weeklyTrendVelocity14dPct: -1.25,
          programCreatedAt: goalStart,
        );

        final rec = CoachingEngine.evaluateWeeklyCheckInV2(
          snapshot: snapshot,
          currentProgram: program,
          expenditureState: _makeExpenditure(
            date: asOf,
            expenditureKcal: 2500.0,
          ),
          profile: profile,
          proposedChallenges: [_makeSampleChallenge(asOf)],
          currentDate: asOf,
        );

        final sigJson = rec.toSignalSummaryJson();
        final modJson = rec.toAppliedModificationsJson();
        expect(() => jsonDecode(sigJson), returnsNormally);
        expect(() => jsonDecode(modJson), returnsNormally);

        final combinedLower = (sigJson + modJson).toLowerCase();
        expect(combinedLower, isNot(contains('sleep')));
        expect(combinedLower, isNot(contains('water')));
        expect(combinedLower, isNot(contains('hydration')));
        expect(combinedLower, isNot(contains('fatigue')));
      },
    );
  });

  group('CoachingEngine.evaluateWeeklyCheckInV2 - Additional Guards & Signals', () {
    test(
      'not due when daysSinceCheckIn < 7 in both Coached and Manual modes',
      () {
        const coachedProfile = UserProfile(
          id: 'u_not_due',
          name: 'Sana',
          currentWeightKg: 70.0,
          targetWeightKg: 65.0,
          heightCm: 168.0,
          age: 29,
          isMale: false,
          goalType: GoalType.fatLoss,
          programMode: ProgramMode.coached,
          weeklyRateOfChangePct: -0.50,
          proteinPreference: ProteinPreference.high,
          calorieFloor: 1300.0,
          baselineExpenditureKcal: 2200.0,
        );
        final program = CoachingEngine.buildWeeklyProgram(
          profile: coachedProfile,
          expenditureKcal: 2200.0,
          style: MacroProgramStyle.balanced,
          allocationType: DayAllocationType.even,
          workoutDays: const {1, 3, 5},
          programStartDate: asOf.subtract(const Duration(days: 28)),
          lastCheckInDate: asOf.subtract(const Duration(days: 3)),
        );
        final snapshot = _makeSnapshot(
          asOfDate: asOf,
          profile: coachedProfile,
          weeklyTrendVelocity14dPct: -0.50,
          programCreatedAt: asOf.subtract(const Duration(days: 28)),
        );

        final coachedRec = CoachingEngine.evaluateWeeklyCheckInV2(
          snapshot: snapshot,
          currentProgram: program,
          expenditureState: _makeExpenditure(
            date: asOf,
            expenditureKcal: 2200.0,
          ),
          profile: coachedProfile,
          currentDate: asOf,
        );
        expect(coachedRec.isDue, isFalse);
        expect(coachedRec.daysUntilNextCheckIn, 4);

        final manualProfile = coachedProfile.copyWith(
          programMode: ProgramMode.manual,
        );
        final manualRec = CoachingEngine.evaluateWeeklyCheckInV2(
          snapshot: snapshot,
          currentProgram: program,
          expenditureState: _makeExpenditure(
            date: asOf,
            expenditureKcal: 2200.0,
          ),
          profile: manualProfile,
          currentDate: asOf,
        );
        expect(manualRec.isDue, isFalse);
        expect(manualRec.daysUntilNextCheckIn, 4);
        expect(manualRec.calorieDelta, 0.0);
      },
    );

    test(
      'low protein compliance (<85%) or limb dip at <=1%/wk steps protein tier alone without softening deficit',
      () {
        const profile = UserProfile(
          id: 'u_prot_only',
          name: 'Kabir',
          currentWeightKg: 75.0,
          targetWeightKg: 70.0,
          heightCm: 175.0,
          age: 30,
          isMale: true,
          goalType: GoalType.fatLoss,
          programMode: ProgramMode.coached,
          weeklyRateOfChangePct: -0.75,
          proteinPreference: ProteinPreference.moderate,
          calorieFloor: 1400.0,
          baselineExpenditureKcal: 2500.0,
        );
        final goalStart = asOf.subtract(const Duration(days: 28));
        final program = CoachingEngine.buildWeeklyProgram(
          profile: profile,
          expenditureKcal: 2500.0,
          style: MacroProgramStyle.balanced,
          allocationType: DayAllocationType.even,
          workoutDays: const {1, 3, 5},
          programStartDate: goalStart,
          lastCheckInDate: asOf.subtract(const Duration(days: 7)),
        );
        final snapshot = _makeSnapshot(
          asOfDate: asOf,
          profile: profile,
          weeklyTrendVelocity14dPct: -0.75,
          proteinCompliancePct: 78.0,
          bicepsDeltaCm: -0.4,
          programCreatedAt: goalStart,
        );

        final rec = CoachingEngine.evaluateWeeklyCheckInV2(
          snapshot: snapshot,
          currentProgram: program,
          expenditureState: _makeExpenditure(
            date: asOf,
            expenditureKcal: 2500.0,
          ),
          profile: profile,
          currentDate: asOf,
        );

        expect(rec.deficitSoftened, isFalse);
        expect(rec.rateFloorGuardTriggered, isFalse);
        expect(rec.proteinProtectionEnabled, isTrue);
        expect(rec.suggestedProfile.proteinPreference, ProteinPreference.high);
        expect(
          rec.suggestedProfile.weeklyRateOfChangePct,
          closeTo(-0.75, 0.001),
        );
        expect(rec.recommendedAverageCalories, program.dailyAverageCalories);

        final toggledOff = rec.withModifications(
          proteinProtectionEnabled: false,
        );
        expect(
          toggledOff.suggestedProfile.proteinPreference,
          ProteinPreference.moderate,
        );
      },
    );

    test(
      'extraHigh protein still softens deficit (-0.75 -> -0.50) and derives softened calories',
      () {
        const profile = UserProfile(
          id: 'u_extra_high',
          name: 'Arjun',
          currentWeightKg: 75.0,
          targetWeightKg: 68.0,
          heightCm: 176.0,
          age: 29,
          isMale: true,
          goalType: GoalType.fatLoss,
          programMode: ProgramMode.coached,
          weeklyRateOfChangePct: -0.75,
          proteinPreference: ProteinPreference.extraHigh,
          calorieFloor: 1400.0,
          baselineExpenditureKcal: 2500.0,
        );
        final goalStart = asOf.subtract(const Duration(days: 30));
        final program = CoachingEngine.buildWeeklyProgram(
          profile: profile,
          expenditureKcal: 2500.0,
          style: MacroProgramStyle.balanced,
          allocationType: DayAllocationType.even,
          workoutDays: const {1, 3, 5},
          programStartDate: goalStart,
          lastCheckInDate: asOf.subtract(const Duration(days: 7)),
        );
        final snapshot = _makeSnapshot(
          asOfDate: asOf,
          profile: profile,
          weeklyTrendVelocity14dPct: -1.30,
          programCreatedAt: goalStart,
        );

        final rec = CoachingEngine.evaluateWeeklyCheckInV2(
          snapshot: snapshot,
          currentProgram: program,
          expenditureState: _makeExpenditure(
            date: asOf,
            expenditureKcal: 2500.0,
          ),
          profile: profile,
          currentDate: asOf,
        );

        expect(rec.deficitSoftened, isTrue);
        expect(
          rec.suggestedProfile.weeklyRateOfChangePct,
          closeTo(-0.50, 0.001),
        );
        expect(
          rec.suggestedProfile.proteinPreference,
          ProteinPreference.extraHigh,
        );
        expect(rec.recommendedAverageCalories, 2088.0);
      },
    );

    test(
      'maintenance/muscleGain goals do not trigger fat-loss deficit softening and excluded partial days propagate',
      () {
        const gainProfile = UserProfile(
          id: 'u_gain',
          name: 'Riya',
          currentWeightKg: 60.0,
          targetWeightKg: 64.0,
          heightCm: 165.0,
          age: 25,
          isMale: false,
          goalType: GoalType.muscleGain,
          programMode: ProgramMode.coached,
          weeklyRateOfChangePct: 0.25,
          proteinPreference: ProteinPreference.high,
          calorieFloor: 1300.0,
          baselineExpenditureKcal: 2100.0,
        );
        final goalStart = asOf.subtract(const Duration(days: 30));
        final program = CoachingEngine.buildWeeklyProgram(
          profile: gainProfile,
          expenditureKcal: 2100.0,
          style: MacroProgramStyle.balanced,
          allocationType: DayAllocationType.even,
          workoutDays: const {1, 3, 5},
          programStartDate: goalStart,
          lastCheckInDate: asOf.subtract(const Duration(days: 7)),
        );
        final snapshot = _makeSnapshot(
          asOfDate: asOf,
          profile: gainProfile,
          weeklyTrendVelocity14dPct: -1.20,
          loggedDays7d: 7,
          completeDays7d: 5,
          programCreatedAt: goalStart,
        );

        final rec = CoachingEngine.evaluateWeeklyCheckInV2(
          snapshot: snapshot,
          currentProgram: program,
          expenditureState: _makeExpenditure(
            date: asOf,
            expenditureKcal: 2100.0,
            trendWeightKg: 60.0,
          ),
          profile: gainProfile,
          currentDate: asOf,
        );

        expect(rec.deficitSoftened, isFalse);
        expect(rec.rateFloorGuardTriggered, isFalse);
        expect(rec.excludedPartialDaysCount, 2);
        expect(rec.signalSummary.excludedPartialDaysCount, 2);
      },
    );
  });
}
