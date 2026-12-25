import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/coaching_engine.dart';
import 'package:sique/domain/algorithms/week_rebalance_helper.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/onboarding/cards/card_05_diet_preferences.dart';
import 'package:sique/presentation/screens/strategy_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
import 'package:sique/presentation/widgets/strategy/program_and_split_card.dart';
import 'package:sique/presentation/widgets/strategy/seven_day_distribution_chart.dart';
import 'package:sique/presentation/widgets/weekly_challenge_card.dart';

FoodLogEntry _foodLog({
  required String date,
  required double calories,
  double protein = 120.0,
  int foodId = 1,
  String foodName = 'Logged Meal',
  MealType mealType = MealType.lunch,
}) {
  final dt = DateTime.parse(date);
  return FoodLogEntry(
    id: 0,
    date: date,
    mealType: mealType,
    foodId: foodId,
    foodName: foodName,
    servingQuantity: 1,
    unitName: 'serving',
    gramWeight: 250,
    calories: calories,
    protein: protein,
    carbs: 100,
    fat: 30,
    fiber: 10,
    oilModifier: OilModifier.standard,
    loggedAt: DateTime(dt.year, dt.month, dt.day, 13, 0),
  );
}

void _seedVerifiedWholeFoods(AppDatabase db) {
  db.rawDb.execute('''
    INSERT INTO foods (
      id, uuid, name, category, region, calories, protein, carbs, fat, fiber,
      icon_svg, source, aliases, is_verified, diet_tags, allergen_tags,
      tags_verified, is_single_ingredient
    ) VALUES
      (901, 'u901', 'Spinach (Palak Raw)', 'Vegetables', 'Pan-India',
       23, 2.9, 3.6, 0.4, 2.2, 'veg', 'ICMR-NIN IFCT 2017', 'palak',
       1, '|vegan|vegetarian|', '', 1, 1),
      (902, 'u902', 'Moong Dal Whole', 'Dals & Lentils', 'Pan-India',
       326, 23.9, 59.9, 1.2, 16.3, 'dal', 'ICMR-NIN IFCT 2017', 'moong',
       1, '|vegan|vegetarian|', '', 1, 1),
      (903, 'u903', 'Pumpkin Seeds', 'Nuts & Seeds', 'Pan-India',
       559, 30.2, 10.7, 49.0, 6.0, 'seeds', 'ICMR_NIN_USDA', 'pepitas',
       1, '|vegan|vegetarian|', '', 1, 1),
      (904, 'u904', 'Almonds Raw', 'Nuts & Seeds', 'Pan-India',
       579, 21.2, 21.6, 49.9, 12.5, 'nuts', 'ICMR-NIN IFCT 2017', 'badam',
       1, '|vegan|vegetarian|', '|nuts|', 1, 1);
  ''');

  db.rawDb.execute('''
    INSERT INTO portion_units (food_id, unit_name, gram_weight, is_default)
    VALUES
      (901, 'Bowl (100g)', 100, 1),
      (902, 'Katori Dry (30g)', 30, 1),
      (903, 'Tbsp (15g)', 15, 1),
      (904, 'Handful (20g)', 20, 1);
  ''');

  db.rawDb.execute('''
    INSERT OR REPLACE INTO food_nutrients (food_id, nutrient_id, amount_per_100g)
    VALUES
      (901, 1, 2.7),
      (902, 1, 6.7),
      (903, 1, 8.8),
      (904, 1, 3.7);
  ''');
}

void main() {
  group('Task 6.2 Strategy Split, Allergy Settings & Challenge UI', () {
    late AppDatabase db;
    // Wednesday 2026-05-20 (Mon=18, Tue=19, Wed=20, Thu..Sun=21..24)
    late DateTime wednesdayNow;
    late UserProfile baseProfile;
    late WeeklyMacroProgram evenProgram;

    setUp(() {
      db = AppDatabase.inMemory();
      db.setSetting('onboarding_completed', 'true');
      db.setSetting('strategy_program_finalized', 'true');
      wednesdayNow = DateTime(2026, 5, 20, 10, 0);

      baseProfile = const UserProfile(
        id: 'default_user',
        name: 'Athlete',
        currentWeightKg: 75.0,
        targetWeightKg: 70.0,
        heightCm: 175.0,
        age: 29,
        isMale: true,
        goalType: GoalType.fatLoss,
        programMode: ProgramMode.coached,
        weeklyRateOfChangePct: -0.5,
        proteinPreference: ProteinPreference.high,
        calorieFloor: 1400.0,
        baselineExpenditureKcal: 2412.5,
        dietType: 'pure_veg',
        allergies: {'nuts'},
      );
      db.saveUserProfile(baseProfile);

      evenProgram = CoachingEngine.buildWeeklyProgram(
        profile: baseProfile,
        expenditureKcal: 2412.5,
        style: MacroProgramStyle.balanced,
        allocationType: DayAllocationType.even,
        workoutDays: const {1, 3, 5},
        programStartDate: wednesdayNow.subtract(const Duration(days: 28)),
        lastCheckInDate: wednesdayNow.subtract(const Duration(days: 3)),
      );
      db.saveCoachingProgram(evenProgram);
    });

    tearDown(() {
      db.close();
    });

    Widget wrap(
      Widget child, {
      Size size = const Size(393, 852),
      double textScale = 1.0,
    }) {
      return ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => wednesdayNow),
          selectedDateProvider.overrideWith((ref) => '2026-05-20'),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(textScale),
            ),
            child: Scaffold(body: child),
          ),
        ),
      );
    }

    test('WeekRebalanceHelper excludes completed wildcard bonus savings', () {
      // Planned = 2000/day (2550 - 550 = 2000 kcal).
      // Monday 2026-05-18: completed wc_spike_800_kcal_day at 750 kcal (saves 1250 kcal).
      // Tuesday 2026-05-19: logged 2000 kcal (on plan).
      final summaryOnPlan = WeekRebalanceHelper.compute(
        program: evenProgram,
        currentDate: wednesdayNow,
        loggedCaloriesByDate: const {
          '2026-05-18': 750.0,
          '2026-05-19': 2000.0,
        },
        dayCompletions: const {'2026-05-18': true},
        completedLowCalWildcardDates: const {'2026-05-18'},
      );

      expect(summaryOnPlan.excludedWildcardSavingsKcal, closeTo(1250.0, 1.0));
      expect(summaryOnPlan.effectiveDeviationKcal, closeTo(0.0, 1.0));
      expect(summaryOnPlan.shouldShowRebalancePill, isFalse);

      // Now Tuesday has a +500 kcal social dinner (2500 kcal).
      // Effective deviation MUST be +500 kcal (NOT -750 kcal!), so remaining
      // 5 days (Wed-Sun) drop by 100 kcal/day to 1900 kcal/day without
      // eating back Monday's 1250 kcal wildcard bonus savings.
      final summaryWithOverage = WeekRebalanceHelper.compute(
        program: evenProgram,
        currentDate: wednesdayNow,
        loggedCaloriesByDate: const {
          '2026-05-18': 750.0,
          '2026-05-19': 2500.0,
        },
        dayCompletions: const {'2026-05-18': true},
        completedLowCalWildcardDates: const {'2026-05-18'},
      );

      expect(
          summaryWithOverage.excludedWildcardSavingsKcal, closeTo(1250.0, 1.0));
      expect(summaryWithOverage.effectiveDeviationKcal, closeTo(500.0, 1.0));
      expect(summaryWithOverage.shouldShowRebalancePill, isTrue);
      expect(summaryWithOverage.remainingDaysCount, 5);

      final rebalanced = CoachingEngine.rebalanceRemainingWeek(
        currentProgram: evenProgram,
        profile: baseProfile,
        consumedCaloriesSoFar: summaryWithOverage.effectiveConsumedForEngine,
        completedDaysCount: summaryWithOverage.completedCountForEngine,
        excludedWildcardSavingsKcal:
            summaryWithOverage.excludedWildcardSavingsKcal,
      );
      expect(rebalanced.dailyAverageCalories, closeTo(1900.0, 2.0));
    });

    testWidgets(
        'SevenDayDistributionChart renders Planned-vs-Logged overlay & Rebalance Week excludes wildcard savings',
        (tester) async {
      final weekStart = DateTime(2026, 5, 18);
      final wildcard = WeeklyChallengeModel(
        id: 'chk_wc_spike',
        userId: 'default_user',
        type: ChallengeType.proteinAnchor,
        title: '800 kcal Spike Day',
        description: 'Log a clean 250-800 kcal high-protein reset day.',
        targetMetric: 'kcal_cap:800',
        targetValue: 1.0,
        currentValue: 1.0,
        unit: 'day',
        status: ChallengeStatus.completed,
        weekStartDate: weekStart,
        weekEndDate: weekStart.add(const Duration(days: 7)),
        completedAt: DateTime(2026, 5, 18, 20, 0),
        createdAt: weekStart,
        templateId: 'wc_spike_800_kcal_day',
        ruleKind: 'wildcard',
        rulePayload: jsonEncode({
          'subtype': 'spike_800_kcal_day',
          'kcal_cap': 800,
          'min_protein_g': 50,
        }),
        isWildcard: true,
      );
      db.challengesDao.upsertChallenge(wildcard);
      db.challengesDao
          .recordDailyProgress('chk_wc_spike', '2026-05-18', 1, true);
      db.setDayComplete('2026-05-18', true);

      // Monday wildcard day: 750 kcal (saves 1250 kcal). Tuesday: 2000 kcal.
      db.insertFoodLog(_foodLog(
        date: '2026-05-18',
        calories: 750.0,
        protein: 65.0,
      ));
      db.insertFoodLog(_foodLog(
        date: '2026-05-19',
        calories: 2000.0,
        protein: 150.0,
      ));

      await tester.pumpWidget(wrap(const SevenDayDistributionChart()));
      await tester.pumpAndSettle();

      // Planned-vs-Logged legend must be visible, and Rebalance Week must NOT trigger
      // from wildcard savings alone.
      expect(find.text('Planned'), findsOneWidget);
      expect(find.text('Logged'), findsOneWidget);
      expect(find.text('Rebalance Week'), findsNothing);

      // Add +500 kcal extra on Tuesday -> total non-wildcard deviation = +500 kcal.
      db.insertFoodLog(_foodLog(
        date: '2026-05-19',
        calories: 500.0,
        protein: 20.0,
        mealType: MealType.dinner,
      ));

      await tester.pumpWidget(wrap(const SevenDayDistributionChart()));
      await tester.pumpAndSettle();

      final pillFinder = find.byKey(const Key('rebalance_week_pill'));
      expect(pillFinder, findsOneWidget);
      expect(find.text('Rebalance Week'), findsOneWidget);
      expect(tester.getSize(pillFinder).height, greaterThanOrEqualTo(44.0));

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SevenDayDistributionChart)),
      );

      await tester.tap(pillFinder);
      await tester.pumpAndSettle();

      final updatedProgram = container.read(weeklyMacroProgramProvider);
      expect(updatedProgram.dailyAverageCalories, closeTo(1900.0, 2.0));
    });

    test(
        'rebalance preserves completed past days and prevents phantom pill on +1 kcal edit or spot-on next day',
        () {
      final rebalanced = CoachingEngine.rebalanceRemainingWeek(
        currentProgram: evenProgram,
        profile: baseProfile,
        consumedCaloriesSoFar: 3250.0, // Mon 750 (wildcard) + Tue 2500
        completedDaysCount: 2,
        excludedWildcardSavingsKcal: 1250.0,
        baselineDailyCalories: 2000.0,
      );

      // Completed prefix (Mon, Tue) remains immutable at 2000 kcal.
      expect(rebalanced.days[0].calories, 2000.0);
      expect(rebalanced.days[1].calories, 2000.0);
      // Remaining days (Wed-Sun) drop to 1900 kcal.
      for (var i = 2; i < 7; i++) {
        expect(rebalanced.days[i].calories, 1900.0);
      }

      // Immediately after rebalance, pill hides and wildcard savings do not drift.
      final afterRebalance = WeekRebalanceHelper.compute(
        program: rebalanced,
        currentDate: wednesdayNow,
        loggedCaloriesByDate: const {
          '2026-05-18': 750.0,
          '2026-05-19': 2500.0,
        },
        dayCompletions: const {'2026-05-18': true},
        completedLowCalWildcardDates: const {'2026-05-18'},
        baselineDailyCalories: 2000.0,
      );
      expect(afterRebalance.excludedWildcardSavingsKcal, closeTo(1250.0, 1.0));
      expect(afterRebalance.effectiveDeviationKcal, closeTo(0.0, 1.0));
      expect(afterRebalance.shouldShowRebalancePill, isFalse);

      // Editing Tuesday by +1 kcal produces only +1 kcal deviation (no phantom +200/+583).
      final afterMinorEdit = WeekRebalanceHelper.compute(
        program: rebalanced,
        currentDate: wednesdayNow,
        loggedCaloriesByDate: const {
          '2026-05-18': 750.0,
          '2026-05-19': 2501.0,
        },
        dayCompletions: const {'2026-05-18': true},
        completedLowCalWildcardDates: const {'2026-05-18'},
        baselineDailyCalories: 2000.0,
      );
      expect(afterMinorEdit.effectiveDeviationKcal, closeTo(1.0, 1.0));
      expect(afterMinorEdit.shouldShowRebalancePill, isFalse);

      // Logging Wednesday spot-on at 1900 kcal keeps Thursday deviation at 0.
      final thursdayNow = DateTime(2026, 5, 21, 10, 0);
      final afterSpotOnWed = WeekRebalanceHelper.compute(
        program: rebalanced,
        currentDate: thursdayNow,
        loggedCaloriesByDate: const {
          '2026-05-18': 750.0,
          '2026-05-19': 2500.0,
          '2026-05-20': 1900.0,
        },
        dayCompletions: const {'2026-05-18': true},
        completedLowCalWildcardDates: const {'2026-05-18'},
        baselineDailyCalories: 2000.0,
      );
      expect(afterSpotOnWed.effectiveDeviationKcal, closeTo(0.0, 1.0));
      expect(afterSpotOnWed.shouldShowRebalancePill, isFalse);
    });

    test(
        'buildWeeklyProgram sanitizes extreme or NaN calorieFloor without ArgumentError',
        () {
      for (final badFloor in [7500.0, double.nan]) {
        final profile = baseProfile.copyWith(calorieFloor: badFloor);
        expect(
          () => CoachingEngine.buildWeeklyProgram(
            profile: profile,
            expenditureKcal: 2500.0,
            style: MacroProgramStyle.balanced,
            allocationType: DayAllocationType.even,
            workoutDays: const {1, 3, 5},
            customDailyAverage: 2000.0,
          ),
          returnsNormally,
        );
      }
    });

    test(
        'rebalanceRemainingWeek scales custom manual macros and respects 10000 kcal ceiling',
        () {
      final manualProfile = baseProfile.copyWith(
        programMode: ProgramMode.manual,
        customCalories: 7000.0,
        customProteinGrams: 300.0,
        customCarbsGrams: 950.0,
        customFatGrams: 222.0,
      );
      final manualProgram = CoachingEngine.buildWeeklyProgram(
        profile: manualProfile,
        expenditureKcal: 7000.0,
        style: MacroProgramStyle.balanced,
        allocationType: DayAllocationType.even,
        workoutDays: const {1, 3, 5},
        customDailyAverage: 7000.0,
      );
      expect(manualProgram.dailyAverageCalories, 7000.0);

      final rebalanced = CoachingEngine.rebalanceRemainingWeek(
        currentProgram: manualProgram,
        profile: manualProfile,
        consumedCaloriesSoFar: 15000.0, // 2 days @ 7500 (+1000 over)
        completedDaysCount: 2,
        baselineDailyCalories: 7000.0,
      );

      // Completed days untouched; remaining days scaled to 6800 kcal (>6500 allowed in manual mode).
      expect(rebalanced.days[0].calories, 7000.0);
      expect(rebalanced.days[2].calories, closeTo(6800.0, 2.0));
      final rem = rebalanced.days[2];
      final macroKcal =
          rem.proteinGrams * 4.0 + rem.carbsGrams * 4.0 + rem.fatGrams * 9.0;
      expect(macroKcal, closeTo(6800.0, 30.0));
    });

    test(
        'applyMidWeekRebalance stays anchored to stored baseline for Reverse Diet users',
        () {
      final reverseProfile = baseProfile.copyWith(
        goalType: GoalType.maintenance,
        reverseDietPacing: 'moderate',
      );
      final reverseProgram = CoachingEngine.buildWeeklyProgram(
        profile: reverseProfile,
        expenditureKcal: 1800.0,
        style: MacroProgramStyle.balanced,
        allocationType: DayAllocationType.even,
        workoutDays: const {1, 3, 5},
        customDailyAverage: 1800.0,
      );
      db.saveUserProfile(reverseProfile);
      db.saveCoachingProgram(reverseProgram);
      db.setSetting('rebalance_week_baseline_kcal', '1800');

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => wednesdayNow),
        ],
      );
      addTearDown(container.dispose);

      // Mon 1800 + Tue 2300 = 4100 (+500 over 3600 baseline).
      // Even though expenditure might be higher than 1800, remaining 5 days anchor to 1800 -> 1700.
      container.read(weeklyMacroProgramProvider.notifier).applyMidWeekRebalance(
            consumedCaloriesSoFar: 4100.0,
            completedDaysCount: 2,
            weekMonday: DateTime(2026, 5, 18),
          );

      final updated = container.read(weeklyMacroProgramProvider);
      expect(updated.dailyAverageCalories, closeTo(1700.0, 2.0));
      expect(updated.days[0].calories, 1800.0);
      expect(updated.days[2].calories, closeTo(1700.0, 2.0));
    });

    test(
        'rebalanceRemainingWeek conserves exact remaining budget for weekendShift and shiftedWorkout',
        () {
      // weekendShift: Fri-Sun remaining after Thu +300 kcal overage.
      final weekendProgram = CoachingEngine.buildWeeklyProgram(
        profile: baseProfile,
        expenditureKcal: 2550.0, // 2000 avg
        style: MacroProgramStyle.balanced,
        allocationType: DayAllocationType.weekendShift,
        workoutDays: const {1, 3, 5},
        customDailyAverage: 2000.0,
      );
      final monThuPlanned = weekendProgram.days
          .take(4)
          .fold<double>(0.0, (s, d) => s + d.calories);
      final consumedWeekend = monThuPlanned + 300.0;
      final rebalancedWeekend = CoachingEngine.rebalanceRemainingWeek(
        currentProgram: weekendProgram,
        profile: baseProfile,
        consumedCaloriesSoFar: consumedWeekend,
        completedDaysCount: 4,
        baselineDailyCalories: 2000.0,
      );
      final friSunSum = rebalancedWeekend.days
          .skip(4)
          .fold<double>(0.0, (s, d) => s + d.calories);
      expect(friSunSum, closeTo(14000.0 - consumedWeekend, 2.0));
      expect(
          rebalancedWeekend.days[0].calories, weekendProgram.days[0].calories);

      // shiftedWorkout: {1, 2, 3, 4} Mon-Thu workout, Fri-Sun rest.
      final shiftedProgram = CoachingEngine.buildWeeklyProgram(
        profile: baseProfile,
        expenditureKcal: 2550.0,
        style: MacroProgramStyle.balanced,
        allocationType: DayAllocationType.shiftedWorkout,
        workoutDays: const {1, 2, 3, 4},
        customDailyAverage: 2000.0,
      );
      final shiftedMonThu = shiftedProgram.days
          .take(4)
          .fold<double>(0.0, (s, d) => s + d.calories);
      final consumedShifted = shiftedMonThu + 300.0;
      final rebalancedShifted = CoachingEngine.rebalanceRemainingWeek(
        currentProgram: shiftedProgram,
        profile: baseProfile,
        consumedCaloriesSoFar: consumedShifted,
        completedDaysCount: 4,
        baselineDailyCalories: 2000.0,
      );
      final shiftedFriSunSum = rebalancedShifted.days
          .skip(4)
          .fold<double>(0.0, (s, d) => s + d.calories);
      expect(shiftedFriSunSum, closeTo(14000.0 - consumedShifted, 2.0));
      expect(
          rebalancedShifted.days[0].calories, shiftedProgram.days[0].calories);
    });

    testWidgets(
        'ProgramAndSplitCard renders macro pills, diet/allergy chips, 320px/1.5x safe, and StrategyPreferencesSheet',
        (tester) async {
      tester.view.physicalSize = const Size(320, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      db.setSetting('retired_challenge_templates', '["hab_no_late_snack"]');

      await tester.pumpWidget(
        wrap(
          const SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: ProgramAndSplitCard(),
            ),
          ),
          size: const Size(320, 780),
          textScale: 1.5,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('PROTEIN'), findsOneWidget);
      expect(find.text('FAT'), findsOneWidget);
      expect(find.text('CARBS'), findsOneWidget);
      expect(find.textContaining('2000'), findsWidgets);
      expect(find.text('No Nuts'), findsOneWidget);

      final editDietBtn =
          find.byKey(const Key('program_edit_diet_allergies_btn'));
      expect(editDietBtn, findsOneWidget);
      expect(tester.getSize(editDietBtn).height, greaterThanOrEqualTo(44.0));

      await tester.ensureVisible(editDietBtn);
      await tester.tap(editDietBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Tags are best-effort; verify ingredients before eating.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('allergy_chip_dairy')), findsOneWidget);
      expect(
        find.byKey(const Key('strategy_extreme_wildcards_switch')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('reset_retired_challenges_btn')),
        findsOneWidget,
      );
    });

    testWidgets(
        'Card05DietPreferences & StrategyScreen Settings support multi-select allergies, best-effort notice, and Reset Retired Challenges',
        (tester) async {
      Set<String> capturedAllergies = const {};

      await tester.pumpWidget(
        wrap(
          Card05DietPreferences(
            initialDietType: 'pure_veg',
            initialStaple: 'balanced',
            initialProteinPref: ProteinPreference.high,
            initialOilDefault: 'standard',
            initialAllergies: const {'nuts'},
            onPreferencesChanged: ({
              required dietType,
              required staplePreference,
              required proteinPreference,
              required oilDefault,
            }) {},
            onAllergiesChanged: (allergies) {
              capturedAllergies = allergies;
            },
            onNext: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Tags are best-effort; verify ingredients before eating.'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Tags are best-effort; verify ingredients before eating.'),
        findsOneWidget,
      );
      for (final allergen in UserProfile.canonicalAllergens) {
        final chip = find.byKey(Key('allergy_chip_$allergen'));
        await tester.ensureVisible(chip);
        expect(chip, findsOneWidget);
        expect(tester.getSize(chip).height, greaterThanOrEqualTo(44.0));
      }

      await tester.ensureVisible(find.byKey(const Key('allergy_chip_dairy')));
      await tester.tap(find.byKey(const Key('allergy_chip_dairy')));
      await tester.pumpAndSettle();
      expect(capturedAllergies, equals({'nuts', 'dairy'}));

      // Now verify StrategyScreen settings sheet wiring
      db.setSetting('retired_challenge_templates', '["hab_no_late_snack"]');
      await tester.pumpWidget(wrap(const StrategyScreen()));
      await tester.pumpAndSettle();

      await tester
          .tap(find.byKey(const Key('strategy_goal_questionnaire_btn')));
      await tester.pumpAndSettle();

      final resetBtn = find.byKey(const Key('reset_retired_challenges_btn'));
      await tester.scrollUntilVisible(
        resetBtn,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Tags are best-effort; verify ingredients before eating.'),
        findsOneWidget,
      );
      expect(tester.getSize(resetBtn).height, greaterThanOrEqualTo(44.0));

      // Toggle Dairy allergy inside StrategyScreen settings sheet
      final dairyChip = find.byKey(const Key('allergy_chip_dairy'));
      await tester.scrollUntilVisible(
        dairyChip,
        -150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(dairyChip);
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(StrategyScreen)),
      );
      expect(container.read(userProfileProvider).allergies,
          containsAll(['nuts', 'dairy']));

      // Tap Reset Retired Challenges
      await tester.scrollUntilVisible(
        resetBtn,
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(resetBtn);
      await tester.pumpAndSettle();

      expect(db.getSetting('retired_challenge_templates', 'x'), isEmpty);
    });

    testWidgets(
        'WeeklyChallengeCard shows WILDCARD badge, up to 3 hint foods + best-effort notice, Swap & Not for me',
        (tester) async {
      _seedVerifiedWholeFoods(db);
      db.saveUserProfile(baseProfile.copyWith(allergies: const {}));

      final weekStart = DateTime(2026, 5, 18);
      final nutrientChallenge = WeeklyChallengeModel(
        id: 'chk_iron_gap',
        userId: 'default_user',
        type: ChallengeType.micronutrientFix,
        title: 'Close Iron Gap',
        description:
            'Hit >= 80% Iron RDA or log 1+ serving of hint foods on 4d.',
        targetMetric: 'micro:1:19',
        targetValue: 4.0,
        unit: 'days',
        status: ChallengeStatus.active,
        weekStartDate: weekStart,
        weekEndDate: weekStart.add(const Duration(days: 7)),
        createdAt: weekStart,
        templateId: 'ng_iron',
        ruleKind: 'food_gap',
        rulePayload: jsonEncode({
          'nutrientId': 1,
          'hintServingsByFoodId': {'901': 2, '902': 1, '903': 1, '904': 1},
        }),
        hintFoodIds: const [901, 902, 903, 904],
        isWildcard: false,
      );

      final wildcardChallenge = WeeklyChallengeModel(
        id: 'chk_wc_steps',
        userId: 'default_user',
        type: ChallengeType.trainingConsistency,
        title: '10k Step Burst Day',
        description: 'Hit 10,000 steps on any single day this week.',
        targetMetric: 'steps:10000',
        targetValue: 1.0,
        unit: 'day',
        status: ChallengeStatus.active,
        weekStartDate: weekStart,
        weekEndDate: weekStart.add(const Duration(days: 7)),
        createdAt: weekStart,
        templateId: 'wc_step_burst_day',
        ruleKind: 'wildcard',
        rulePayload:
            jsonEncode({'subtype': 'step_burst_day', 'stepsTarget': 10000}),
        isWildcard: true,
      );

      db.challengesDao.upsertChallenge(nutrientChallenge);
      db.challengesDao.upsertChallenge(wildcardChallenge);

      await tester.pumpWidget(
        wrap(
          SingleChildScrollView(
            child: Column(
              children: [
                WeeklyChallengeCard(challenge: nutrientChallenge),
                const SizedBox(height: 12),
                WeeklyChallengeCard(challenge: wildcardChallenge),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Wildcard badge
      expect(find.text('WILDCARD'), findsOneWidget);

      // Swap and Not for me buttons (>= 44dp)
      final swapButtons = find.text('Swap');
      final notForMeButtons = find.text('Not for me');
      expect(swapButtons, findsNWidgets(2));
      expect(notForMeButtons, findsNWidgets(2));

      final notForMeContainer = find.ancestor(
        of: notForMeButtons.first,
        matching: find.byType(Container),
      );
      expect(
        tester.getSize(notForMeContainer.first).height,
        greaterThanOrEqualTo(44.0),
      );

      // Open "Foods that fix this" sheet -> up to 3 hint foods + serving/kcal + best-effort disclaimer
      await tester.tap(find.text('Foods that fix this'));
      await tester.pumpAndSettle();

      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(of: sheet, matching: find.text('Spinach (Palak Raw)')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('Moong Dal Whole')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('Pumpkin Seeds')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('Almonds Raw')),
        findsNothing,
      );
      expect(
        find.descendant(of: sheet, matching: find.textContaining('2 x')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.textContaining('kcal')),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: sheet,
          matching: find
              .text('Tags are best-effort; verify ingredients before eating.'),
        ),
        findsOneWidget,
      );

      // Close sheet
      Navigator.of(tester.element(find.text('Spinach (Palak Raw)'))).pop();
      await tester.pumpAndSettle();

      // Tap "Swap" on gap card -> slot-preserving replacement (non-wildcard)
      await tester.tap(find.byKey(const Key('challenge_swap_chk_iron_gap')));
      await tester.pumpAndSettle();

      final activeAfterSwap = db.challengesDao.getActiveChallenges();
      expect(activeAfterSwap.any((c) => c.id == 'chk_iron_gap'), isFalse);
      expect(activeAfterSwap.where((c) => !c.isWildcard).length,
          greaterThanOrEqualTo(1));

      dismissSiqueSnackBars();
      await tester.pump();

      // Tap "Not for me" on wildcard card -> retires template & refills wildcard slot
      await tester
          .tap(find.byKey(const Key('challenge_not_for_me_chk_wc_steps')));
      await tester.pumpAndSettle();

      final retiredRaw = db.getSetting('retired_challenge_templates', '');
      expect(retiredRaw, contains('wc_step_burst_day'));
      final activeAfter = db.challengesDao.getActiveChallenges();
      expect(activeAfter.any((c) => c.id == 'chk_wc_steps'), isFalse);
      expect(activeAfter.any((c) => c.isWildcard), isTrue);
    });
  });
}
