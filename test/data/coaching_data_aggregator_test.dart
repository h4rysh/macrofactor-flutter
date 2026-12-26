import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/local/coaching_data_aggregator.dart';
import 'package:sique/domain/algorithms/coaching_engine.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/body_measurement_entry.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/lifestyle_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/domain/models/workout_session.dart';

String _fmt(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

FoodItem _makeFood({
  required int id,
  required String name,
  String category = 'Dals & Lentils',
  double calories = 150,
  double protein = 10,
  double carbs = 20,
  double fat = 3,
  double fiber = 5,
}) {
  return FoodItem(
    id: id,
    uuid: 'uuid_$id',
    name: name,
    category: category,
    region: 'Pan-India',
    caloriesPer100g: calories,
    proteinPer100g: protein,
    carbsPer100g: carbs,
    fatPer100g: fat,
    fiberPer100g: fiber,
    iconSvg: 'i01.svg',
    source: 'ICMR-NIN IFCT 2017',
    aliases: name.toLowerCase(),
  );
}

FoodLogEntry _makeLog({
  required DateTime day,
  int hour = 13,
  MealType mealType = MealType.lunch,
  required int foodId,
  required String foodName,
  double gramWeight = 100,
  double calories = 400,
  double protein = 30,
  double carbs = 45,
  double fat = 10,
  double fiber = 8,
  OilModifier oilModifier = OilModifier.standard,
}) {
  return FoodLogEntry(
    date: _fmt(day),
    mealType: mealType,
    foodId: foodId,
    foodName: foodName,
    servingQuantity: 1,
    unitName: '100g',
    gramWeight: gramWeight,
    calories: calories,
    protein: protein,
    carbs: carbs,
    fat: fat,
    fiber: fiber,
    oilModifier: oilModifier,
    loggedAt: DateTime(day.year, day.month, day.day, hour, 15),
  );
}

UserProfile _makeProfile({
  String id = 'user_a',
  bool isMale = true,
  String dietType = 'pure_veg',
  Set<String> allergies = const {'nuts'},
  GoalType goalType = GoalType.fatLoss,
  double weeklyRateOfChangePct = 0.75,
  bool isInDietBreak = false,
}) {
  return UserProfile(
    id: id,
    name: 'Test Athlete',
    currentWeightKg: 75.0,
    targetWeightKg: 70.0,
    heightCm: 175.0,
    age: 30,
    isMale: isMale,
    goalType: goalType,
    programMode: ProgramMode.coached,
    weeklyRateOfChangePct: weeklyRateOfChangePct,
    proteinPreference: ProteinPreference.high,
    calorieFloor: 1400.0,
    baselineExpenditureKcal: 2400.0,
    dietType: dietType,
    allergies: allergies,
    isInDietBreak: isInDietBreak,
  );
}

void _collectKeysRecursive(Object? node, List<String> out) {
  if (node is Map) {
    for (final entry in node.entries) {
      out.add(entry.key.toString().toLowerCase());
      _collectKeysRecursive(entry.value, out);
    }
  } else if (node is Iterable) {
    for (final item in node) {
      _collectKeysRecursive(item, out);
    }
  }
}

void main() {
  late AppDatabase db;
  late CoachingDataAggregator aggregator;

  setUp(() {
    db = AppDatabase.inMemory();
    aggregator = CoachingDataAggregator(db);
  });

  tearDown(() {
    db.close();
  });

  group('CoachingDataAggregator', () {
    test('handles completely empty database gracefully', () {
      final asOf = DateTime(2026, 12, 6);
      final AllDataWeeklySnapshot snap = aggregator.aggregate(
        userId: 'new_user',
        asOfDate: asOf,
      );

      expect(snap.userId, 'new_user');
      expect(snap.asOfDateStr, '2026-12-06');
      expect(snap.hasProfile, isFalse);
      expect(snap.dietType, 'standard');
      expect(snap.allergies, isEmpty);
      expect(snap.dailySignals21d.length, 21);
      expect(snap.nutrition7d.loggedDays, 0);
      expect(snap.nutrition14d.loggedDays, 0);
      expect(snap.nutrition7d.avgCalories, 0.0);
      expect(snap.micronutrients7d.nutrients.length, 36);
      expect(snap.micronutrients14d.nutrients.length, 36);
      expect(snap.micronutrients7d.topDeficits, isEmpty);
      expect(snap.weightTrend.latestScaleWeightKg, isNull);
      expect(snap.anthropometrics.latest, isNull);
      expect(snap.workouts.activeKcal7d, 0.0);
      expect(snap.workouts.workoutCount7d, 0);
      expect(snap.steps.avgSteps7d, isNull);
      expect(snap.steps.medianSteps21d, isNull);
      expect(snap.cooldowns.isIn14dGoalStartCooldown, isFalse);
      expect(snap.cooldowns.isIn14dDietBreakOrRefeedCooldown, isFalse);
    });

    test('handles sparse Day 1..3 new user without division by zero', () {
      final asOf = DateTime(2026, 12, 6);
      db.setUserId('sparse_u');
      db.saveUserProfile(_makeProfile(id: 'sparse_u'));
      db.insertFood(_makeFood(id: 101, name: 'Moong Dal'));
      db.insertFoodLog(
        _makeLog(
          day: asOf.subtract(const Duration(days: 1)),
          foodId: 101,
          foodName: 'Moong Dal',
          calories: 500,
          protein: 25,
          fiber: 10,
        ),
      );
      db.insertWeightLog(
        _fmt(asOf.subtract(const Duration(days: 1))),
        74.8,
        null,
      );

      final snap = aggregator.aggregate(userId: 'sparse_u', asOfDate: asOf);

      expect(snap.hasProfile, isTrue);
      expect(snap.dietType, 'pure_veg');
      expect(snap.allergies, {'nuts'});
      expect(snap.nutrition7d.loggedDays, 1);
      expect(snap.nutrition7d.avgCalories, closeTo(500.0, 0.01));
      expect(snap.nutrition7d.loggingAdherencePct, closeTo(100.0 / 7.0, 0.01));
      expect(snap.weightTrend.latestScaleWeightKg, 74.8);
      expect(snap.weightTrend.weeklyTrendVelocity14dPct, isNull);
      expect(snap.micronutrients7d.topDeficits, isEmpty); // < 3 logged days
    });

    test(
      'aggregates 7d & 14d nutrition, weekday/weekend delta, meals, oils & 36 micros',
      () {
        // 2026-12-06 is a Sunday (weekday == 7)
        final asOf = DateTime(2026, 12, 6);
        db.setUserId('u1');
        db.saveUserProfile(
          _makeProfile(
            id: 'u1',
            isMale: false,
            dietType: 'vegan',
            allergies: {'soy'},
          ),
        );

        db.insertFood(
          _makeFood(id: 201, name: 'Spinach', category: 'Vegetables'),
        );
        db.insertFood(
          _makeFood(id: 202, name: 'Oats', category: 'Millets & Grains'),
        );
        // Nutrient 1 = Iron (female RDA 29 mg), Nutrient 4 = Sodium (excluded from deficits),
        // Nutrient 5 = Vitamin C (female RDA 65 mg), Nutrient 30 = Omega-6 (excluded)
        db.rawDb.execute('''
        INSERT INTO food_nutrients (food_id, nutrient_id, amount_per_100g) VALUES
          (201, 1, 2.7),
          (201, 4, 2500.0),
          (201, 5, 28.0),
          (201, 30, 0.5),
          (202, 1, 4.0),
          (202, 4, 200.0);
      ''');
        // Custom micro goal for Vitamin C = 100 mg
        db.diaryToolsDao.setCustomMicroGoal(5, 100.0, userId: 'u1');

        // Log 10 days across 14d window:
        // Mon-Thu (weekdays 1..4) -> 1600 kcal/day; Fri-Sun (5..7) -> 2200 kcal/day
        for (var i = 0; i < 10; i++) {
          final day = asOf.subtract(Duration(days: i));
          final isWknd = day.weekday >= 5;
          final cals = isWknd ? 2200.0 : 1600.0;
          db.insertFoodLog(
            _makeLog(
              day: day,
              hour: 9,
              mealType: MealType.breakfast,
              foodId: 202,
              foodName: 'Oats',
              gramWeight: 100,
              calories: cals * 0.5,
              protein: 30,
              carbs: 60,
              fat: 10,
              fiber: 8,
              oilModifier: OilModifier.lowOil,
            ),
          );
          db.insertFoodLog(
            _makeLog(
              day: day,
              hour: isWknd ? 22 : 13,
              mealType: isWknd ? MealType.snacks : MealType.lunch,
              foodId: 201,
              foodName: 'Spinach',
              gramWeight: 100,
              calories: cals * 0.5,
              protein: 25,
              carbs: 20,
              fat: 5,
              fiber: 7,
              oilModifier: isWknd ? OilModifier.oneTbsp : OilModifier.standard,
            ),
          );
        }

        // Log another food 25 days ago (inside 30d affinity, outside 21d window)
        db.insertFood(
          _makeFood(id: 203, name: 'Lentils', category: 'Dals & Lentils'),
        );
        db.insertFoodLog(
          _makeLog(
            day: asOf.subtract(const Duration(days: 25)),
            foodId: 203,
            foodName: 'Lentils',
            calories: 300,
          ),
        );

        final snap = aggregator.aggregate(userId: 'u1', asOfDate: asOf);

        expect(snap.nutrition7d.loggedDays, 7);
        expect(snap.nutrition14d.loggedDays, 10);
        expect(snap.nutrition7d.avgProteinG, closeTo(55.0, 0.01));
        expect(snap.nutrition7d.avgFiberG, closeTo(15.0, 0.01));
        expect(snap.nutrition7d.weekdayAvgCalories, closeTo(1600.0, 0.01));
        expect(snap.nutrition7d.weekendAvgCalories, closeTo(2200.0, 0.01));
        expect(snap.nutrition7d.weekendCalorieDelta, closeTo(600.0, 0.01));
        expect(snap.nutrition7d.lateNightSnackDays, 3); // Fri, Sat, Sun in 7d
        expect(snap.nutrition7d.oilModifierCounts['lowOil'], 7);
        expect(
          snap.nutrition7d.loggedFoodCategories,
          containsAll(['Vegetables', 'Millets & Grains']),
        );
        expect(snap.recent30dFoodIds, containsAll([201, 202, 203]));

        // Check 36 micronutrients & % RDA
        expect(snap.micronutrients7d.nutrients.length, 36);
        final iron = snap.micronutrients7d.nutrients.firstWhere(
          (n) => n.nutrientId == 1,
        );
        // 6.7 mg / 29 mg female RDA = ~23.1%
        expect(iron.avgDailyIntake, closeTo(6.7, 0.05));
        expect(iron.targetRda, 29.0);
        expect(iron.pctRda, closeTo((6.7 / 29.0) * 100.0, 0.2));
        expect(iron.coverageRatio, closeTo(1.0, 0.01));

        final vitC = snap.micronutrients7d.nutrients.firstWhere(
          (n) => n.nutrientId == 5,
        );
        expect(vitC.isCustomGoal, isTrue);
        expect(vitC.targetRda, 100.0);
        expect(
          vitC.coverageRatio,
          closeTo(0.5, 0.01),
        ); // 50% kcal covered -> below 60% gate

        // Top deficits must include Iron (100% cov), exclude Vit C (<60% cov) and exclude Sodium(4) & Omega-6(30)
        final deficitIds = snap.micronutrients7d.topDeficits
            .map((n) => n.nutrientId)
            .toSet();
        expect(deficitIds, contains(1));
        expect(deficitIds, isNot(contains(5)));
        expect(deficitIds, isNot(contains(4)));
        expect(deficitIds, isNot(contains(30)));
        expect(deficitIds, isNot(contains(31)));
        expect(deficitIds, isNot(contains(32)));
        expect(snap.micronutrients7d.highSodiumDays, 7);
      },
    );

    test('computes workout activeKcal ON READ and updates on add/delete', () {
      final asOf = DateTime(2026, 12, 6);
      db.setUserId('w_user');
      db.saveUserProfile(_makeProfile(id: 'w_user'));

      final w1 = WorkoutSession(
        id: 'wk_1',
        source: WorkoutSource.hevy,
        title: 'Upper A',
        startTime: DateTime(2026, 12, 5, 8, 0),
        endTime: DateTime(2026, 12, 5, 9, 0),
        durationMinutes: 60,
        caloriesBurned: 350.0,
        createdAt: DateTime(2026, 12, 5, 9, 0),
      );
      final w2 = WorkoutSession(
        id: 'wk_2',
        source: WorkoutSource.healthConnect,
        title: 'Run',
        startTime: DateTime(2026, 12, 3, 7, 0),
        endTime: DateTime(2026, 12, 3, 7, 30),
        durationMinutes: 30,
        caloriesBurned: 275.0,
        createdAt: DateTime(2026, 12, 3, 7, 30),
      );
      db.insertWorkoutSessions([w1, w2]);

      final snap1 = aggregator.aggregate(userId: 'w_user', asOfDate: asOf);
      expect(snap1.workouts.workoutCount7d, 2);
      expect(snap1.workouts.workoutDurationMinutes7d, 90);
      expect(snap1.workouts.activeKcal7d, closeTo(625.0, 0.01));
      expect(
        snap1.workouts.activeKcalByDate['2026-12-05'],
        closeTo(350.0, 0.01),
      );
      expect(snap1.workouts.activeWeekdays7d, {
        DateTime.thursday,
        DateTime.saturday,
      });

      // Add a 3rd workout -> activeKcal updates immediately on read
      final w3 = WorkoutSession(
        id: 'wk_3',
        source: WorkoutSource.manual,
        title: 'Legs',
        startTime: DateTime(2026, 12, 6, 10, 0),
        endTime: DateTime(2026, 12, 6, 10, 45),
        durationMinutes: 45,
        caloriesBurned: 400.0,
        createdAt: DateTime(2026, 12, 6, 10, 45),
      );
      db.insertWorkoutSessions([w3]);

      final snap2 = aggregator.aggregate(userId: 'w_user', asOfDate: asOf);
      expect(snap2.workouts.workoutCount7d, 3);
      expect(snap2.workouts.activeKcal7d, closeTo(1025.0, 0.01));

      // Delete wk_1 -> activeKcal decreases immediately on read
      db.deleteWorkoutSession('wk_1');
      final snap3 = aggregator.aggregate(userId: 'w_user', asOfDate: asOf);
      expect(snap3.workouts.workoutCount7d, 2);
      expect(snap3.workouts.activeKcal7d, closeTo(675.0, 0.01));
    });

    test(
      'reads daily_biometrics steps/stepSource and resets 21d median on source switch',
      () {
        final asOf = DateTime(2026, 12, 6);
        db.setUserId('s_user');
        db.saveUserProfile(_makeProfile(id: 's_user'));

        // Older 10 days on phone_pedometer (~4000 steps)
        for (var i = 15; i >= 6; i--) {
          final d = _fmt(asOf.subtract(Duration(days: i)));
          db.biometricsDao.upsertDailySteps(
            d,
            4000 + (i * 10),
            stepSource: 'phone_pedometer',
            userId: 's_user',
          );
        }
        // Latest 5 days on health_connect (8000, 9000, 10000, 11000, 12000 -> median 10000)
        final recentSteps = [8000, 9000, 10000, 11000, 12000];
        for (var idx = 0; idx < recentSteps.length; idx++) {
          final d = _fmt(
            asOf.subtract(Duration(days: recentSteps.length - 1 - idx)),
          );
          db.biometricsDao.upsertDailySteps(
            d,
            recentSteps[idx],
            stepSource: 'health_connect',
            userId: 's_user',
          );
        }

        final snap = aggregator.aggregate(userId: 's_user', asOfDate: asOf);
        expect(snap.steps.latestStepSource, 'health_connect');
        expect(snap.steps.hasStepSourceSwitch21d, isTrue);
        expect(snap.steps.daysWithSteps7d, 5);
        expect(snap.steps.avgSteps7d, closeTo(10000.0, 0.01));
        // Baseline median reset to health_connect run (8k..12k => 10000)
        expect(snap.steps.medianSteps21d, closeTo(10000.0, 0.01));
      },
    );

    test(
      'computes weight trend 14d velocity and body measurement deltas & Navy BF%',
      () {
        final asOf = DateTime(2026, 12, 6);
        db.setUserId('m_user');
        db.saveUserProfile(_makeProfile(id: 'm_user', isMale: true));

        // Weight dropping from 79.2 kg 28d ago -> 75.0 kg today (0.15 kg/day)
        for (var i = 28; i >= 0; i--) {
          final d = asOf.subtract(Duration(days: i));
          final w = 75.0 + (i * 0.15);
          db.insertWeightLog(_fmt(d), w, null);
        }

        // Measurements: 16 days ago and today (all 6 circumferences)
        final prevDate = asOf.subtract(const Duration(days: 16));
        db.bodyMeasurementsDao.upsertMeasurement(
          BodyMeasurementEntry(
            id: 'bm_1',
            userId: 'm_user',
            date: prevDate,
            waistCm: 88.0,
            hipsCm: 99.0,
            chestCm: 103.0,
            neckCm: 39.0,
            bicepsCm: 35.0,
            thighCm: 58.0,
            loggedAt: prevDate,
          ),
          userId: 'm_user',
        );
        db.bodyMeasurementsDao.upsertMeasurement(
          BodyMeasurementEntry(
            id: 'bm_2',
            userId: 'm_user',
            date: asOf,
            waistCm: 86.0,
            hipsCm: 98.0,
            chestCm: 103.5,
            neckCm: 39.0,
            bicepsCm: 35.2,
            thighCm: 57.5,
            loggedAt: asOf,
          ),
          userId: 'm_user',
        );

        final snap = aggregator.aggregate(userId: 'm_user', asOfDate: asOf);

        expect(snap.weightTrend.weighInCount7d, 7);
        expect(snap.weightTrend.weighInCount14d, 14);
        expect(snap.weightTrend.latestScaleWeightKg, closeTo(75.0, 0.01));
        expect(snap.weightTrend.trendDelta14dKg, lessThan(-1.2));
        expect(snap.weightTrend.trendChange14dPct, lessThan(-1.5));
        expect(snap.weightTrend.weeklyTrendVelocity14dPct, lessThan(-0.75));

        expect(snap.anthropometrics.waistCm, 86.0);
        expect(snap.anthropometrics.waistDeltaCm, closeTo(-2.0, 0.01));
        expect(snap.anthropometrics.bicepsDeltaCm, closeTo(0.2, 0.01));
        expect(snap.anthropometrics.bodyFatPct, isNotNull);
        expect(
          snap.anthropometrics.waistToHeightRatio,
          closeTo(86.0 / 175.0, 0.001),
        );
        expect(snap.anthropometrics.daysSinceLastMeasurement, 0);
        expect(snap.anthropometrics.daysSinceFullScan, 0);
      },
    );

    test(
      'extracts fasting, day_completions, day_notes and 14d cooldown guards',
      () {
        final asOf = DateTime(2026, 12, 6);
        db.setUserId('c_user');
        db.saveUserProfile(_makeProfile(id: 'c_user'));

        // Active program created 5 days ago -> in 14d goal start cooldown
        final prog = CoachingEngine.buildWeeklyProgram(
          profile: _makeProfile(id: 'c_user'),
          expenditureKcal: 2400,
          style: MacroProgramStyle.balanced,
          allocationType: DayAllocationType.even,
          workoutDays: const {1, 3, 5},
          programStartDate: asOf.subtract(const Duration(days: 5)),
          lastCheckInDate: asOf.subtract(const Duration(days: 2)),
        );
        db.settingsDao.setSetting(
          'active_coaching_program',
          jsonEncode(prog.toJson()),
          userId: 'c_user',
        );

        // Check-in 10 days ago recording a refeed -> in 14d diet-break/refeed cooldown
        db.insertCoachingCheckIn(
          CoachingCheckIn(
            id: 'ci_1',
            checkInDate: asOf.subtract(const Duration(days: 10)),
            previousCalories: 1900,
            recommendedCalories: 2300,
            expenditureKcal: 2350,
            weightTrendKg: 75.0,
            isAccepted: true,
            statusNote: 'Structured refeed week completed.',
            createdAt: asOf.subtract(const Duration(days: 10)),
          ),
          userId: 'c_user',
        );

        // Completed 20h fast
        final fastStart = DateTime(2026, 12, 4, 20, 0);
        db.fastingDao.upsertFastingSession(
          FastingSession(
            id: 'fast_1',
            userId: 'c_user',
            protocol: FastingProtocol.f20_4,
            startTime: fastStart,
            targetEndTime: fastStart.add(const Duration(hours: 20)),
            actualEndTime: fastStart.add(const Duration(hours: 21)),
            state: 'completed',
          ),
          userId: 'c_user',
        );

        // Day completion & day note
        db.expenditureDao.setDayComplete('2026-12-05', true, userId: 'c_user');
        db.diaryToolsDao.saveDayNote(
          '2026-12-05',
          'Dinner at restaurant during work travel',
          userId: 'c_user',
        );

        // Retired template & extreme flag
        db.settingsDao.setSetting(
          'retired_challenge_templates',
          jsonEncode(['hab_night_cap_tamer']),
          userId: 'c_user',
        );
        db.settingsDao.setSetting(
          'challenges_extreme_wildcards_enabled',
          'false',
          userId: 'c_user',
        );

        // Active & recent completed challenge
        db.challengesDao.upsertChallenge(
          WeeklyChallengeModel(
            id: 'ch_active',
            userId: 'c_user',
            type: ChallengeType.proteinAnchor,
            title: 'Protein Anchor',
            description: 'Hit 140g protein',
            targetMetric: 'days_hit',
            targetValue: 5,
            unit: 'days',
            status: ChallengeStatus.active,
            weekStartDate: asOf.subtract(const Duration(days: 6)),
            weekEndDate: asOf,
            createdAt: asOf.subtract(const Duration(days: 6)),
          ),
          userId: 'c_user',
        );
        db.challengesDao.upsertChallenge(
          WeeklyChallengeModel(
            id: 'ch_hist',
            userId: 'c_user',
            type: ChallengeType.fiberBuilder,
            title: 'Fiber Builder',
            description: 'Hit 25g fiber',
            targetMetric: 'fiber:25',
            targetValue: 4,
            currentValue: 4,
            unit: 'days',
            status: ChallengeStatus.completed,
            weekStartDate: asOf.subtract(const Duration(days: 13)),
            weekEndDate: asOf.subtract(const Duration(days: 7)),
            completedAt: asOf.subtract(const Duration(days: 7)),
            createdAt: asOf.subtract(const Duration(days: 13)),
          ),
          userId: 'c_user',
        );

        final snap = aggregator.aggregate(userId: 'c_user', asOfDate: asOf);

        expect(snap.cooldowns.isIn14dGoalStartCooldown, isTrue);
        expect(snap.cooldowns.isIn14dDietBreakOrRefeedCooldown, isTrue);
        expect(snap.cooldowns.retiredChallengeTemplateIds, {
          'hab_night_cap_tamer',
        });
        expect(snap.cooldowns.extremeWildcardsEnabled, isFalse);
        expect(snap.cooldowns.activeChallenges.map((c) => c.id), ['ch_active']);
        expect(snap.cooldowns.recentChallengeHistory28d.map((c) => c.id), [
          'ch_hist',
        ]);
        expect(snap.fastingAndNotes.completedFasts7d, 1);
        expect(snap.fastingAndNotes.completed20hFasts7d, 1);
        expect(
          snap.fastingAndNotes.extendedFastDates21d,
          contains('2026-12-05'),
        );
        expect(
          snap.fastingAndNotes.noteContextTags14d,
          containsAll(['dining_out', 'travel']),
        );
        final dec5 = snap.dailySignals21d.firstWhere(
          (d) => d.date == '2026-12-05',
        );
        expect(dec5.explicitDayComplete, isTrue);
        expect(dec5.dayNote, contains('travel'));

        // 15 days later -> both 14d cooldowns have expired
        final futureAsOf = asOf.add(const Duration(days: 15));
        final futureSnap = aggregator.aggregate(
          userId: 'c_user',
          asOfDate: futureAsOf,
        );
        expect(futureSnap.cooldowns.isIn14dGoalStartCooldown, isFalse);
        expect(futureSnap.cooldowns.isIn14dDietBreakOrRefeedCooldown, isFalse);
      },
    );

    test('enforces strict tenant (user_id) isolation across all signals', () {
      final asOf = DateTime(2026, 12, 6);

      // Populate user_alpha
      db.setUserId('user_alpha');
      db.saveUserProfile(
        _makeProfile(
          id: 'user_alpha',
          dietType: 'vegan',
          allergies: {'gluten'},
        ),
      );
      db.insertFood(_makeFood(id: 301, name: 'Tofu'));
      db.insertFoodLog(
        _makeLog(
          day: asOf,
          foodId: 301,
          foodName: 'Tofu',
          calories: 900,
          protein: 60,
        ),
      );
      db.insertWeightLog(_fmt(asOf), 80.0, null);
      db.biometricsDao.upsertDailySteps(
        _fmt(asOf),
        12000,
        stepSource: 'watch',
        userId: 'user_alpha',
      );
      db.insertWorkoutSessions([
        WorkoutSession(
          id: 'wk_alpha',
          source: WorkoutSource.manual,
          title: 'Lift',
          startTime: DateTime(2026, 12, 6, 9, 0),
          endTime: DateTime(2026, 12, 6, 10, 0),
          durationMinutes: 60,
          caloriesBurned: 500.0,
          createdAt: DateTime(2026, 12, 6, 10, 0),
        ),
      ]);
      db.diaryToolsDao.saveDayNote(
        _fmt(asOf),
        'Alpha private note',
        userId: 'user_alpha',
      );

      // Populate user_beta with minimal data
      db.setUserId('user_beta');
      db.saveUserProfile(
        _makeProfile(id: 'user_beta', dietType: 'non_veg', allergies: const {}),
      );
      db.insertWeightLog(_fmt(asOf), 62.0, null);

      // Query user_beta without changing db.currentUserId back to user_alpha
      final betaSnap = aggregator.aggregate(
        userId: 'user_beta',
        asOfDate: asOf,
      );

      expect(betaSnap.userId, 'user_beta');
      expect(betaSnap.dietType, 'non_veg');
      expect(betaSnap.allergies, isEmpty);
      expect(betaSnap.nutrition7d.loggedDays, 0);
      expect(betaSnap.nutrition7d.avgCalories, 0.0);
      expect(betaSnap.workouts.activeKcal7d, 0.0);
      expect(betaSnap.steps.avgSteps7d, isNull);
      expect(betaSnap.weightTrend.latestScaleWeightKg, 62.0);
      expect(betaSnap.fastingAndNotes.dayNotes14d, isEmpty);
      expect(betaSnap.recent30dFoodIds, isEmpty);

      // Confirm user_alpha remains intact
      final alphaSnap = aggregator.aggregate(
        userId: 'user_alpha',
        asOfDate: asOf,
      );
      expect(alphaSnap.nutrition7d.loggedDays, 1);
      expect(alphaSnap.workouts.activeKcal7d, 500.0);
      expect(alphaSnap.steps.avgSteps7d, 12000.0);
    });

    test(
      'contains zero sleep, water, or fatigue fields anywhere in snapshot',
      () {
        final asOf = DateTime(2026, 12, 6);
        final snap = aggregator.aggregate(
          userId: 'default_user',
          asOfDate: asOf,
        );
        final jsonMap = snap.toJson();
        final allKeys = <String>[];
        _collectKeysRecursive(jsonMap, allKeys);

        for (final key in allKeys) {
          expect(key, isNot(contains('sleep')));
          expect(key, isNot(contains('water')));
          expect(key, isNot(contains('hydration')));
          expect(key, isNot(contains('fatigue')));
        }
      },
    );
  });
}
