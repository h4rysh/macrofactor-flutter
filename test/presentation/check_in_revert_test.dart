import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/coaching_engine.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/presentation/providers/app_providers.dart';

String _fmtDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void main() {
  group('Check-In V2 Persistence, Keep vs Accept, Manual Mode & Revert', () {
    late AppDatabase db;
    late DateTime now;
    late ProviderContainer container;

    setUp(() {
      db = AppDatabase.inMemory();
      now = DateTime(2026, 6, 15, 9, 0);
      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
      );
    });

    tearDown(() {
      container.dispose();
      db.close();
    });

    UserProfile seedCoachedScenario({
      String userId = 'default_user',
      ProgramMode mode = ProgramMode.coached,
      double weeklyRate = -1.0,
      ProteinPreference proteinPref = ProteinPreference.moderate,
      Set<String> allergies = const {'nuts', 'gluten'},
      bool withRapidLossAndSignals = true,
    }) {
      db.setUserId(userId);
      final programCreatedAt = now.subtract(const Duration(days: 30));
      final lastCheckInDate = now.subtract(const Duration(days: 7));

      final profile = UserProfile(
        id: 'usr_$userId',
        name: 'Athlete $userId',
        currentWeightKg: 75.0,
        targetWeightKg: 68.0,
        heightCm: 175.0,
        age: 29,
        isMale: true,
        goalType: GoalType.fatLoss,
        programMode: mode,
        weeklyRateOfChangePct: weeklyRate,
        proteinPreference: proteinPref,
        calorieFloor: 1400.0,
        baselineExpenditureKcal: 2500.0,
        distributionMode: 'even',
        allergies: allergies,
        customCalories: mode == ProgramMode.manual ? 2100.0 : null,
        customProteinGrams: mode == ProgramMode.manual ? 160.0 : null,
        customCarbsGrams: mode == ProgramMode.manual ? 210.0 : null,
        customFatGrams: mode == ProgramMode.manual ? 70.0 : null,
      );
      db.saveUserProfile(profile, userId: userId);

      final initialProgram = CoachingEngine.buildWeeklyProgram(
        profile: profile,
        expenditureKcal: 2500.0,
        style: MacroProgramStyle.balanced,
        allocationType: DayAllocationType.even,
        workoutDays: const {1, 3, 5},
        programStartDate: programCreatedAt,
        lastCheckInDate: lastCheckInDate,
      );
      db.saveCoachingProgram(initialProgram, userId: userId);

      if (withRapidLossAndSignals) {
        // 14-day rapid fat loss (> 1.0%/wk) -> triggers Protein Protection + -0.25%/wk softening
        for (int i = 21; i >= 0; i--) {
          final d = now.subtract(Duration(days: i));
          final dStr = _fmtDate(d);
          final wt = 78.5 - ((21 - i) * 0.16); // ~1.4%/wk loss
          db.insertWeightLog(dStr, wt, null);
        }
        // Food logs for trailing 7 days with weekend overshoot (>= 12% and >= 150 kcal)
        for (int i = 1; i <= 7; i++) {
          final d = now.subtract(Duration(days: i));
          final dStr = _fmtDate(d);
          final isWeekend = d.weekday >= 5;
          final cals = isWeekend ? 2200.0 : 1700.0;
          db.insertFoodLog(
            FoodLogEntry(
              id: 0,
              date: dStr,
              mealType: MealType.lunch,
              foodId: 1,
              foodName: 'Meal $i',
              servingQuantity: 1,
              unitName: 'bowl',
              gramWeight: 400,
              calories: cals,
              protein: 110.0,
              carbs: 200.0,
              fat: 60.0,
              fiber: 18.0,
              oilModifier: OilModifier.standard,
              loggedAt: DateTime(d.year, d.month, d.day, 13, 0),
            ),
          );
        }
      } else {
        db.insertWeightLog(_fmtDate(now), 75.0, null);
      }

      return db.getUserProfile(userId: userId)!;
    }

    List<WeeklyChallengeModel> seedPriorActiveChallenges({
      String userId = 'default_user',
    }) {
      final weekStart = now.subtract(const Duration(days: 7));
      final weekEnd = now;
      final c1 = WeeklyChallengeModel(
        id: 'prior_${userId}_1',
        userId: userId,
        type: ChallengeType.scaleCadence,
        title: 'Prior Scale Cadence',
        description: 'Weigh in 5 days',
        targetMetric: 'days_hit',
        targetValue: 5.0,
        currentValue: 2.0,
        unit: 'days',
        status: ChallengeStatus.active,
        weekStartDate: weekStart,
        weekEndDate: weekEnd,
        createdAt: weekStart,
      );
      final c2 = WeeklyChallengeModel(
        id: 'prior_${userId}_2',
        userId: userId,
        type: ChallengeType.fiberBuilder,
        title: 'Prior Fiber Builder',
        description: 'Hit 25g fiber 4 days',
        targetMetric: 'fiber:25',
        targetValue: 4.0,
        currentValue: 3.0,
        unit: 'days',
        status: ChallengeStatus.active,
        weekStartDate: weekStart,
        weekEndDate: weekEnd,
        createdAt: weekStart,
      );
      db.challengesDao.upsertChallenge(c1, userId: userId);
      db.challengesDao.upsertChallenge(c2, userId: userId);
      db.challengesDao.recordDailyProgress(
        c1.id,
        _fmtDate(now.subtract(const Duration(days: 5))),
        75.0,
        true,
        userId: userId,
      );
      return [c1, c2];
    }

    test(
      'applyCheckInV2 persists adapted MacroProgram, updated UserProfile, rollback JSONs, and proposedChallenges',
      () {
        final priorProfile = seedCoachedScenario();
        final priorProgram = db.getCoachingProgram()!;
        seedPriorActiveChallenges();

        // Bump epoch so providers initialize cleanly from seeded DB
        container.read(userDataEpochProvider.notifier).bump();

        final rec = container.read(checkInRecommendationV2Provider);
        expect(rec.isDue, isTrue);
        expect(rec.proteinProtectionEnabled, isTrue);
        expect(rec.deficitSoftened, isTrue);
        expect(rec.proposedChallenges, isNotEmpty);

        container.read(weeklyMacroProgramProvider.notifier).applyCheckInV2(rec);

        final updatedProgram = container.read(weeklyMacroProgramProvider);
        final persistedProgram = db.getCoachingProgram()!;
        expect(
          updatedProgram.dailyAverageCalories,
          equals(rec.suggestedProgram.dailyAverageCalories),
        );
        expect(
          persistedProgram.dailyAverageCalories,
          equals(rec.suggestedProgram.dailyAverageCalories),
        );
        expect(updatedProgram.lastCheckInDate, equals(now));

        final updatedProfile = container.read(userProfileProvider);
        final persistedProfile = db.getUserProfile()!;
        expect(
          updatedProfile.proteinPreference,
          equals(ProteinPreference.high),
        );
        expect(updatedProfile.weeklyRateOfChangePct, closeTo(-0.75, 1e-6));
        expect(
          updatedProfile.distributionMode,
          equals(rec.suggestedProfile.distributionMode),
        );
        expect(updatedProfile.allergies, equals(priorProfile.allergies));
        expect(persistedProfile, equals(updatedProfile));

        final history = container.read(coachingCheckInHistoryProvider);
        expect(history, hasLength(1));
        final savedCheckIn = history.first;
        expect(savedCheckIn.isAccepted, isTrue);
        expect(savedCheckIn.signalSummaryJson, isNotNull);
        expect(savedCheckIn.appliedModificationsJson, isNotNull);
        expect(savedCheckIn.previousProgramJson, isNotNull);
        expect(savedCheckIn.previousProfileJson, isNotNull);
        expect(savedCheckIn.previousChallengesJson, isNotNull);

        final decodedPrevProg = WeeklyMacroProgram.fromJson(
          jsonDecode(savedCheckIn.previousProgramJson!) as Map<String, dynamic>,
        );
        expect(
          decodedPrevProg.dailyAverageCalories,
          equals(priorProgram.dailyAverageCalories),
        );
        final decodedPrevProfile = UserProfile.fromJson(
          jsonDecode(savedCheckIn.previousProfileJson!) as Map<String, dynamic>,
        );
        expect(decodedPrevProfile, equals(priorProfile));

        final activeChallenges = db.challengesDao.getActiveChallenges();
        expect(
          activeChallenges.map((c) => c.id).toSet(),
          equals(rec.proposedChallenges.map((c) => c.id).toSet()),
        );
        expect(
          container.read(weeklyChallengesProvider).map((c) => c.id).toSet(),
          equals(rec.proposedChallenges.map((c) => c.id).toSet()),
        );

        final afterRec = container.read(checkInRecommendationV2Provider);
        expect(afterRec.isDue, isFalse);
        expect(afterRec.daysUntilNextCheckIn, equals(7));
      },
    );

    test(
      'declineCheckInV2 retains exact prior MacroProgram & UserProfile, rolls challenges, and sets isDue = false',
      () {
        final priorProfile = seedCoachedScenario();
        final priorProgram = db.getCoachingProgram()!;
        seedPriorActiveChallenges();
        container.read(userDataEpochProvider.notifier).bump();

        final rec = container.read(checkInRecommendationV2Provider);
        expect(rec.isDue, isTrue);
        expect(rec.proposedChallenges, isNotEmpty);

        container
            .read(weeklyMacroProgramProvider.notifier)
            .declineCheckInV2(rec);

        final afterProgram = container.read(weeklyMacroProgramProvider);
        expect(
          afterProgram.dailyAverageCalories,
          equals(priorProgram.dailyAverageCalories),
        );
        expect(afterProgram.days, equals(priorProgram.days));
        expect(
          afterProgram.allocationType,
          equals(priorProgram.allocationType),
        );
        expect(afterProgram.lastCheckInDate, equals(now));

        final afterProfile = container.read(userProfileProvider);
        expect(afterProfile, equals(priorProfile));
        expect(db.getUserProfile(), equals(priorProfile));

        final history = db.getCoachingCheckIns();
        expect(history, hasLength(1));
        expect(history.first.isAccepted, isFalse);
        expect(history.first.previousProgramJson, isNotNull);
        expect(history.first.previousProfileJson, isNotNull);
        expect(history.first.previousChallengesJson, isNotNull);

        final activeIds = db.challengesDao
            .getActiveChallenges()
            .map((c) => c.id)
            .toSet();
        expect(
          activeIds,
          equals(rec.proposedChallenges.map((c) => c.id).toSet()),
        );
        expect(container.read(checkInRecommendationV2Provider).isDue, isFalse);
      },
    );

    test(
      'Manual mode rolloverManualChallengesCheckIn rolls challenges without touching targets; skipManualChallengesCheckIn preserves challenges',
      () {
        final manualProfile = seedCoachedScenario(
          mode: ProgramMode.manual,
          withRapidLossAndSignals: false,
        );
        final priorProgram = db.getCoachingProgram()!;
        final priorChallenges = seedPriorActiveChallenges();
        container.read(userDataEpochProvider.notifier).bump();

        final rec = container.read(checkInRecommendationV2Provider);
        expect(rec.isDue, isTrue);
        expect(rec.isManualMode, isTrue);
        expect(rec.proposedChallenges, isNotEmpty);

        // 1. Roll Over Weekly Challenges
        container
            .read(weeklyMacroProgramProvider.notifier)
            .rolloverManualChallengesCheckIn(rec);

        expect(
          container.read(weeklyMacroProgramProvider).dailyAverageCalories,
          equals(priorProgram.dailyAverageCalories),
        );
        expect(
          container.read(weeklyMacroProgramProvider).days,
          equals(priorProgram.days),
        );
        expect(container.read(userProfileProvider), equals(manualProfile));
        expect(
          db.challengesDao.getActiveChallenges().map((c) => c.id).toSet(),
          equals(rec.proposedChallenges.map((c) => c.id).toSet()),
        );
        expect(container.read(checkInRecommendationV2Provider).isDue, isFalse);

        // Revert back so we can test Skip This Week cleanly
        expect(
          container
              .read(weeklyMacroProgramProvider.notifier)
              .revertLastCheckIn(),
          isTrue,
        );
        expect(container.read(checkInRecommendationV2Provider).isDue, isTrue);
        expect(
          db.challengesDao.getActiveChallenges().map((c) => c.id).toSet(),
          equals(priorChallenges.map((c) => c.id).toSet()),
        );

        // 2. Skip This Week
        final rec2 = container.read(checkInRecommendationV2Provider);
        container
            .read(weeklyMacroProgramProvider.notifier)
            .skipManualChallengesCheckIn(rec2);

        expect(
          container.read(weeklyMacroProgramProvider).dailyAverageCalories,
          equals(priorProgram.dailyAverageCalories),
        );
        expect(container.read(userProfileProvider), equals(manualProfile));
        expect(
          db.challengesDao.getActiveChallenges().map((c) => c.id).toSet(),
          equals(priorChallenges.map((c) => c.id).toSet()),
        );
        expect(container.read(checkInRecommendationV2Provider).isDue, isFalse);
        expect(db.getCoachingCheckIns().single.isAccepted, isFalse);
      },
    );

    test(
      'revertLastCheckIn after Accept restores exact pre-check-in program, profile, and prior challenges + progress, discarding new-week challenges',
      () {
        final priorProfile = seedCoachedScenario();
        final priorProgram = db.getCoachingProgram()!;
        final priorChallenges = seedPriorActiveChallenges();
        container.read(userDataEpochProvider.notifier).bump();

        final rec = container.read(checkInRecommendationV2Provider);
        container.read(weeklyMacroProgramProvider.notifier).applyCheckInV2(rec);

        // Simulate new-week challenge progress & completion before reverting
        final newChallenges = db.challengesDao.getActiveChallenges();
        expect(newChallenges, isNotEmpty);
        final newChId = newChallenges.first.id;
        db.challengesDao.recordDailyProgress(newChId, _fmtDate(now), 1.0, true);
        db.challengesDao.updateChallengeProgress(
          newChId,
          1.0,
          status: ChallengeStatus.completed,
          completedAt: now,
        );

        final reverted = container
            .read(weeklyMacroProgramProvider.notifier)
            .revertLastCheckIn();
        expect(reverted, isTrue);

        // Check-in row deleted & isDue returns true
        expect(db.getCoachingCheckIns(), isEmpty);
        expect(container.read(coachingCheckInHistoryProvider), isEmpty);
        expect(container.read(checkInRecommendationV2Provider).isDue, isTrue);

        // Exact program restored
        final restoredProgram = container.read(weeklyMacroProgramProvider);
        expect(restoredProgram.id, equals(priorProgram.id));
        expect(
          restoredProgram.dailyAverageCalories,
          equals(priorProgram.dailyAverageCalories),
        );
        expect(restoredProgram.days, equals(priorProgram.days));
        expect(
          restoredProgram.lastCheckInDate,
          equals(priorProgram.lastCheckInDate),
        );
        expect(
          db.getCoachingProgram()!.dailyAverageCalories,
          equals(priorProgram.dailyAverageCalories),
        );

        // Exact profile restored
        expect(container.read(userProfileProvider), equals(priorProfile));
        expect(db.getUserProfile(), equals(priorProfile));

        // Exact prior challenges + progress restored, new-week challenges discarded
        final restoredActive = db.challengesDao.getActiveChallenges();
        expect(
          restoredActive.map((c) => c.id).toSet(),
          equals(priorChallenges.map((c) => c.id).toSet()),
        );
        final restoredC1 = restoredActive.firstWhere(
          (c) => c.id == priorChallenges.first.id,
        );
        expect(restoredC1.currentValue, equals(2.0));
        expect(restoredC1.status, equals(ChallengeStatus.active));
        expect(
          db.challengesDao.getDailyCompletionDots(restoredC1),
          contains(true),
        );

        final providerChallenges = container.read(weeklyChallengesProvider);
        expect(
          providerChallenges.map((c) => c.id).toSet(),
          equals(priorChallenges.map((c) => c.id).toSet()),
        );
        expect(
          providerChallenges
              .firstWhere((c) => c.id == priorChallenges.first.id)
              .currentValue,
          equals(2.0),
        );

        // New-week challenge row & daily progress completely removed
        final leftoverNewRows = db.rawDb.select(
          'SELECT COUNT(*) AS cnt FROM weekly_challenges WHERE id = ?;',
          [newChId],
        );
        expect(leftoverNewRows.first['cnt'], equals(0));
        final leftoverProgressRows = db.rawDb.select(
          'SELECT COUNT(*) AS cnt FROM challenge_daily_progress WHERE challenge_id = ?;',
          [newChId],
        );
        expect(leftoverProgressRows.first['cnt'], equals(0));
      },
    );

    test(
      'revertLastCheckIn after Keep restores exact pre-check-in program, profile, and prior challenges + progress',
      () {
        final priorProfile = seedCoachedScenario();
        final priorProgram = db.getCoachingProgram()!;
        final priorChallenges = seedPriorActiveChallenges();
        container.read(userDataEpochProvider.notifier).bump();

        final rec = container.read(checkInRecommendationV2Provider);
        container
            .read(weeklyMacroProgramProvider.notifier)
            .declineCheckInV2(rec);
        expect(container.read(checkInRecommendationV2Provider).isDue, isFalse);

        final reverted = container
            .read(weeklyMacroProgramProvider.notifier)
            .revertLastCheckIn();
        expect(reverted, isTrue);

        expect(db.getCoachingCheckIns(), isEmpty);
        expect(container.read(checkInRecommendationV2Provider).isDue, isTrue);
        expect(
          container.read(weeklyMacroProgramProvider).lastCheckInDate,
          equals(priorProgram.lastCheckInDate),
        );
        expect(container.read(userProfileProvider), equals(priorProfile));
        final restoredActive = db.challengesDao.getActiveChallenges();
        expect(
          restoredActive.map((c) => c.id).toSet(),
          equals(priorChallenges.map((c) => c.id).toSet()),
        );
        expect(
          restoredActive
              .firstWhere((c) => c.id == priorChallenges.first.id)
              .currentValue,
          equals(2.0),
        );
      },
    );

    test(
      'revertLastCheckIn guards missing/corrupted snapshots and isolates tenants',
      () {
        // 1. Empty history -> false
        expect(
          container
              .read(weeklyMacroProgramProvider.notifier)
              .revertLastCheckIn(),
          isFalse,
        );

        // 2. Missing snapshot (legacy check-in) -> false without deleting row
        seedCoachedScenario(userId: 'tenant_a');
        container.read(userDataEpochProvider.notifier).bump();
        final legacyCheckIn = CoachingCheckIn(
          id: 'legacy_1',
          checkInDate: now,
          previousCalories: 2000,
          recommendedCalories: 1950,
          expenditureKcal: 2500,
          weightTrendKg: 75.0,
          isAccepted: true,
          statusNote: 'legacy',
          createdAt: now,
        );
        db.insertCoachingCheckIn(legacyCheckIn, userId: 'tenant_a');
        expect(
          container
              .read(weeklyMacroProgramProvider.notifier)
              .revertLastCheckIn(),
          isFalse,
        );
        expect(db.getCoachingCheckIns(userId: 'tenant_a'), hasLength(1));

        // 3. Corrupted snapshot JSON -> false without mutating DB
        db.insertCoachingCheckIn(
          CoachingCheckIn(
            id: 'corrupt_1',
            checkInDate: now.add(const Duration(days: 1)),
            previousCalories: 2000,
            recommendedCalories: 1950,
            expenditureKcal: 2500,
            weightTrendKg: 75.0,
            isAccepted: true,
            statusNote: 'corrupt',
            createdAt: now.add(const Duration(days: 1)),
            previousProgramJson: '{not-valid-json',
            previousProfileJson: '{}',
            previousChallengesJson: '[]',
          ),
          userId: 'tenant_a',
        );
        expect(
          container
              .read(weeklyMacroProgramProvider.notifier)
              .revertLastCheckIn(),
          isFalse,
        );
        expect(db.getCoachingCheckIns(userId: 'tenant_a'), hasLength(2));

        // Clean up legacy/corrupt rows for tenant_a and test multi-tenant isolation
        db.deleteCoachingCheckIn('legacy_1', userId: 'tenant_a');
        db.deleteCoachingCheckIn('corrupt_1', userId: 'tenant_a');

        // Apply check-in for tenant_a
        seedPriorActiveChallenges(userId: 'tenant_a');
        container.read(userDataEpochProvider.notifier).bump();
        final recA = container.read(checkInRecommendationV2Provider);
        container
            .read(weeklyMacroProgramProvider.notifier)
            .applyCheckInV2(recA);

        // Apply check-in for tenant_b
        final profileB = seedCoachedScenario(userId: 'tenant_b');
        final priorChallengesB = seedPriorActiveChallenges(userId: 'tenant_b');
        container.read(userDataEpochProvider.notifier).bump();
        final recB = container.read(checkInRecommendationV2Provider);
        container
            .read(weeklyMacroProgramProvider.notifier)
            .applyCheckInV2(recB);
        final programBAfter = db.getCoachingProgram(userId: 'tenant_b')!;
        final profileBAfter = db.getUserProfile(userId: 'tenant_b')!;
        final challengesBAfter = db.challengesDao.getActiveChallenges(
          userId: 'tenant_b',
        );

        // Switch back to tenant_a and revert
        db.setUserId('tenant_a');
        container.read(userDataEpochProvider.notifier).bump();
        expect(
          container
              .read(weeklyMacroProgramProvider.notifier)
              .revertLastCheckIn(),
          isTrue,
        );

        // tenant_a reverted, tenant_b completely untouched
        expect(db.getCoachingCheckIns(userId: 'tenant_a'), isEmpty);
        expect(db.getCoachingCheckIns(userId: 'tenant_b'), hasLength(1));
        expect(
          db.getCoachingProgram(userId: 'tenant_b')!.id,
          equals(programBAfter.id),
        );
        expect(db.getUserProfile(userId: 'tenant_b'), equals(profileBAfter));
        expect(profileBAfter.allergies, equals(profileB.allergies));
        expect(
          db.challengesDao
              .getActiveChallenges(userId: 'tenant_b')
              .map((c) => c.id)
              .toSet(),
          equals(challengesBAfter.map((c) => c.id).toSet()),
        );
        expect(
          db.challengesDao
              .getActiveChallenges(userId: 'tenant_b')
              .map((c) => c.id)
              .toSet()
              .intersection(priorChallengesB.map((c) => c.id).toSet()),
          isEmpty,
        );
      },
    );
  });
}
