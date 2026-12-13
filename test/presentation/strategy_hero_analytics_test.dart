import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/coaching_engine.dart';
import 'package:sique/domain/models/expenditure_models.dart';
import 'package:sique/domain/models/body_measurement_entry.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/lifestyle_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/workout_session.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/body_measurements_sheet.dart';
import 'package:sique/presentation/widgets/charts/metabolic_series_chart.dart';
import 'package:sique/presentation/widgets/strategy/goal_and_metabolic_hero_card.dart';
import 'package:sique/presentation/widgets/strategy/metabolic_analytics_sheet.dart';

FoodLogEntry _makeLog({
  required String date,
  required double calories,
  double protein = 120.0,
  required MealType mealType,
  String foodName = 'Test Meal',
}) {
  final parsed = DateTime.parse(date);
  return FoodLogEntry(
    id: 0,
    date: date,
    mealType: mealType,
    foodId: 1,
    foodName: foodName,
    servingQuantity: 1,
    unitName: 'serving',
    gramWeight: 300,
    calories: calories,
    protein: protein,
    carbs: 150,
    fat: 50,
    fiber: 20,
    oilModifier: OilModifier.standard,
    loggedAt: DateTime(parsed.year, parsed.month, parsed.day, 12, 0),
  );
}

void main() {
  group('Task 6.1 GoalAndMetabolicHeroCard & MetabolicAnalyticsSheet', () {
    late AppDatabase db;
    late DateTime now;

    setUp(() {
      db = AppDatabase.inMemory();
      now = DateTime(2026, 5, 21, 9, 0);

      const profile = UserProfile(
        id: 'default_user',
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
        baselineExpenditureKcal: 2350.0,
      );
      db.saveUserProfile(profile);

      final program = CoachingEngine.buildWeeklyProgram(
        profile: profile,
        expenditureKcal: 2350.0,
        style: MacroProgramStyle.balanced,
        allocationType: DayAllocationType.shiftedWorkout,
        workoutDays: const {1, 3, 5},
        programStartDate: now.subtract(const Duration(days: 28)),
        lastCheckInDate: now.subtract(const Duration(days: 7)),
      );
      db.saveCoachingProgram(program);

      final start = DateTime(2026, 5, 1);
      for (var i = 0; i < 20; i++) {
        final d = start.add(Duration(days: i));
        final dStr = DateFormat('yyyy-MM-dd').format(d);
        final wt = 76.0 - (i * 0.05);
        db.insertWeightLog(dStr, wt, null);

        if (i == 10) {
          // Partial log day 1: 2026-05-11
          db.insertFoodLog(_makeLog(
            date: dStr,
            calories: 250.0,
            mealType: MealType.breakfast,
            foodName: 'Morning Coffee & Toast',
          ));
        } else if (i == 14) {
          // Partial log day 2: 2026-05-15
          db.insertFoodLog(_makeLog(
            date: dStr,
            calories: 320.0,
            mealType: MealType.lunch,
            foodName: 'Light Snack',
          ));
        } else {
          db.insertFoodLog(_makeLog(
            date: dStr,
            calories: 950.0,
            mealType: MealType.breakfast,
          ));
          db.insertFoodLog(_makeLog(
            date: dStr,
            calories: 1150.0,
            mealType: MealType.dinner,
          ));
        }
      }

      // Seed anthropometric entry
      db.bodyMeasurementsDao.upsertMeasurement(
        BodyMeasurementEntry(
          id: 'bm_1',
          date: now.subtract(const Duration(days: 1)),
          waistCm: 81.0,
          neckCm: 38.0,
          loggedAt: now.subtract(const Duration(days: 1)),
        ),
      );

      // Seed training, fasting, and step telemetry
      db.insertWorkoutSessions([
        WorkoutSession(
          id: 'wk_1',
          source: WorkoutSource.manual,
          title: 'Upper Strength',
          startTime: now.subtract(const Duration(days: 2, hours: 2)),
          endTime: now.subtract(const Duration(days: 2, hours: 1)),
          durationMinutes: 60,
          caloriesBurned: 340.0,
          createdAt: now.subtract(const Duration(days: 2)),
        ),
      ]);
      db.fastingDao.upsertFastingSession(
        FastingSession(
          id: 'fast_1',
          userId: 'default_user',
          protocol: FastingProtocol.f16_8,
          startTime: now.subtract(const Duration(hours: 6)),
          targetEndTime: now.add(const Duration(hours: 10)),
          state: 'active',
        ),
      );
      db.biometricsDao.upsertDailyStepsBatch([
        for (var i = 1; i <= 7; i++)
          (
            date: DateFormat('yyyy-MM-dd')
                .format(now.subtract(Duration(days: i))),
            steps: 8200 + i * 100,
            stepSource: 'health_connect',
          ),
      ]);
    });

    tearDown(() {
      db.close();
    });

    Widget wrapTestApp({
      required Widget child,
      Size size = const Size(390, 844),
      double textScale = 1.0,
    }) {
      return ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
        child: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: SingleChildScrollView(child: child),
            ),
          ),
        ),
      );
    }

    testWidgets(
        'GoalAndMetabolicHeroCard renders goal rate, live TDEE, excluded days pill, check-in CTA, and triggers callbacks',
        (tester) async {
      var analyticsTapped = false;
      var editGoalTapped = false;
      var checkInTapped = false;

      await tester.pumpWidget(
        wrapTestApp(
          child: GoalAndMetabolicHeroCard(
            onViewAnalytics: () => analyticsTapped = true,
            onEditGoal: () => editGoalTapped = true,
            onCheckInTap: () => checkInTapped = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Goal rate & summary
      expect(find.textContaining('Fat Loss'), findsOneWidget);
      expect(find.textContaining('-0.5%/wk'), findsOneWidget);

      // Live TDEE & confidence
      expect(find.textContaining('kcal'), findsWidgets);
      expect(find.textContaining('conf'), findsOneWidget);

      // Excluded days indicator
      expect(find.text('2 days excluded'), findsOneWidget);

      // Check-in CTA (due since lastCheckInDate was 7 days ago)
      expect(find.textContaining('Check-In'), findsWidgets);

      // Zero Water / Sleep / Fatigue clutter
      expect(find.textContaining('Water'), findsNothing);
      expect(find.textContaining('Sleep'), findsNothing);
      expect(find.textContaining('Fatigue'), findsNothing);

      // Hit target >= 44dp and callback firing
      final analyticsBtn = find.byKey(const Key('hero_view_analytics_btn'));
      expect(analyticsBtn, findsOneWidget);
      expect(tester.getSize(analyticsBtn).height, greaterThanOrEqualTo(44.0));
      await tester.tap(analyticsBtn);
      await tester.pumpAndSettle();
      expect(analyticsTapped, isTrue);

      final editBtn = find.byKey(const Key('hero_edit_goal_btn'));
      expect(editBtn, findsOneWidget);
      expect(tester.getSize(editBtn).height, greaterThanOrEqualTo(44.0));
      expect(tester.getSize(editBtn).width, greaterThanOrEqualTo(44.0));
      await tester.tap(editBtn);
      await tester.pumpAndSettle();
      expect(editGoalTapped, isTrue);

      final checkInBtn = find.byKey(const Key('hero_checkin_cta_btn'));
      expect(checkInBtn, findsOneWidget);
      expect(tester.getSize(checkInBtn).height, greaterThanOrEqualTo(44.0));
      await tester.tap(checkInBtn);
      await tester.pumpAndSettle();
      expect(checkInTapped, isTrue);
    });

    testWidgets(
        'GoalAndMetabolicHeroCard has zero overflow at 320px width and 1.5x text scale',
        (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrapTestApp(
          size: const Size(320, 800),
          textScale: 1.5,
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: GoalAndMetabolicHeroCard(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'MetabolicAnalyticsSheet displays charts, AnthropometricsCard, WhatIfEtaSimulator, training/fasting/steps telemetry without Water/Sleep/Fatigue, and 1-tap excluded-day override',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => now),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              body: MetabolicAnalyticsSheet(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Core sections present
      expect(find.byType(MetabolicSeriesChart), findsWidgets);
      expect(find.byType(AnthropometricsCard), findsOneWidget);
      expect(find.byType(WhatIfEtaSimulator), findsOneWidget);

      // Training, fasting, and step telemetry present
      expect(find.textContaining('Workouts'), findsWidgets);
      expect(find.textContaining('Fasting'), findsWidgets);
      expect(find.textContaining('Steps'), findsWidgets);

      // Zero Water / Sleep / Fatigue anywhere in sheet
      expect(find.textContaining('Water'), findsNothing);
      expect(find.textContaining('Sleep'), findsNothing);
      expect(find.textContaining('Fatigue'), findsNothing);
      expect(find.byIcon(Icons.water_drop_rounded), findsNothing);
      expect(find.byIcon(Icons.water_drop_outlined), findsNothing);

      // Excluded-day transparency card shows 2 days excluded + records
      expect(find.text('2 days excluded'), findsOneWidget);
      expect(find.textContaining('2026-05-11'), findsOneWidget);
      expect(find.textContaining('2026-05-15'), findsOneWidget);

      // 1-tap "Count as full day" button >= 44dp
      final overrideBtn = find.byKey(const Key('override_excluded_2026-05-11'));
      expect(overrideBtn, findsOneWidget);
      expect(tester.getSize(overrideBtn).height, greaterThanOrEqualTo(44.0));

      await tester.ensureVisible(overrideBtn);
      await tester.tap(overrideBtn);
      await tester.pumpAndSettle();

      // Persisted day_completions[t] = 1 in SQLite
      final rows = db.rawDb.select(
        'SELECT is_complete FROM day_completions WHERE user_id = ? AND date = ?;',
        ['default_user', '2026-05-11'],
      );
      expect(rows, isNotEmpty);
      expect(rows.first['is_complete'], equals(1));

      // UI updates immediately to 1 day excluded and removes 2026-05-11
      expect(find.text('1 day excluded'), findsOneWidget);
      expect(find.textContaining('2026-05-11'), findsNothing);
      expect(find.textContaining('2026-05-15'), findsOneWidget);
    });

    testWidgets(
        'MetabolicAnalyticsSheet handles 320px width and 1.5x text scale with zero overflow and WhatIfEtaSimulator does not mutate profile',
        (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => now),
          ],
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 800),
              textScaler: TextScaler.linear(1.5),
            ),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const Scaffold(
                body: MetabolicAnalyticsSheet(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      // Drag WhatIfEtaSimulator slider and verify profile remains unchanged
      final slider = find.descendant(
        of: find.byType(WhatIfEtaSimulator),
        matching: find.byType(Slider),
      );
      expect(slider, findsOneWidget);
      await tester.ensureVisible(slider);
      await tester.drag(slider, const Offset(80, 0));
      await tester.pumpAndSettle();

      expect(db.getUserProfile()!.weeklyRateOfChangePct, equals(-0.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'GoalAndMetabolicHeroCard opens MetabolicAnalyticsSheet by default and propagates excluded-day override',
        (tester) async {
      await tester.pumpWidget(
        wrapTestApp(
          child: const GoalAndMetabolicHeroCard(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2 days excluded'), findsOneWidget);

      await tester.tap(find.byKey(const Key('hero_view_analytics_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(MetabolicAnalyticsSheet), findsOneWidget);

      final overrideBtn = find.byKey(const Key('override_excluded_2026-05-11'));
      await tester.ensureVisible(overrideBtn);
      await tester.tap(overrideBtn);
      await tester.pumpAndSettle();

      expect(find.text('1 day excluded'), findsWidgets);

      // Dismiss modal and verify hero card updated
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('1 day excluded'), findsOneWidget);
    });

    testWidgets(
        'Maintenance goal renders cleanly in GoalAndMetabolicHeroCard and WhatIfEtaSimulator',
        (tester) async {
      const maintProfile = UserProfile(
        id: 'default_user',
        name: 'Athlete',
        currentWeightKg: 70.0,
        targetWeightKg: 70.0,
        heightCm: 176.0,
        age: 29,
        isMale: true,
        goalType: GoalType.maintenance,
        programMode: ProgramMode.coached,
        weeklyRateOfChangePct: 0.0,
        proteinPreference: ProteinPreference.high,
        calorieFloor: 1400.0,
        baselineExpenditureKcal: 2350.0,
      );
      db.saveUserProfile(maintProfile);

      await tester.pumpWidget(
        wrapTestApp(
          child: const Column(
            children: [
              GoalAndMetabolicHeroCard(),
              SizedBox(height: 16),
              WhatIfEtaSimulator(expenditureKcal: 2350.0),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Maintenance · Maintain'), findsOneWidget);
      expect(find.byType(WhatIfEtaSimulator), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'GoalAndMetabolicHeroCard keeps trajectory progress at minimum visible width on wrong-direction trend weight',
        (tester) async {
      // Seed upward trend weight (76.0 -> 78.85 kg) while fat-loss target is 70.0 kg
      final start = DateTime(2026, 5, 1);
      for (var i = 0; i < 20; i++) {
        final dStr =
            DateFormat('yyyy-MM-dd').format(start.add(Duration(days: i)));
        db.insertWeightLog(dStr, 76.0 + (i * 0.15), null);
      }

      await tester.pumpWidget(
        wrapTestApp(
          child: const GoalAndMetabolicHeroCard(),
        ),
      );
      await tester.pumpAndSettle();

      final indicator = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(indicator.value, closeTo(0.04, 1e-6));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'WhatIfEtaSimulator and MetabolicAnalyticsSheet render cleanly without throwing when expenditureKcal < calorieFloor',
        (tester) async {
      final lowExpState = ExpenditureState(
        date: now,
        expenditureKcal: 1200.0,
        trendWeightKg: 75.0,
        variance: 15000.0,
        weightVariance: 0.25,
        crossCovariance: 0.0,
        confidence: 0.7,
        isPaused: false,
        unloggedDaysInWindow: 0,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => now),
            expenditureStateProvider.overrideWithValue(lowExpState),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              body: MetabolicAnalyticsSheet(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(WhatIfEtaSimulator), findsOneWidget);
      expect(find.textContaining('1400 kcal/day'), findsOneWidget);
    });
  });
}
