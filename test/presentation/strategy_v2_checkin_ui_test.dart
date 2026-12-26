import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/coaching_engine.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/strategy_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/strategy/checkin_history_sheet.dart';
import 'package:sique/presentation/widgets/strategy/checkin_review_sheet.dart';
import 'package:sique/presentation/widgets/strategy/goal_and_metabolic_hero_card.dart';
import 'package:sique/presentation/widgets/strategy/seven_day_distribution_chart.dart';
import 'package:sique/presentation/widgets/weekly_challenge_card.dart';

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
       1, '|vegan|vegetarian|', '', 1, 1);
  ''');
  db.rawDb.execute('''
    INSERT INTO portion_units (food_id, unit_name, gram_weight, is_default)
    VALUES
      (901, 'Bowl (100g)', 100, 1),
      (902, 'Katori Dry (30g)', 30, 1),
      (903, 'Tbsp (15g)', 15, 1);
  ''');
  db.rawDb.execute('''
    INSERT OR REPLACE INTO food_nutrients (food_id, nutrient_id, amount_per_100g)
    VALUES (901, 1, 2.7), (902, 1, 6.7), (903, 1, 8.8);
  ''');
}

WeeklyChallengeModel _sampleChallenge({
  required String id,
  required String title,
  bool isWildcard = false,
}) {
  return WeeklyChallengeModel(
    id: id,
    userId: 'default_user',
    type: isWildcard ? ChallengeType.proteinAnchor : ChallengeType.fiberBuilder,
    title: title,
    description: 'Sample description for $title',
    targetMetric: isWildcard ? 'protein_days' : 'fiber_days',
    targetValue: 4.0,
    currentValue: 0.0,
    unit: 'days',
    weekStartDate: DateTime(2026, 5, 18),
    weekEndDate: DateTime(2026, 5, 24),
    createdAt: DateTime(2026, 5, 18),
    templateId: isWildcard ? 'wc_protein_anchor' : 'nut_fiber_boost',
    ruleKind: 'days_hit',
    isWildcard: isWildcard,
  );
}

CheckInRecommendationV2 _buildCustomV2({
  required WeeklyMacroProgram baseProgram,
  required UserProfile baseProfile,
  bool isDue = true,
  int daysUntilNextCheckIn = 0,
  ProgramMode programMode = ProgramMode.coached,
  double recommendedCalories = 1850.0,
  String? intakeWeightDisagreementNotice,
  List<CheckInModificationOption> availableModifications = const [],
  List<WeeklyChallengeModel> proposedChallenges = const [],
}) {
  final suggestedProgram = baseProgram.copyWith(
    id: 'frozen_prog_1',
    mode: programMode,
    dailyAverageCalories: recommendedCalories,
  );
  final suggestedProfile = baseProfile.copyWith(programMode: programMode);
  final summary = CheckInSignalSummary(
    asOfDateStr: '2026-05-20',
    expenditureKcal: 2350.0,
    expenditureConfidence: 0.85,
    trendWeightKg: 74.2,
    weeklyTrendVelocity14dPct: -0.45,
    weighInCount7d: 6,
    weighInCount14d: 12,
    loggingAdherencePct7d: 86.0,
    completeDays7d: 6,
    excludedPartialDaysCount: 1,
    avgCalories7d: 1920.0,
    avgProteinG7d: 135.0,
    proteinCompliancePct7d: 78.0,
    avgFiberG7d: 26.0,
    silentRecompActive: false,
    workoutCount7d: 3,
    workoutLoadDelta7dVs21dKcal: 40.0,
    completedFasts7d: 0,
    isIn14dGoalStartCooldown: false,
    isIn14dDietBreakOrRefeedCooldown: false,
    proteinProtectionTriggered: false,
    deficitSoftened: false,
    rateFloorGuardTriggered: false,
  );
  final baseline = CheckInFrozenBaseline(
    profile: baseProfile,
    currentProgram: baseProgram,
    evaluationDate: DateTime(2026, 5, 20),
    expenditureKcal: 2350.0,
    kalmanConfidence: 0.85,
    silentRecompActive: false,
    baseRecommendedAverageCalories: recommendedCalories,
    baseProteinPreference: baseProfile.proteinPreference,
    baseWeeklyRateOfChangePct: baseProfile.weeklyRateOfChangePct,
    baseAllocationType: baseProgram.allocationType,
    rateFloorGuardTriggered: false,
    baseRawCalorieDelta: recommendedCalories - baseProgram.dailyAverageCalories,
    baseDampedCalorieDelta:
        recommendedCalories - baseProgram.dailyAverageCalories,
    baseWasClamped: false,
    frozenProgramId: 'frozen_prog_1',
    baseMetabolicInsight: 'Expenditure is steady at 2350 kcal.',
  );

  return CheckInRecommendationV2(
    isDue: isDue,
    daysUntilNextCheckIn: daysUntilNextCheckIn,
    programMode: programMode,
    currentExpenditureKcal: 2350.0,
    previousAverageCalories: baseProgram.dailyAverageCalories,
    recommendedAverageCalories: recommendedCalories,
    calorieDelta: recommendedCalories - baseProgram.dailyAverageCalories,
    rawCalorieDelta: recommendedCalories - baseProgram.dailyAverageCalories,
    dampedCalorieDelta: recommendedCalories - baseProgram.dailyAverageCalories,
    wasClamped: false,
    silentRecompDetected: false,
    metabolicInsight: 'Expenditure is steady at 2350 kcal.',
    suggestedProgram: suggestedProgram,
    suggestedProfile: suggestedProfile,
    signalSummary: summary,
    availableModifications: availableModifications,
    proteinProtectionEnabled: false,
    workoutSyncEnabled: false,
    weekendShiftEnabled: false,
    deficitSoftened: false,
    rateFloorGuardTriggered: false,
    intakeWeightDisagreementNotice: intakeWeightDisagreementNotice,
    excludedPartialDaysCount: 1,
    proposedChallenges: proposedChallenges,
    challengeSeed: 424242,
    frozenBaseline: baseline,
  );
}

void main() {
  group('Task 6.3 Strategy Hub, Frozen CheckInReviewSheet & History Revert', () {
    late AppDatabase db;
    late DateTime fixedNow;
    late UserProfile baseProfile;
    late WeeklyMacroProgram baseProgram;

    setUp(() {
      db = AppDatabase.inMemory();
      db.setSetting('onboarding_completed', 'true');
      db.setSetting('strategy_program_finalized', 'true');
      fixedNow = DateTime(2026, 5, 20, 10, 0);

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
        baselineExpenditureKcal: 2350.0,
      );
      db.saveUserProfile(baseProfile);

      baseProgram = CoachingEngine.buildWeeklyProgram(
        profile: baseProfile,
        expenditureKcal: 2350.0,
        style: MacroProgramStyle.balanced,
        allocationType: DayAllocationType.even,
        workoutDays: const {1, 3, 5},
        programStartDate: DateTime(2026, 5, 1),
        lastCheckInDate: DateTime(2026, 5, 10),
      );
      db.saveCoachingProgram(baseProgram);
      _seedVerifiedWholeFoods(db);
    });

    tearDown(() {
      db.close();
    });

    Widget wrap(Widget child, {double textScale = 1.0}) {
      return ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => fixedNow),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          builder: (context, widget) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: widget!,
          ),
          home: Scaffold(body: child),
        ),
      );
    }

    testWidgets(
      'Frozen CheckinReviewSheet ignores concurrent background food log added after open',
      (tester) async {
        await tester.pumpWidget(wrap(const CheckinReviewSheet()));
        await tester.pumpAndSettle();

        final element = tester.element(find.byType(CheckinReviewSheet));
        final container = ProviderScope.containerOf(element);
        final initialV2 = container.read(checkInRecommendationV2Provider);
        final frozenCalories = initialV2.recommendedAverageCalories.round();
        final frozenChallengeIds = initialV2.proposedChallenges
            .map((c) => c.id)
            .toList();

        expect(find.text('$frozenCalories'), findsWidgets);

        // Simulate concurrent background food log arriving AFTER sheet opened.
        db.insertFoodLog(
          FoodLogEntry(
            id: 0,
            date: '2026-05-20',
            mealType: MealType.dinner,
            foodId: 902,
            foodName: 'Moong Dal Whole',
            servingQuantity: 5,
            unitName: 'Katori Dry (30g)',
            gramWeight: 150,
            calories: 1800,
            protein: 90,
            carbs: 200,
            fat: 40,
            fiber: 30,
            oilModifier: OilModifier.standard,
            loggedAt: fixedNow,
          ),
        );
        container.read(foodLogsRevisionProvider.notifier).bump();
        await tester.pumpAndSettle();

        // Displayed calories remain frozen at initial snapshot.
        expect(find.text('$frozenCalories'), findsWidgets);

        // Accept & Update Program commits the frozen challenges & calories.
        final acceptBtn = find.text('Accept & Update Program');
        await tester.ensureVisible(acceptBtn);
        await tester.pumpAndSettle();
        await tester.tap(acceptBtn);
        await tester.pumpAndSettle();

        final committedChallenges = db.challengesDao.getActiveChallenges(
          userId: 'default_user',
        );
        expect(
          committedChallenges.map((c) => c.id).toList(),
          equals(frozenChallengeIds),
        );
        expect(
          container
              .read(weeklyMacroProgramProvider)
              .dailyAverageCalories
              .round(),
          equals(frozenCalories),
        );
      },
    );

    testWidgets(
      'CheckinReviewSheet renders read-only preview when !isDue (no commit CTAs)',
      (tester) async {
        final previewV2 = _buildCustomV2(
          baseProgram: baseProgram,
          baseProfile: baseProfile,
          isDue: false,
          daysUntilNextCheckIn: 4,
          proposedChallenges: [
            _sampleChallenge(id: 'c1', title: 'Hit 30g Fiber'),
          ],
        );

        await tester.pumpWidget(
          wrap(CheckinReviewSheet(recommendationV2: previewV2)),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Preview'), findsWidgets);
        expect(find.textContaining('4 days'), findsWidgets);
        expect(find.text('Accept & Update Program'), findsNothing);
        expect(find.text('Keep Current Program'), findsNothing);
        expect(find.text('Roll Over Weekly Challenges'), findsNothing);
        expect(find.text('Skip This Week'), findsNothing);
      },
    );

    testWidgets(
      'CheckinReviewSheet in Manual mode renders Roll Over Weekly Challenges & Skip This Week CTAs',
      (tester) async {
        final manualV2 = _buildCustomV2(
          baseProgram: baseProgram,
          baseProfile: baseProfile,
          isDue: true,
          programMode: ProgramMode.manual,
          recommendedCalories: baseProgram.dailyAverageCalories,
          proposedChallenges: [
            _sampleChallenge(id: 'c_man_1', title: 'Manual Focus Challenge'),
          ],
        );

        await tester.pumpWidget(
          wrap(CheckinReviewSheet(recommendationV2: manualV2)),
        );
        await tester.pumpAndSettle();

        final rolloverBtn = find.text('Roll Over Weekly Challenges');
        expect(rolloverBtn, findsOneWidget);
        expect(find.text('Skip This Week'), findsOneWidget);
        expect(find.text('Accept & Update Program'), findsNothing);

        await tester.ensureVisible(rolloverBtn);
        await tester.pumpAndSettle();
        await tester.tap(rolloverBtn);
        await tester.pumpAndSettle();

        final active = db.challengesDao.getActiveChallenges(
          userId: 'default_user',
        );
        expect(active.map((c) => c.id), contains('c_man_1'));
      },
    );

    testWidgets(
      'CheckinReviewSheet shows Intake and weight trend disagree notice & toggles Coached chips via frozen branch',
      (tester) async {
        final v2WithNotice = _buildCustomV2(
          baseProgram: baseProgram,
          baseProfile: baseProfile,
          isDue: true,
          intakeWeightDisagreementNotice:
              'Intake and weight trend disagree — holding calories steady.',
          availableModifications: const [
            CheckInModificationOption(
              kind: CheckInModificationKind.proteinProtection,
              title: 'Protein Protection',
              description: 'Bump protein tier to protect lean mass',
              isEnabled: false,
              calorieEffectKcal: 0,
            ),
          ],
          proposedChallenges: [
            _sampleChallenge(
              id: 'c_w1',
              title: 'Protein Anchor',
              isWildcard: true,
            ),
          ],
        );

        await tester.pumpWidget(
          wrap(CheckinReviewSheet(recommendationV2: v2WithNotice)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Intake and weight trend disagree'), findsOneWidget);
        expect(find.text('Protein Protection'), findsOneWidget);

        await tester.tap(find.text('Protein Protection'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Protein Protection'), findsOneWidget);
      },
    );

    testWidgets(
      'CheckinHistorySheet Revert Last Check-In warns that new-week challenge progress will be discarded and restores state',
      (tester) async {
        final priorChallenge = _sampleChallenge(
          id: 'old_c1',
          title: 'Prior Week Challenge',
        );
        db.challengesDao.replaceActiveChallenges([
          priorChallenge,
        ], userId: 'default_user');

        final v2 = _buildCustomV2(
          baseProgram: baseProgram,
          baseProfile: baseProfile,
          isDue: true,
          recommendedCalories: 1850.0,
          proposedChallenges: [
            _sampleChallenge(id: 'new_c1', title: 'New Week Challenge'),
          ],
        );

        await tester.pumpWidget(wrap(const CheckinHistorySheet()));
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(CheckinHistorySheet)),
        );
        container.read(weeklyMacroProgramProvider.notifier).applyCheckInV2(v2);
        await tester.pumpAndSettle();

        expect(
          container.read(weeklyMacroProgramProvider).dailyAverageCalories,
          equals(1850.0),
        );
        expect(
          db.challengesDao.getActiveChallenges(userId: 'default_user').first.id,
          equals('new_c1'),
        );

        final revertBtn = find.byKey(const Key('revert_last_checkin_btn'));
        expect(revertBtn, findsOneWidget);
        expect(tester.getSize(revertBtn).height, greaterThanOrEqualTo(44.0));

        await tester.tap(revertBtn);
        await tester.pumpAndSettle();

        expect(
          find.textContaining('new-week challenge progress will be discarded'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('confirm_revert_checkin_btn')));
        await tester.pumpAndSettle();

        expect(
          container.read(weeklyMacroProgramProvider).dailyAverageCalories,
          equals(baseProgram.dailyAverageCalories),
        );
        expect(
          db.challengesDao.getActiveChallenges(userId: 'default_user').first.id,
          equals('old_c1'),
        );
      },
    );

    testWidgets(
      'Minimal 3-card StrategyScreen renders at 320px width and 1.5x text scale with zero overflows',
      (tester) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        db.challengesDao.replaceActiveChallenges([
          _sampleChallenge(id: 's_c1', title: 'Fiber Builder'),
          _sampleChallenge(
            id: 's_c2',
            title: 'Wildcard Boost',
            isWildcard: true,
          ),
        ], userId: 'default_user');

        await tester.pumpWidget(wrap(const StrategyScreen(), textScale: 1.5));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(GoalAndMetabolicHeroCard), findsOneWidget);
        expect(find.byType(SevenDayDistributionChart), findsOneWidget);
        expect(find.byType(WeeklyChallengesSection), findsOneWidget);
        expect(find.byIcon(Icons.water_drop_rounded), findsNothing);
      },
    );
  });
}
