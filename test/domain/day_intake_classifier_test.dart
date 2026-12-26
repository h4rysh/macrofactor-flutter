import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/day_intake_classifier.dart';
import 'package:sique/domain/algorithms/expenditure_kalman_v5.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/lifestyle_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/presentation/providers/app_providers.dart';

void main() {
  group('DayIntakeClassifier pure classification rules', () {
    test('classifies wildcardChallengeDay for low-calorie spike day', () {
      final result = DayIntakeClassifier.classifyDay(
        loggedCalories: 620.0,
        mealSlotCount: 1,
        foodEntryCount: 1,
        trailingBaselineKcal: 2300.0,
        hasWildcardLowCalChallenge: true,
        wildcardCalorieCap: 800.0,
      );
      expect(result, equals(DayIntakeClassification.wildcardChallengeDay));

      // Upper tolerance cap + 150 kcal (800 + 150 = 950)
      final upperBoundary = DayIntakeClassifier.classifyDay(
        loggedCalories: 920.0,
        mealSlotCount: 1,
        foodEntryCount: 2,
        trailingBaselineKcal: 2300.0,
        hasWildcardLowCalChallenge: true,
        wildcardCalorieCap: 800.0,
      );
      expect(
        upperBoundary,
        equals(DayIntakeClassification.wildcardChallengeDay),
      );

      // Below 250 kcal minimum is NOT a valid low-cal spike wildcard day
      final tooLow = DayIntakeClassifier.classifyDay(
        loggedCalories: 150.0,
        mealSlotCount: 1,
        foodEntryCount: 1,
        trailingBaselineKcal: 2300.0,
        hasWildcardLowCalChallenge: true,
        wildcardCalorieCap: 800.0,
      );
      expect(tooLow, equals(DayIntakeClassification.partialLogSuspect));
    });

    test(
      'classifies intentionalFast for completed >=18h fast with zero intake',
      () {
        final result = DayIntakeClassifier.classifyDay(
          loggedCalories: 0.0,
          mealSlotCount: 0,
          foodEntryCount: 0,
          trailingBaselineKcal: 2200.0,
          overlappingFastHours: 20.0,
          hasExtendedFastOverlap: true,
          isFastCompleted: true,
        );
        expect(result, equals(DayIntakeClassification.intentionalFast));

        // Explicit day_completions[t] == false blocks intentionalFast
        final blocked = DayIntakeClassifier.classifyDay(
          loggedCalories: 0.0,
          trailingBaselineKcal: 2200.0,
          explicitDayComplete: false,
          overlappingFastHours: 20.0,
          hasExtendedFastOverlap: true,
          isFastCompleted: true,
        );
        expect(blocked, equals(DayIntakeClassification.unlogged));

        // Fast < 18h without food does not qualify
        final shortFast = DayIntakeClassifier.classifyDay(
          loggedCalories: 0.0,
          trailingBaselineKcal: 2200.0,
          overlappingFastHours: 14.0,
          hasExtendedFastOverlap: false,
          isFastCompleted: true,
        );
        expect(shortFast, equals(DayIntakeClassification.unlogged));
      },
    );

    test('classifies completeLogged via threshold or explicit override', () {
      // Standard full day: >= 50% of rolling mean and >= 2 meals
      final multiMeal = DayIntakeClassifier.classifyDay(
        loggedCalories: 1850.0,
        mealSlotCount: 3,
        foodEntryCount: 5,
        trailingBaselineKcal: 2200.0,
      );
      expect(multiMeal, equals(DayIntakeClassification.completeLogged));

      // OMAD / single large meal >= 800 kcal and >= 50% of rolling mean
      final omad = DayIntakeClassifier.classifyDay(
        loggedCalories: 1400.0,
        mealSlotCount: 1,
        foodEntryCount: 2,
        trailingBaselineKcal: 2200.0,
      );
      expect(omad, equals(DayIntakeClassification.completeLogged));

      // Explicit day_completions[t] == true overrides low-kcal single-meal check
      final overridden = DayIntakeClassifier.classifyDay(
        loggedCalories: 350.0,
        mealSlotCount: 1,
        foodEntryCount: 1,
        trailingBaselineKcal: 2200.0,
        explicitDayComplete: true,
      );
      expect(overridden, equals(DayIntakeClassification.completeLogged));
    });

    test(
      'classifies partialLogSuspect for low-intake single-meal past days without override',
      () {
        // 300 kcal is < 0.45 * 2200 (990) and mealSlotCount == 1
        final partial = DayIntakeClassifier.classifyDay(
          loggedCalories: 300.0,
          mealSlotCount: 1,
          foodEntryCount: 1,
          trailingBaselineKcal: 2200.0,
          isToday: false,
        );
        expect(partial, equals(DayIntakeClassification.partialLogSuspect));

        // Today is always unlogged unless explicitly marked complete
        final todayPartial = DayIntakeClassifier.classifyDay(
          loggedCalories: 300.0,
          mealSlotCount: 1,
          foodEntryCount: 1,
          trailingBaselineKcal: 2200.0,
          isToday: true,
        );
        expect(todayPartial, equals(DayIntakeClassification.unlogged));
      },
    );
  });

  group('ExpenditureKalmanV5 partial-log protection simulation', () {
    test(
      'isPartialLog=true protects TDEE from partial-log distortion vs unmasked run',
      () {
        final start = DateTime(2026, 2, 1);
        final protectedFilter = ExpenditureKalmanV5(
          initialExpenditureKcal: 2400.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
        );
        final unmaskedFilter = ExpenditureKalmanV5(
          initialExpenditureKcal: 2400.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
        );

        // 14 days baseline at 2400 kcal, stable weight 75.0 kg
        for (var i = 0; i < 14; i++) {
          final d = start.add(Duration(days: i));
          final input = DailyExpenditureInputV5(
            date: d,
            scaleWeightKg: 75.0,
            loggedIntakeKcal: 2400.0,
            isLogged: true,
            isDayComplete: true,
          );
          protectedFilter.processDay(input);
          unmaskedFilter.processDay(input);
        }

        // Days 14..20: days 15, 17, 19 have only a 250 kcal morning coffee logged
        // while true intake stayed 2400 kcal (weight stays 75.0 kg).
        for (var i = 14; i < 21; i++) {
          final d = start.add(Duration(days: i));
          final isPartialDay = i == 15 || i == 17 || i == 19;
          protectedFilter.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 75.0,
              loggedIntakeKcal: isPartialDay ? 250.0 : 2400.0,
              isLogged: !isPartialDay,
              isDayComplete: true,
              isPartialLog: isPartialDay,
              classification: isPartialDay
                  ? DayIntakeClassification.partialLogSuspect
                  : DayIntakeClassification.completeLogged,
            ),
          );
          unmaskedFilter.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 75.0,
              loggedIntakeKcal: isPartialDay ? 250.0 : 2400.0,
              isLogged: true,
              isDayComplete: true,
              isPartialLog: false,
            ),
          );
        }

        // Protected Kalman keeps TDEE tightly near 2400 kcal
        expect(
          (protectedFilter.expenditureKcal - 2400.0).abs(),
          lessThan(25.0),
        );
        // Unmasked run suffers substantial TDEE distortion from 250 kcal bogus deficits
        expect(
          (unmaskedFilter.expenditureKcal - 2400.0).abs(),
          greaterThan(100.0),
        );
      },
    );

    test('intentionalFast and wildcardChallengeDay remain active in Kalman V5', () {
      final start = DateTime(2026, 2, 1);
      final filter = ExpenditureKalmanV5(
        initialExpenditureKcal: 2300.0,
        initialWeightKg: 75.0,
        bmrKcal: 1700.0,
      );

      for (var i = 0; i < 10; i++) {
        filter.processDay(
          DailyExpenditureInputV5(
            date: start.add(Duration(days: i)),
            scaleWeightKg: 75.0,
            loggedIntakeKcal: 2300.0,
            classification: DayIntakeClassification.completeLogged,
          ),
        );
      }

      // Day 10: intentional 24h fast (0 kcal, isLogged=true, hadExtendedFast=true)
      final fastState = filter.processDay(
        DailyExpenditureInputV5(
          date: start.add(const Duration(days: 10)),
          scaleWeightKg: 74.6,
          loggedIntakeKcal: 0.0,
          isLogged: true,
          hadExtendedFast: true,
          isPartialLog: false,
          classification: DayIntakeClassification.intentionalFast,
        ),
      );
      // 0 kcal actual deficit should move predicted trend weight down for day 11
      expect(fastState.isDayComplete, isTrue);
      expect(filter.weightKg, lessThan(74.8));

      // Day 11: wildcard 800 kcal spike day (650 kcal)
      final wildcardState = filter.processDay(
        DailyExpenditureInputV5(
          date: start.add(const Duration(days: 11)),
          scaleWeightKg: 74.4,
          loggedIntakeKcal: 650.0,
          isLogged: true,
          isPartialLog: false,
          classification: DayIntakeClassification.wildcardChallengeDay,
        ),
      );
      expect(wildcardState.isDayComplete, isTrue);
      expect(wildcardState.unloggedDaysInWindow, equals(0));
    });
  });

  group('Riverpod + SQLite excluded-day summary & 1-tap override wiring', () {
    late AppDatabase db;
    late ProviderContainer container;
    final today = DateTime(2026, 5, 22);

    setUp(() {
      db = AppDatabase.inMemory();
      db.setUserId('athlete_1');
      db.saveUserProfile(
        const UserProfile(
          id: 'prof_1',
          name: 'Athlete',
          currentWeightKg: 75.0,
          targetWeightKg: 70.0,
          heightCm: 176.0,
          age: 29,
          isMale: true,
          goalType: GoalType.fatLoss,
          programMode: ProgramMode.coached,
          weeklyRateOfChangePct: -0.5,
          proteinPreference: ProteinPreference.high,
          calorieFloor: 1400.0,
          baselineExpenditureKcal: 2200.0,
        ),
      );

      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => today),
        ],
      );
    });

    tearDown(() {
      container.dispose();
      db.close();
    });

    FoodLogEntry makeLog({
      required String date,
      required double calories,
      required MealType mealType,
      double? protein,
      String foodName = 'Logged Food',
    }) {
      return FoodLogEntry(
        date: date,
        mealType: mealType,
        foodId: 1,
        foodName: foodName,
        servingQuantity: 1.0,
        unitName: 'serving',
        gramWeight: 200.0,
        calories: calories,
        protein: protein ?? (calories * 0.25 / 4.0),
        carbs: calories * 0.45 / 4.0,
        fat: calories * 0.30 / 9.0,
        fiber: 6.0,
        oilModifier: OilModifier.standard,
        loggedAt: DateTime.parse('${date}T12:00:00'),
      );
    }

    test(
      'detects partial logs in expenditureDriverSummaryProvider and overrideExcludedDayComplete persists day_completions[t]=1 & clears exclusion',
      () {
        final start = DateTime(2026, 5, 1);

        // Seed 20 past days (May 1..May 20):
        // - Days 0..9: full 2-meal 2200 kcal days, stable 75.0 kg
        // - Day 10 (2026-05-11): partial log (250 kcal, 1 meal)
        // - Day 12 (2026-05-13): intentional 20h completed fast (0 kcal)
        // - Day 14 (2026-05-15): active wildcard 800 kcal spike day (620 kcal, 1 meal)
        // - Day 16 (2026-05-17): partial log (300 kcal, 1 meal)
        // - Remaining days: full 2-meal 2200 kcal days
        for (var i = 0; i < 20; i++) {
          final d = start.add(Duration(days: i));
          final dStr = DateFormat('yyyy-MM-dd').format(d);
          // Physics-consistent weight: 75.0 before fast/spike, 74.5 after ~3800 kcal deficit
          final weightKg = i <= 12 ? 75.0 : (i == 13 ? 74.7 : 74.5);
          db.insertWeightLog(dStr, weightKg, null);

          if (i == 10) {
            db.insertFoodLog(
              makeLog(
                date: dStr,
                calories: 250.0,
                mealType: MealType.breakfast,
                foodName: 'Black Coffee & Toast',
              ),
            );
          } else if (i == 12) {
            // 20h completed fast ending on 2026-05-13 18:00
            db.fastingDao.upsertFastingSession(
              FastingSession(
                id: 'fast_may13',
                userId: 'athlete_1',
                protocol: FastingProtocol.f20_4,
                startTime: DateTime(2026, 5, 12, 22, 0),
                targetEndTime: DateTime(2026, 5, 13, 18, 0),
                actualEndTime: DateTime(2026, 5, 13, 18, 0),
                state: 'completed',
              ),
            );
          } else if (i == 14) {
            db.insertFoodLog(
              makeLog(
                date: dStr,
                calories: 620.0,
                protein: 65.0,
                mealType: MealType.dinner,
                foodName: 'Protein Spike Bowl',
              ),
            );
            db.challengesDao.upsertChallenge(
              WeeklyChallengeModel(
                id: 'wc_may15',
                userId: 'athlete_1',
                type: ChallengeType.proteinAnchor,
                title: '800 kcal Spike Day',
                description: 'One 800 kcal high-protein spike day',
                targetMetric: 'kcal_cap:800',
                targetValue: 1,
                currentValue: 1,
                unit: 'day',
                status: ChallengeStatus.active,
                weekStartDate: DateTime(2026, 5, 11),
                weekEndDate: DateTime(2026, 5, 17),
                createdAt: DateTime(2026, 5, 11),
                templateId: 'wc_spike_800_kcal_day',
                ruleKind: 'wildcard',
                rulePayload:
                    '{"kcal_cap":800,"min_kcal":250,"min_protein_g":50}',
                isWildcard: true,
              ),
            );
          } else if (i == 16) {
            db.insertFoodLog(
              makeLog(
                date: dStr,
                calories: 300.0,
                mealType: MealType.lunch,
                foodName: 'Small Snack',
              ),
            );
          } else {
            db.insertFoodLog(
              makeLog(
                date: dStr,
                calories: 1000.0,
                mealType: MealType.breakfast,
              ),
            );
            db.insertFoodLog(
              makeLog(date: dStr, calories: 1200.0, mealType: MealType.dinner),
            );
          }
        }

        container.read(weightLogsProvider.notifier).refresh();

        final initialSummary = container.read(expenditureDriverSummaryProvider);
        expect(
          initialSummary.excludedPartialDays.map((e) => e.date).toList(),
          equals(['2026-05-11', '2026-05-17']),
        );
        expect(initialSummary.excludedDaysLabel, equals('2 days excluded'));
        expect(initialSummary.intentionalFastDays, equals(1));
        expect(initialSummary.wildcardChallengeDays, equals(1));
        expect(initialSummary.completeLoggedDays, equals(16));

        // Verify Kalman stayed protected around 2200 kcal despite partial logs
        final initialExp = container.read(expenditureStateProvider);
        expect(initialExp.expenditureKcal, inInclusiveRange(2100.0, 2300.0));

        // Perform 1-tap override on '2026-05-11'
        container
            .read(expenditureDriverSummaryProvider.notifier)
            .overrideExcludedDayComplete('2026-05-11');

        // 1. Persisted in SQLite day_completions[athlete_1, '2026-05-11'] = 1
        final rows = db.rawDb.select(
          'SELECT is_complete FROM day_completions WHERE user_id = ? AND date = ?;',
          ['athlete_1', '2026-05-11'],
        );
        expect(rows, isNotEmpty);
        expect(rows.first['is_complete'], equals(1));

        // 2. Immediately re-classified and removed from excludedPartialDays
        final afterOverride = container.read(expenditureDriverSummaryProvider);
        expect(
          afterOverride.excludedPartialDays.map((e) => e.date).toList(),
          equals(['2026-05-17']),
        );
        expect(afterOverride.excludedDaysLabel, equals('1 day excluded'));
        expect(afterOverride.completeLoggedDays, equals(17));

        // 3. Recomputing expenditureStateProvider includes the overridden day cleanly
        final afterExp = container.read(expenditureStateProvider);
        expect(afterExp.expenditureKcal.isFinite, isTrue);

        // 4. Tenant isolation: another tenant has no day_completions row for 2026-05-11
        final otherRows = db.rawDb.select(
          'SELECT is_complete FROM day_completions WHERE user_id = ? AND date = ?;',
          ['default_user', '2026-05-11'],
        );
        expect(otherRows, isEmpty);
      },
    );

    test(
      'changing expenditure_sensitivity and incrementing expenditureSettingsRevisionProvider recomputes expenditureStateProvider',
      () {
        final start = DateTime(2026, 5, 1);
        // Seed 20 days of stable weight (75.0 kg) with higher intake (2450 kcal)
        // so Kalman expenditure adapts upward differently under Conservative vs Standard vs Dynamic.
        for (var i = 0; i < 20; i++) {
          final dStr = DateFormat(
            'yyyy-MM-dd',
          ).format(start.add(Duration(days: i)));
          db.insertWeightLog(dStr, 75.0, null);
          db.insertFoodLog(
            makeLog(date: dStr, calories: 1200.0, mealType: MealType.breakfast),
          );
          db.insertFoodLog(
            makeLog(date: dStr, calories: 1250.0, mealType: MealType.dinner),
          );
        }
        container.read(weightLogsProvider.notifier).refresh();

        // Default is Standard (qE = 35.0)
        final standardState = container.read(expenditureStateProvider);
        final standardSummary = container.read(
          expenditureDriverSummaryProvider,
        );
        expect(standardSummary.completeLoggedDays, equals(20));

        // Switch to Dynamic (qE = 55.0) and bump expenditureSettingsRevisionProvider
        db.setSetting('expenditure_sensitivity', 'Dynamic');
        container.read(expenditureSettingsRevisionProvider.notifier).bump();

        final dynamicState = container.read(expenditureStateProvider);
        expect(dynamicState.variance, greaterThan(standardState.variance));
        expect(dynamicState.confidence, lessThan(standardState.confidence));
        expect(
          dynamicState.expenditureKcal,
          greaterThan(standardState.expenditureKcal),
        );

        // Switch to Conservative (qE = 22.0) and bump expenditureSettingsRevisionProvider
        db.setSetting('expenditure_sensitivity', 'Conservative');
        container.read(expenditureSettingsRevisionProvider.notifier).bump();

        final conservativeState = container.read(expenditureStateProvider);
        expect(conservativeState.variance, lessThan(standardState.variance));
        expect(
          conservativeState.confidence,
          greaterThan(standardState.confidence),
        );
        expect(
          conservativeState.expenditureKcal,
          lessThan(standardState.expenditureKcal),
        );

        // Driver summary stays populated and consistent after recomputation
        final afterSummary = container.read(expenditureDriverSummaryProvider);
        expect(afterSummary.completeLoggedDays, equals(20));
      },
    );
  });
}
