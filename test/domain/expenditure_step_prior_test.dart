import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/expenditure_kalman_v5.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/expenditure_settings_screen.dart';

void main() {
  group('ExpenditureKalmanV5 Bayesian Step-Informed NEAT Prior', () {
    test(
      'default-OFF (enableStepPrior = false) produces bit-for-bit identical TDEE trajectory even with huge step swings',
      () {
        final start = DateTime(2026, 3, 1);
        final noStepsFilter = ExpenditureKalmanV5(
          initialExpenditureKcal: 2300.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
        );
        final hugeStepsFilter = ExpenditureKalmanV5(
          initialExpenditureKcal: 2300.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
        );

        expect(hugeStepsFilter.enableStepPrior, isFalse);

        for (var i = 0; i < 40; i++) {
          final d = start.add(Duration(days: i));
          final weight = 75.0 - (i * 0.02);
          const intake = 2150.0;
          final steps = i < 21 ? 5000 : (i < 30 ? 18000 : 2500);
          final source = i < 30 ? 'health_connect' : 'samsung_health';

          final baseState = noStepsFilter.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: weight,
              loggedIntakeKcal: intake,
            ),
          );
          final stepState = hugeStepsFilter.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: weight,
              loggedIntakeKcal: intake,
              steps: steps,
              stepSource: source,
            ),
          );

          expect(stepState.expenditureKcal, equals(baseState.expenditureKcal));
          expect(stepState.trendWeightKg, equals(baseState.trendWeightKg));
          expect(stepState.variance, equals(baseState.variance));
          expect(stepState.weightVariance, equals(baseState.weightVariance));
          expect(stepState.crossCovariance, equals(baseState.crossCovariance));
          expect(stepState.confidence, equals(baseState.confidence));
        }
      },
    );

    test(
      'on null, unchanged, small-noise steps, or <10d baseline, mu_step == 0 and qE_step == 0 with exact baseline parity',
      () {
        final start = DateTime(2026, 3, 1);

        // Part A: <10d baseline (days 0..8) keeps mu_step == 0 & qE_step == 0 even on large step jumps
        final shortOff = ExpenditureKalmanV5(
          initialExpenditureKcal: 2300.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
          qE: 35.0,
          enableStepPrior: false,
        );
        final shortOn = ExpenditureKalmanV5(
          initialExpenditureKcal: 2300.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
          qE: 35.0,
          enableStepPrior: true,
        );
        for (var i = 0; i < 9; i++) {
          final d = start.add(Duration(days: i));
          final steps = i < 5 ? 5000 : 12000;
          final offState = shortOff.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 75.0,
              loggedIntakeKcal: 2300.0,
            ),
          );
          final onState = shortOn.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 75.0,
              loggedIntakeKcal: 2300.0,
              steps: steps,
              stepSource: 'health_connect',
            ),
          );
          expect(shortOn.lastMuStepKcal, equals(0.0));
          expect(shortOn.lastQeStepExtra, equals(0.0));
          expect(onState.expenditureKcal, equals(offState.expenditureKcal));
          expect(onState.variance, equals(offState.variance));
        }

        // Part B: 30 days of null, unchanged, and small-noise (|deltaSteps| <= 1200) steps
        final offFilter = ExpenditureKalmanV5(
          initialExpenditureKcal: 2300.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
          qE: 35.0,
          enableStepPrior: false,
        );
        final onFilter = ExpenditureKalmanV5(
          initialExpenditureKcal: 2300.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
          qE: 35.0,
          enableStepPrior: true,
        );

        for (var i = 0; i < 30; i++) {
          final d = start.add(Duration(days: i));
          final int? steps;
          if (i == 15 || i == 22) {
            steps = null;
          } else {
            steps = 7000 + ((i % 3) - 1) * 300;
          }

          final offState = offFilter.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 75.0,
              loggedIntakeKcal: 2300.0,
            ),
          );
          final onState = onFilter.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 75.0,
              loggedIntakeKcal: 2300.0,
              steps: steps,
              stepSource: 'health_connect',
            ),
          );

          expect(onFilter.lastMuStepKcal, equals(0.0));
          expect(onFilter.lastQeStepExtra, equals(0.0));
          expect(onState.expenditureKcal, equals(offState.expenditureKcal));
          expect(onState.variance, equals(offState.variance));
          expect(onState.trendWeightKg, equals(offState.trendWeightKg));
        }
      },
    );

    test(
      'informative +5,000 steps/day shift after 21d baseline shifts time-update mean & variance and adapts faster than without steps',
      () {
        final start = DateTime(2026, 3, 1);
        final withoutSteps = ExpenditureKalmanV5(
          initialExpenditureKcal: 2200.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
          qE: 35.0,
          enableStepPrior: false,
        );
        final withSteps = ExpenditureKalmanV5(
          initialExpenditureKcal: 2200.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
          qE: 35.0,
          enableStepPrior: true,
        );

        // 21-day baseline at 6,000 steps/day, 2,200 kcal intake, 75.0 kg weight
        var weight = 75.0;
        for (var i = 0; i < 21; i++) {
          final d = start.add(Duration(days: i));
          withoutSteps.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: weight,
              loggedIntakeKcal: 2200.0,
              steps: 6000,
              stepSource: 'health_connect',
            ),
          );
          withSteps.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: weight,
              loggedIntakeKcal: 2200.0,
              steps: 6000,
              stepSource: 'health_connect',
            ),
          );
        }

        expect(withSteps.lastMuStepKcal, equals(0.0));
        expect(withSteps.lastQeStepExtra, equals(0.0));

        // Days 21..31: +5,000 steps/day (11,000 steps), true TDEE rises +150 kcal to 2,350 kcal.
        // Intake remains 2,200 kcal -> weight drops by 150/7700 kg/day.
        var sawPositiveMuAndQe = false;
        for (var i = 21; i < 32; i++) {
          weight -= 150.0 / 7700.0;
          final d = start.add(Duration(days: i));
          withoutSteps.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: weight,
              loggedIntakeKcal: 2200.0,
              steps: 11000,
              stepSource: 'health_connect',
            ),
          );
          withSteps.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: weight,
              loggedIntakeKcal: 2200.0,
              steps: 11000,
              stepSource: 'health_connect',
            ),
          );
          if (withSteps.lastMuStepKcal > 0.0 &&
              withSteps.lastQeStepExtra > 0.0) {
            sawPositiveMuAndQe = true;
          }
        }

        expect(sawPositiveMuAndQe, isTrue);
        // With step prior, estimated TDEE converges closer to 2,350 kcal than without step prior
        final errWith = (withSteps.expenditureKcal - 2350.0).abs();
        final errWithout = (withoutSteps.expenditureKcal - 2350.0).abs();
        expect(
          withSteps.expenditureKcal,
          greaterThan(withoutSteps.expenditureKcal),
        );
        expect(errWith, lessThan(errWithout));
      },
    );

    test(
      'informative -5,000 steps/day drop after 21d baseline shifts time-update mean downward & adapts faster',
      () {
        final start = DateTime(2026, 3, 1);
        final withoutSteps = ExpenditureKalmanV5(
          initialExpenditureKcal: 2400.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
          qE: 35.0,
          enableStepPrior: false,
        );
        final withSteps = ExpenditureKalmanV5(
          initialExpenditureKcal: 2400.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
          qE: 35.0,
          enableStepPrior: true,
        );

        var weight = 75.0;
        for (var i = 0; i < 21; i++) {
          final d = start.add(Duration(days: i));
          withoutSteps.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: weight,
              loggedIntakeKcal: 2400.0,
              steps: 10000,
              stepSource: 'health_connect',
            ),
          );
          withSteps.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: weight,
              loggedIntakeKcal: 2400.0,
              steps: 10000,
              stepSource: 'health_connect',
            ),
          );
        }

        var sawNegativeMuAndPositiveQe = false;
        for (var i = 21; i < 32; i++) {
          weight += 150.0 / 7700.0;
          final d = start.add(Duration(days: i));
          withoutSteps.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: weight,
              loggedIntakeKcal: 2400.0,
              steps: 5000,
              stepSource: 'health_connect',
            ),
          );
          withSteps.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: weight,
              loggedIntakeKcal: 2400.0,
              steps: 5000,
              stepSource: 'health_connect',
            ),
          );
          if (withSteps.lastMuStepKcal < 0.0 &&
              withSteps.lastQeStepExtra > 0.0) {
            sawNegativeMuAndPositiveQe = true;
          }
        }

        expect(sawNegativeMuAndPositiveQe, isTrue);
        expect(
          withSteps.expenditureKcal,
          lessThan(withoutSteps.expenditureKcal),
        );
        expect(
          (withSteps.expenditureKcal - 2250.0).abs(),
          lessThan((withoutSteps.expenditureKcal - 2250.0).abs()),
        );
      },
    );

    test(
      'mu_step is halved when workoutLoadDelta already has the same sign',
      () {
        final start = DateTime(2026, 3, 1);
        final stepsOnly = ExpenditureKalmanV5(
          initialExpenditureKcal: 2200.0,
          initialWeightKg: 70.0,
          bmrKcal: 1650.0,
          qE: 35.0,
          enableStepPrior: true,
        );
        final stepsPlusWorkout = ExpenditureKalmanV5(
          initialExpenditureKcal: 2200.0,
          initialWeightKg: 70.0,
          bmrKcal: 1650.0,
          qE: 35.0,
          enableStepPrior: true,
        );

        for (var i = 0; i < 21; i++) {
          final d = start.add(Duration(days: i));
          stepsOnly.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 70.0,
              loggedIntakeKcal: 2200.0,
              steps: 6000,
              stepSource: 'health_connect',
            ),
          );
          stepsPlusWorkout.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 70.0,
              loggedIntakeKcal: 2200.0,
              workoutLoadKcal: 100.0,
              hasWorkoutOnDay: true,
              steps: 6000,
              stepSource: 'health_connect',
            ),
          );
        }

        for (var i = 21; i < 26; i++) {
          final d = start.add(Duration(days: i));
          stepsOnly.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 70.0,
              loggedIntakeKcal: 2200.0,
              steps: 11000,
              stepSource: 'health_connect',
            ),
          );
          stepsPlusWorkout.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 70.0,
              loggedIntakeKcal: 2200.0,
              workoutLoadKcal: 400.0,
              hasWorkoutOnDay: true,
              steps: 11000,
              stepSource: 'health_connect',
            ),
          );
        }

        expect(stepsOnly.lastMuStepKcal, greaterThan(0.0));
        expect(
          stepsPlusWorkout.lastMuStepKcal,
          closeTo(stepsOnly.lastMuStepKcal * 0.5, 0.25),
        );
      },
    );

    test(
      'stepSource switch resets 21-day baseline buffer with zero step-delta spike on transition day',
      () {
        final start = DateTime(2026, 3, 1);
        final switchFilter = ExpenditureKalmanV5(
          initialExpenditureKcal: 2300.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
          qE: 35.0,
          enableStepPrior: true,
        );
        final controlFilter = ExpenditureKalmanV5(
          initialExpenditureKcal: 2300.0,
          initialWeightKg: 75.0,
          bmrKcal: 1700.0,
          qE: 35.0,
          enableStepPrior: false,
        );

        // 21 days on health_connect at 6,000 steps/day
        for (var i = 0; i < 21; i++) {
          final d = start.add(Duration(days: i));
          switchFilter.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 75.0,
              loggedIntakeKcal: 2300.0,
              steps: 6000,
              stepSource: 'health_connect',
            ),
          );
          controlFilter.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 75.0,
              loggedIntakeKcal: 2300.0,
            ),
          );
        }

        expect(switchFilter.stepsBaselineLength, equals(21));

        // Day 21: switch source to samsung_health with 14,000 steps (cross-source calibration jump)
        final transitionDay = start.add(const Duration(days: 21));
        final switchState = switchFilter.processDay(
          DailyExpenditureInputV5(
            date: transitionDay,
            scaleWeightKg: 75.0,
            loggedIntakeKcal: 2300.0,
            steps: 14000,
            stepSource: 'samsung_health',
          ),
        );
        final controlState = controlFilter.processDay(
          DailyExpenditureInputV5(
            date: transitionDay,
            scaleWeightKg: 75.0,
            loggedIntakeKcal: 2300.0,
          ),
        );

        // Buffer was cleared before adding the transition day -> length is 1
        expect(switchFilter.stepsBaselineLength, equals(1));
        expect(switchFilter.lastMuStepKcal, equals(0.0));
        expect(switchFilter.lastQeStepExtra, equals(0.0));
        expect(
          switchState.expenditureKcal,
          equals(controlState.expenditureKcal),
        );
        expect(
          switchFilter.expenditureKcal,
          equals(controlFilter.expenditureKcal),
        );
        expect(switchState.variance, equals(controlState.variance));

        // Days 22..29 (still < 10 days on new source): still zero prior spike
        for (var i = 22; i < 30; i++) {
          final d = start.add(Duration(days: i));
          final sState = switchFilter.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 75.0,
              loggedIntakeKcal: 2300.0,
              steps: 14000,
              stepSource: 'samsung_health',
            ),
          );
          final cState = controlFilter.processDay(
            DailyExpenditureInputV5(
              date: d,
              scaleWeightKg: 75.0,
              loggedIntakeKcal: 2300.0,
            ),
          );
          expect(switchFilter.lastMuStepKcal, equals(0.0));
          expect(switchFilter.lastQeStepExtra, equals(0.0));
          expect(sState.expenditureKcal, equals(cState.expenditureKcal));
        }
      },
    );
  });

  group('Provider & ExpenditureSettingsScreen Step Prior Toggle', () {
    late AppDatabase db;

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

      final start = DateTime(2026, 5, 1);
      var weight = 75.0;
      for (var i = 0; i < 28; i++) {
        final dStr = DateFormat(
          'yyyy-MM-dd',
        ).format(start.add(Duration(days: i)));
        if (i >= 21) {
          weight -= 150.0 / 7700.0;
        }
        db.insertWeightLog(dStr, weight, null);
        db.insertFoodLog(
          FoodLogEntry(
            date: dStr,
            mealType: MealType.breakfast,
            foodId: 1,
            foodName: 'Breakfast',
            servingQuantity: 1.0,
            unitName: 'serving',
            gramWeight: 200.0,
            calories: 1100.0,
            protein: 70.0,
            carbs: 120.0,
            fat: 35.0,
            fiber: 6.0,
            oilModifier: OilModifier.standard,
            loggedAt: DateTime.parse('${dStr}T09:00:00'),
          ),
        );
        db.insertFoodLog(
          FoodLogEntry(
            date: dStr,
            mealType: MealType.dinner,
            foodId: 2,
            foodName: 'Dinner',
            servingQuantity: 1.0,
            unitName: 'serving',
            gramWeight: 200.0,
            calories: 1100.0,
            protein: 70.0,
            carbs: 120.0,
            fat: 35.0,
            fiber: 6.0,
            oilModifier: OilModifier.standard,
            loggedAt: DateTime.parse('${dStr}T20:00:00'),
          ),
        );
        db.biometricsDao.upsertDailySteps(
          dStr,
          i < 21 ? 6000 : 12000,
          stepSource: 'health_connect',
        );
      }
    });

    tearDown(() {
      db.close();
    });

    testWidgets(
      'exp_step_prior_enabled defaults to true and toggling in ExpenditureSettingsScreen recomputes expenditureStateProvider',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        expect(db.getSetting('exp_step_prior_enabled', 'true'), equals('true'));

        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => DateTime(2026, 5, 30)),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: ExpenditureSettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final defaultOnState = container.read(expenditureStateProvider);
        final toggleFinder = find.byKey(const Key('exp_step_prior_switch'));
        expect(toggleFinder, findsOneWidget);
        final initialSwitch = tester.widget<Switch>(toggleFinder);
        expect(initialSwitch.value, isTrue);

        // Scroll toggle into view if needed and tap to disable
        await tester.ensureVisible(toggleFinder);
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(
          db.getSetting('exp_step_prior_enabled', 'true'),
          equals('false'),
        );
        final offState = container.read(expenditureStateProvider);
        expect(
          defaultOnState.expenditureKcal,
          greaterThan(offState.expenditureKcal),
        );
        expect(defaultOnState.variance, greaterThan(offState.variance));

        // Toggle back on -> returns to exact default-ON state
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(
          db.getSetting('exp_step_prior_enabled', 'false'),
          equals('true'),
        );
        final revertedOnState = container.read(expenditureStateProvider);
        expect(
          revertedOnState.expenditureKcal,
          equals(defaultOnState.expenditureKcal),
        );
        expect(revertedOnState.variance, equals(defaultOnState.variance));
      },
    );
  });
}
