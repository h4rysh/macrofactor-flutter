import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/local/dao/challenge_rule_evaluator.dart';
import 'package:sique/data/repositories/firebase_auth_repository.dart';
import 'package:sique/data/utils/backup_codec.dart';
import 'package:sique/domain/algorithms/coaching_engine.dart';
import 'package:sique/domain/algorithms/expenditure_kalman_v5.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/oil_modifier_display.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/domain/repositories/auth_repository.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/nutrient_explorer_screen.dart';
import 'package:sique/presentation/screens/plate_serving_sheet.dart';
import 'package:sique/presentation/screens/quick_actions_sheet.dart';
import 'package:sique/presentation/screens/weight_log_modal.dart';
import 'package:sique/presentation/widgets/food/micronutrient_breakdown_sheet.dart';
import 'package:sique/presentation/widgets/strategy/checkin_review_sheet.dart';

class _FakeAuthRepo implements AuthRepository {
  int signOutCalls = 0;
  int deleteCalls = 0;

  @override
  bool get isConfigured => true;

  @override
  Stream<UserAccount?> get authStateChanges => const Stream.empty();

  @override
  Future<UserAccount?> getCurrentUser() async => null;

  @override
  Future<UserAccount> signInWithGoogle() async => UserAccount(
    id: 'uid_test',
    googleUserId: 'gid_test',
    displayName: 'Test Athlete',
    email: 'test@sique.app',
    authProvider: AuthProviderType.google,
    createdAt: DateTime(2026, 12, 1),
    updatedAt: DateTime(2026, 12, 1),
    isAuthenticated: true,
  );

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }

  @override
  Future<void> deleteAccount() async {
    deleteCalls++;
  }
}

UserProfile _baseProfile({double calorieFloor = 1500.0}) => UserProfile(
  id: 'active_user',
  name: 'Test Athlete',
  currentWeightKg: 80.0,
  targetWeightKg: 74.0,
  heightCm: 175.0,
  age: 28,
  isMale: true,
  goalType: GoalType.fatLoss,
  programMode: ProgramMode.coached,
  weeklyRateOfChangePct: -0.75,
  proteinPreference: ProteinPreference.high,
  calorieFloor: calorieFloor,
  baselineExpenditureKcal: 2400.0,
);

CheckInRecommendationV2 _buildRecV2({
  required double previousAverageCalories,
  required double avgCalories7d,
  required int completeDays7d,
  double? avgCalories14d,
  int? completeDays14d,
  double? weeklyTrendVelocity14dPct,
  int weighInCount14d = 6,
  double trendWeightKg = 80.0,
  double expenditureKcal = 2400.0,
  UserProfile? profileOverride,
}) {
  final profile = profileOverride ?? _baseProfile();
  final program = CoachingEngine.buildWeeklyProgram(
    profile: profile,
    expenditureKcal: expenditureKcal,
    style: MacroProgramStyle.balanced,
    allocationType: DayAllocationType.even,
    workoutDays: const {1, 3, 5},
  );
  final signal = CheckInSignalSummary(
    asOfDateStr: '2026-12-12',
    expenditureKcal: expenditureKcal,
    expenditureConfidence: 0.85,
    trendWeightKg: trendWeightKg,
    weeklyTrendVelocity14dPct: weeklyTrendVelocity14dPct,
    weighInCount7d: 4,
    weighInCount14d: weighInCount14d,
    loggingAdherencePct7d: 100.0,
    completeDays7d: completeDays7d,
    completeDays14d: completeDays14d,
    excludedPartialDaysCount: 0,
    avgCalories7d: avgCalories7d,
    avgCalories14d: avgCalories14d,
    avgProteinG7d: 140.0,
    avgFiberG7d: 28.0,
    silentRecompActive: false,
    workoutCount7d: 4,
    workoutLoadDelta7dVs21dKcal: 0.0,
    completedFasts7d: 0,
    isIn14dGoalStartCooldown: false,
    isIn14dDietBreakOrRefeedCooldown: false,
    proteinProtectionTriggered: false,
    deficitSoftened: false,
    rateFloorGuardTriggered: false,
  );
  final baseline = CheckInFrozenBaseline(
    profile: profile,
    currentProgram: program,
    evaluationDate: DateTime(2026, 12, 12),
    expenditureKcal: expenditureKcal,
    kalmanConfidence: 0.85,
    silentRecompActive: false,
    baseRecommendedAverageCalories: 1900.0,
    baseProteinPreference: profile.proteinPreference,
    baseWeeklyRateOfChangePct: profile.weeklyRateOfChangePct,
    baseAllocationType: program.allocationType,
    rateFloorGuardTriggered: false,
    baseRawCalorieDelta: -100.0,
    baseDampedCalorieDelta: -100.0,
    baseWasClamped: false,
    frozenProgramId: program.id,
    baseMetabolicInsight: 'Metabolic trend is steady.',
  );
  return CheckInRecommendationV2(
    isDue: true,
    daysUntilNextCheckIn: 0,
    programMode: ProgramMode.coached,
    currentExpenditureKcal: expenditureKcal,
    previousAverageCalories: previousAverageCalories,
    recommendedAverageCalories: 1900.0,
    calorieDelta: -100.0,
    rawCalorieDelta: -100.0,
    dampedCalorieDelta: -100.0,
    wasClamped: false,
    silentRecompDetected: false,
    metabolicInsight: 'Metabolic trend is steady.',
    suggestedProgram: program,
    suggestedProfile: profile,
    signalSummary: signal,
    proteinProtectionEnabled: false,
    workoutSyncEnabled: false,
    weekendShiftEnabled: false,
    deficitSoftened: false,
    rateFloorGuardTriggered: false,
    excludedPartialDaysCount: 0,
    challengeSeed: 42,
    frozenBaseline: baseline,
  );
}

void main() {
  group('Wave 1a Regression Suite', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.inMemory();
    });

    tearDown(() {
      db.close();
    });

    testWidgets(
      'QuickActionsSheet Log Scale Weight captures Navigator before pop without deactivated context crash',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              home: Builder(
                builder: (ctx) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => QuickActionsSheet.show(ctx),
                      child: const Text('Open Quick Actions'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Quick Actions'));
        await tester.pumpAndSettle();
        expect(find.text('Log Scale Weight'), findsOneWidget);

        await tester.tap(find.text('Log Scale Weight'));
        await tester.pumpAndSettle();

        expect(find.byType(WeightLogModal), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'MicronutrientBreakdownSheet 36 Biomarkers captures Navigator before pop without deactivated context crash',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              home: Builder(
                builder: (ctx) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => showModalBottomSheet<void>(
                        context: ctx,
                        builder: (_) => const MicronutrientBreakdownSheet(),
                      ),
                      child: const Text('Open Micros'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Micros'));
        await tester.pumpAndSettle();
        expect(find.text('36 Biomarkers'), findsOneWidget);

        await tester.tap(find.text('36 Biomarkers'));
        await tester.pumpAndSettle();

        expect(find.byType(NutrientExplorerScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'CheckinReviewSheet displays observed 14d avg intake & trend velocity vs target and handles low expenditure',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);

        final lowExpProfile = _baseProfile(calorieFloor: 1500.0);
        db.saveUserProfile(lowExpProfile);

        final rec = _buildRecV2(
          previousAverageCalories: 2345.0,
          avgCalories7d: 1890.0,
          completeDays7d: 6,
          avgCalories14d: 1920.0,
          completeDays14d: 12,
          weeklyTrendVelocity14dPct: -0.50,
          weighInCount14d: 10,
          trendWeightKg: 80.0,
          expenditureKcal: 1400.0, // Below calorieFloor 1500 -> must not crash
          profileOverride: lowExpProfile,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              home: Scaffold(body: CheckinReviewSheet(recommendationV2: rec)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('14d Avg Intake'), findsOneWidget);
        expect(find.text('1920 kcal/day'), findsOneWidget);
        expect(find.text('2345 kcal/day'), findsNothing);
        expect(
          find.textContaining('-0.40 kg/wk vs -0.60 kg/wk'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'CheckinReviewSheet shows insufficient fallbacks when logs/weigh-ins < 3',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);

        final rec = _buildRecV2(
          previousAverageCalories: 2100.0,
          avgCalories7d: 1800.0,
          completeDays7d: 2,
          avgCalories14d: 1800.0,
          completeDays14d: 2,
          weeklyTrendVelocity14dPct: null,
          weighInCount14d: 2,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              home: Scaffold(body: CheckinReviewSheet(recommendationV2: rec)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Insufficient intake logs'), findsOneWidget);
        expect(find.text('Insufficient weigh-ins'), findsOneWidget);
      },
    );

    testWidgets(
      'PlateServingSheet gates 2.5x Raw toggle to cooked low-calorie grains/lentils only',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);

        const targets = MacroTargets(
          calories: 2000,
          proteinGrams: 150,
          carbsGrams: 200,
          fatGrams: 65,
        );

        Future<void> pumpFood(FoodItem food) async {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: PlateServingSheet(
                  food: food,
                  portionUnits: [food.defaultPortionUnit],
                  macroTargets: targets,
                  initialLoggedAt: DateTime(2026, 12, 12, 13, 0),
                  onLogConfirmed:
                      ({
                        required PortionUnit unit,
                        required double quantity,
                        required OilModifier oilModifier,
                        required DateTime loggedAt,
                      }) {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        // Dry IFCT Basmati Rice (356 kcal/100g >= 220) -> NO Raw toggle
        await pumpFood(
          const FoodItem(
            id: 1,
            uuid: 'dry_rice',
            name: 'Basmati Rice',
            category: 'Grains',
            region: 'Pan-India',
            caloriesPer100g: 356,
            proteinPer100g: 7,
            carbsPer100g: 78,
            fatPer100g: 0.6,
            fiberPer100g: 1.3,
            iconSvg: 'i1.svg',
            source: 'IFCT',
            aliases: 'chawal',
          ),
        );
        expect(find.textContaining('2.5x'), findsNothing);

        // Khichdi (140 kcal/100g, excluded dish name) -> NO Raw toggle
        await pumpFood(
          const FoodItem(
            id: 2,
            uuid: 'khichdi',
            name: 'Moong Dal Khichdi',
            category: 'Grains',
            region: 'Pan-India',
            caloriesPer100g: 140,
            proteinPer100g: 5,
            carbsPer100g: 24,
            fatPer100g: 2.5,
            fiberPer100g: 2.0,
            iconSvg: 'i1.svg',
            source: 'IFCT',
            aliases: 'khichdi',
          ),
        );
        expect(find.textContaining('2.5x'), findsNothing);

        // Cooked Steamed Rice (130 kcal/100g < 220) -> Raw toggle shown
        await pumpFood(
          const FoodItem(
            id: 3,
            uuid: 'cooked_rice',
            name: 'Steamed White Rice',
            category: 'Grains',
            region: 'Pan-India',
            caloriesPer100g: 130,
            proteinPer100g: 2.7,
            carbsPer100g: 28,
            fatPer100g: 0.3,
            fiberPer100g: 0.4,
            iconSvg: 'i1.svg',
            source: 'IFCT',
            aliases: 'bhat',
          ),
        );
        expect(find.textContaining('Raw'), findsWidgets);
      },
    );

    test(
      'DailyFoodLogsNotifier.addEntry stores food.iconSvg and updateEntry updates atomically preserving id',
      () {
        final container = ProviderContainer(
          overrides: [databaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        const food = FoodItem(
          id: 42,
          uuid: 'paneer_42',
          name: 'Paneer Bhurji',
          category: 'Dairy & Curries',
          region: 'North India',
          caloriesPer100g: 240,
          proteinPer100g: 16,
          carbsPer100g: 6,
          fatPer100g: 17,
          fiberPer100g: 1.5,
          iconSvg: 'i17.svg',
          source: 'IFCT',
          aliases: 'paneer',
        );
        final today = DateTime(2026, 12, 12, 13, 0);
        final dateStr = DateFormat('yyyy-MM-dd').format(today);
        container.read(selectedDateProvider.notifier).set(dateStr);

        final notifier = container.read(dailyFoodLogsProvider.notifier);
        final insertedId = notifier.addEntry(
          food: food,
          portionUnit: food.defaultPortionUnit,
          quantity: 1.0,
          mealType: MealType.lunch,
          oilModifier: OilModifier.standard,
          loggedAt: today,
        );

        var logs = container.read(dailyFoodLogsProvider);
        expect(logs, hasLength(1));
        expect(logs.first.id, insertedId);
        expect(logs.first.iconSvg, 'i17.svg');

        notifier.updateEntry(
          id: insertedId,
          food: food,
          portionUnit: food.defaultPortionUnit,
          quantity: 2.0,
          mealType: MealType.dinner,
          oilModifier: OilModifier.oneTsp,
          loggedAt: today,
        );

        logs = container.read(dailyFoodLogsProvider);
        expect(logs, hasLength(1));
        expect(logs.first.id, insertedId);
        expect(logs.first.servingQuantity, 2.0);
        expect(logs.first.mealType, MealType.dinner);
        expect(logs.first.iconSvg, 'i17.svg');
      },
    );

    test(
      'OilModifierDisplay canonicalizes slugs and accepts legacy aliases',
      () {
        expect(
          OilModifierDisplay.fromPreferenceSetting('none'),
          OilModifier.standard,
        );
        expect(
          OilModifierDisplay.fromPreferenceSetting('low'),
          OilModifier.oneTsp,
        );
        expect(
          OilModifierDisplay.fromPreferenceSetting('light'),
          OilModifier.oneTsp,
        );
        expect(
          OilModifierDisplay.fromPreferenceSetting('standard'),
          OilModifier.oneTbsp,
        );
        expect(
          OilModifierDisplay.fromPreferenceSetting('extra'),
          OilModifier.twoTbsp,
        );
        expect(
          OilModifierDisplay.fromPreferenceSetting('heavy'),
          OilModifier.twoTbsp,
        );
        expect(
          OilModifierDisplay.fromPreferenceSetting('generous'),
          OilModifier.twoTbsp,
        );
        expect(
          OilModifierDisplay.canonicalSlugFromSetting(
            'Extra Ghee / Restaurant Style (2 tbsp, ~240 kcal)',
          ),
          'extra',
        );
        expect(
          OilModifierDisplay.canonicalSlugFromSetting(
            'Low Oil (1 tsp, ~40 kcal)',
          ),
          'low',
        );
        expect(
          OilModifierDisplay.canonicalSlugFromSetting(
            'Zero Oil (Raw / Boiled / Steamed)',
          ),
          'none',
        );
      },
    );

    test(
      'Missing iconSvg defaults to i1.svg in FoodLogEntry and BackupCodec',
      () {
        final entry = FoodLogEntry(
          date: '2026-12-12',
          mealType: MealType.lunch,
          foodId: 1,
          foodName: 'Test',
          servingQuantity: 1,
          unitName: 'serving',
          gramWeight: 100,
          calories: 100,
          protein: 5,
          carbs: 15,
          fat: 2,
          fiber: 1,
          oilModifier: OilModifier.standard,
          loggedAt: DateTime(2026, 12, 12),
        );
        expect(entry.iconSvg, 'i1.svg');

        final decodedLog = BackupCodec.foodLogFromMap({
          'date': '2026-12-12',
          'mealType': 'lunch',
          'foodId': 1,
          'foodName': 'Test',
          'servingQuantity': 1,
          'calories': 100,
          'protein': 5,
          'carbs': 15,
          'fat': 2,
          'fiber': 1,
          'oilModifier': 'standard',
          'loggedAt': '2026-12-12T12:00:00.000',
        });
        expect(decodedLog.iconSvg, 'i1.svg');

        final decodedFood = BackupCodec.foodFromMap({
          'id': -1,
          'name': 'Custom',
        });
        expect(decodedFood.iconSvg, 'i1.svg');
      },
    );

    test(
      'ExpenditureKalmanV5 does not mutate sodium state or leave stale step prior on incomplete day',
      () {
        final kalman = ExpenditureKalmanV5(initialExpenditureKcal: 2300.0);
        for (var i = 0; i < 14; i++) {
          kalman.processDay(
            DailyExpenditureInputV5(
              date: DateTime(2026, 11, 1 + i),
              scaleWeightKg: 75.0,
              loggedIntakeKcal: 2300.0,
              isLogged: true,
              isDayComplete: true,
              sodiumMg: 2000.0,
              steps: i < 10 ? 6000 : 12000,
              stepSource: 'health_connect',
            ),
          );
        }

        final state = kalman.processDay(
          DailyExpenditureInputV5(
            date: DateTime(2026, 11, 15),
            scaleWeightKg: 75.2,
            loggedIntakeKcal: 900.0,
            isLogged: true,
            isDayComplete: false,
            sodiumMg: 9000.0,
            steps: 14000,
            stepSource: 'health_connect',
          ),
        );

        expect(state.isDayComplete, isFalse);
        expect(kalman.lastMuStepKcal, 0.0);
        expect(kalman.lastQeStepExtra, 0.0);
      },
    );

    test(
      'ChallengeNutrientEvaluator computes spoon units (tsp/tbsp) by gram_weight / expGrams',
      () {
        db.insertFood(
          const FoodItem(
            id: 100,
            uuid: 'spinach',
            name: 'Spinach',
            category: 'Vegetables',
            region: 'Pan-India',
            caloriesPer100g: 23,
            proteinPer100g: 2.9,
            carbsPer100g: 3.6,
            fatPer100g: 0.4,
            fiberPer100g: 2.2,
            iconSvg: 'i1.svg',
            source: 'IFCT',
            aliases: 'palak',
          ),
        );

        // Log 1 tsp (5g) of spinach -> should NOT satisfy 1 full serving (100g)
        db.insertFoodLog(
          FoodLogEntry(
            date: '2026-12-10',
            mealType: MealType.lunch,
            foodId: 100,
            foodName: 'Spinach',
            servingQuantity: 1.0,
            unitName: 'tsp',
            gramWeight: 5.0,
            calories: 2.0,
            protein: 0.2,
            carbs: 0.2,
            fat: 0.0,
            fiber: 0.1,
            oilModifier: OilModifier.standard,
            loggedAt: DateTime(2026, 12, 10, 13, 0),
          ),
        );

        final challenge = WeeklyChallengeModel(
          id: 'ch_tsp_test',
          userId: db.currentUserId,
          type: ChallengeType.micronutrientFix,
          title: 'Iron Boost',
          description: '1 serving spinach',
          targetMetric: 'iron',
          targetValue: 1,
          unit: 'days',
          weekStartDate: DateTime(2026, 12, 7),
          weekEndDate: DateTime(2026, 12, 13),
          createdAt: DateTime(2026, 12, 7),
          ruleKind: 'hint_food_or_nutrient_days',
          hintFoodIds: const [100],
          rulePayload: jsonEncode({
            'metric': 'nutrient_rda',
            'nutrientId': 999,
            'rdaThreshold': 9999,
            'requiredServingsPerFood': {'100': 1},
          }),
        );

        final eval = ChallengeRuleEvaluator.evaluate(
          db.rawDb,
          challenge,
          userId: db.currentUserId,
          startStr: '2026-12-07',
          endStr: '2026-12-13',
          proteinTargetG: 140,
          dailyCalorieTargetKcal: 2000,
          referenceDate: DateTime(2026, 12, 12),
        );

        expect(eval.hitDates, isEmpty);
      },
    );

    test(
      'ChallengeRuleEvaluator respects day_completions is_complete = 0 for spike_800_kcal_day and fast_20h_completed',
      () {
        db.insertFoodLog(
          FoodLogEntry(
            date: '2026-12-10',
            mealType: MealType.lunch,
            foodId: 1,
            foodName: 'Chicken Breast',
            servingQuantity: 2.0,
            unitName: 'serving',
            gramWeight: 300.0,
            calories: 820.0,
            protein: 80.0,
            carbs: 10.0,
            fat: 15.0,
            fiber: 2.0,
            oilModifier: OilModifier.standard,
            loggedAt: DateTime(2026, 12, 10, 13, 0),
          ),
        );
        db.rawDb.execute('''
          INSERT INTO fasting_sessions (id, user_id, protocol, start_time, target_end_time, actual_end_time, state)
          VALUES ('fast_1', '${db.currentUserId}', '20:4', '2026-12-09T18:00:00.000', '2026-12-10T14:00:00.000', '2026-12-10T15:00:00.000', 'completed');
        ''');
        // Explicitly exclude 2026-12-10 in day_completions
        db.expenditureDao.setDayComplete(
          '2026-12-10',
          false,
          userId: db.currentUserId,
        );

        final spikeChallenge = WeeklyChallengeModel(
          id: 'ch_spike',
          userId: db.currentUserId,
          type: ChallengeType.proteinAnchor,
          title: '800 kcal Spike',
          description: 'Wildcard',
          targetMetric: 'spike_800_kcal_day',
          targetValue: 1,
          unit: 'days',
          weekStartDate: DateTime(2026, 12, 7),
          weekEndDate: DateTime(2026, 12, 13),
          createdAt: DateTime(2026, 12, 7),
          rulePayload: jsonEncode({'metric': 'spike_800_kcal_day'}),
        );
        final fastChallenge = WeeklyChallengeModel(
          id: 'ch_fast',
          userId: db.currentUserId,
          type: ChallengeType.proteinAnchor,
          title: '20h Fast',
          description: 'Wildcard',
          targetMetric: 'fast_20h_completed',
          targetValue: 1,
          unit: 'days',
          weekStartDate: DateTime(2026, 12, 7),
          weekEndDate: DateTime(2026, 12, 13),
          createdAt: DateTime(2026, 12, 7),
          rulePayload: jsonEncode({'metric': 'fast_20h_completed'}),
        );

        final spikeEval = ChallengeRuleEvaluator.evaluate(
          db.rawDb,
          spikeChallenge,
          userId: db.currentUserId,
          startStr: '2026-12-07',
          endStr: '2026-12-13',
          proteinTargetG: 140,
          dailyCalorieTargetKcal: 2000,
          referenceDate: DateTime(2026, 12, 12),
        );
        final fastEval = ChallengeRuleEvaluator.evaluate(
          db.rawDb,
          fastChallenge,
          userId: db.currentUserId,
          startStr: '2026-12-07',
          endStr: '2026-12-13',
          proteinTargetG: 140,
          dailyCalorieTargetKcal: 2000,
          referenceDate: DateTime(2026, 12, 12),
        );

        expect(spikeEval.autoCompleteDates, isEmpty);
        expect(spikeEval.hitDates, isEmpty);
        expect(fastEval.autoCompleteDates, isEmpty);
        expect(fastEval.hitDates, isEmpty);
      },
    );

    test(
      'ProfileDao.clearAllData deletes custom foods (id < 0) & barcode_cache while preserving bundled foods (id > 0) & catalog markers',
      () async {
        db.insertFood(
          const FoodItem(
            id: 10,
            uuid: 'bundled_10',
            name: 'Bundled Dal',
            category: 'Dal',
            region: 'Pan-India',
            caloriesPer100g: 116,
            proteinPer100g: 7,
            carbsPer100g: 18,
            fatPer100g: 2,
            fiberPer100g: 4,
            iconSvg: 'i1.svg',
            source: 'IFCT',
            aliases: '',
          ),
        );
        db.insertFood(
          const FoodItem(
            id: -1,
            uuid: 'custom_1',
            name: 'My Custom Shake',
            category: 'Custom',
            region: 'Custom',
            caloriesPer100g: 200,
            proteinPer100g: 30,
            carbsPer100g: 10,
            fatPer100g: 4,
            fiberPer100g: 2,
            iconSvg: 'i1.svg',
            source: 'Custom',
            aliases: '',
          ),
        );
        db.rawDb.execute('''
          INSERT INTO barcode_cache (barcode, food_name, serving_size_g,
            calories, protein, carbs, fat, fiber, cached_at)
          VALUES ('8901234567890', 'Packaged Oats', 100.0, 380, 12, 65, 7, 10, '2026-12-12T00:00:00Z');
        ''');
        db.setSetting('bundled_catalog_version', '2');
        db.setSetting('default_oil_modifier', 'extra');

        final fakeAuth = _FakeAuthRepo();
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            authRepositoryProvider.overrideWithValue(fakeAuth),
          ],
        );
        addTearDown(container.dispose);

        final initialEpoch = container.read(userDataEpochProvider);
        await container.read(authNotifierProvider.notifier).signInWithGoogle();
        await container.read(authNotifierProvider.notifier).signOut();

        expect(
          container.read(userDataEpochProvider),
          greaterThan(initialEpoch),
        );
        expect(
          db.rawDb.select('SELECT id FROM foods;').map((r) => r['id']).toList(),
          equals([10]),
        );
        expect(db.rawDb.select('SELECT * FROM barcode_cache;'), isEmpty);
        expect(db.getSetting('bundled_catalog_version', ''), '2');
        expect(db.getSetting('default_oil_modifier', ''), '');

        // FirebaseAuthRepository.dispose closes authStateChanges cleanly
        final repo = FirebaseAuthRepository(db: db);
        await repo.dispose();
      },
    );
  });
}
