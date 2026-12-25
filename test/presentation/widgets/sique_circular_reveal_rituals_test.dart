import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/onboarding/cards/card_07_save_strategy.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_sheet_depth_host.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
import 'package:sique/presentation/widgets/sique_theme_wipe.dart';
import 'package:sique/presentation/widgets/strategy/checkin_review_sheet.dart';

WeeklyMacroProgram _sampleProgram() => WeeklyMacroProgram(
      id: 'prog_test_1',
      style: MacroProgramStyle.balanced,
      mode: ProgramMode.coached,
      allocationType: DayAllocationType.even,
      workoutDays: const {1, 3, 5},
      dailyAverageCalories: 2000,
      days: const [
        DayMacroTarget(
          dayOfWeek: 1,
          dayName: 'Mon',
          isWorkoutDay: true,
          calories: 2000,
          proteinGrams: 150,
          carbsGrams: 220,
          fatGrams: 58,
        ),
      ],
      createdAt: DateTime(2026, 5, 18),
      lastCheckInDate: DateTime(2026, 5, 18),
    );

UserProfile _sampleProfile() => const UserProfile(
      id: 'active_user',
      name: 'Athlete',
      currentWeightKg: 75,
      targetWeightKg: 70,
      heightCm: 175,
      age: 28,
      isMale: true,
      goalType: GoalType.fatLoss,
      programMode: ProgramMode.coached,
      weeklyRateOfChangePct: -0.5,
      proteinPreference: ProteinPreference.high,
      calorieFloor: 1500,
      baselineExpenditureKcal: 2350,
    );

CheckInRecommendationV2 _buildDueCoachedRec({
  required WeeklyMacroProgram baseProgram,
  required UserProfile baseProfile,
  double recommendedCalories = 1850.0,
}) {
  final suggestedProgram = baseProgram.copyWith(
    id: 'frozen_prog_1',
    mode: ProgramMode.coached,
    dailyAverageCalories: recommendedCalories,
  );
  final suggestedProfile = baseProfile.copyWith(
    programMode: ProgramMode.coached,
  );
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
    isDue: true,
    daysUntilNextCheckIn: 0,
    programMode: ProgramMode.coached,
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
    availableModifications: const [],
    proteinProtectionEnabled: false,
    workoutSyncEnabled: false,
    weekendShiftEnabled: false,
    deficitSoftened: false,
    rateFloorGuardTriggered: false,
    excludedPartialDaysCount: 1,
    proposedChallenges: const [],
    challengeSeed: 424242,
    frozenBaseline: baseline,
  );
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.inMemory();
  });

  tearDown(() {
    resetSiqueToastStackForTesting();
    db.close();
  });

  group('SiqueThemeWipeHost circular reveal rituals', () {
    testWidgets(
      'triggerWipe remains backward-compatible and calls onSwitchTheme cleanly in test binding',
      (tester) async {
        var switched = false;

        await tester.pumpWidget(
          SiqueThemeWipeHost(
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    SiqueThemeWipeHost.maybeOf(context)?.triggerWipe(
                      origin: const Offset(120, 120),
                      onSwitchTheme: () => switched = true,
                    );
                  },
                  child: const Text('Toggle Theme'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Toggle Theme'));
        await tester.pumpAndSettle();

        final hostStacks = tester.widgetList<Stack>(
          find.descendant(
            of: find.byType(SiqueThemeWipeHost),
            matching: find.byType(Stack),
          ),
        );
        expect(hostStacks, isNotEmpty);
        final rootStack = hostStacks.first;
        expect(rootStack.textDirection, TextDirection.ltr);
        expect(rootStack.alignment, Alignment.topLeft);

        expect(switched, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'triggerReveal invokes onCommit before onComplete cleanly under test binding and disableAnimations',
      (tester) async {
        final callOrder = <String>[];

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: SiqueThemeWipeHost(
              child: MaterialApp(
                theme: AppTheme.darkTheme,
                home: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () {
                      SiqueThemeWipeHost.maybeOf(context)?.triggerReveal(
                        origin: const Offset(200, 300),
                        edgeTintColor: context.sc.accent,
                        onCommit: () => callOrder.add('commit'),
                        onComplete: () => callOrder.add('complete'),
                      );
                    },
                    child: const Text('Launch Reveal'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Launch Reveal'));
        await tester.pumpAndSettle();

        expect(callOrder, equals(['commit', 'complete']));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'CheckinReviewSheet Accept removes modal route without deactivated-context errors and shows confirmation snackbar',
      (tester) async {
        final baseProgram = _sampleProgram();
        final baseProfile = _sampleProfile();
        final rec = _buildDueCoachedRec(
          baseProgram: baseProgram,
          baseProfile: baseProfile,
        );
        final depthController = SiqueSheetDepthController();
        addTearDown(depthController.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              clockProvider.overrideWithValue(() => DateTime(2026, 5, 20, 9)),
            ],
            child: SiqueThemeWipeHost(
              child: SiqueSheetDepthScope(
                controller: depthController,
                child: MaterialApp(
                  theme: AppTheme.darkTheme,
                  home: Scaffold(
                    body: Center(
                      child: Builder(
                        builder: (context) => ElevatedButton(
                          onPressed: () {
                            showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              builder: (_) => CheckinReviewSheet(
                                recommendationV2: rec,
                              ),
                            );
                          },
                          child: const Text('Open Check-In'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Check-In'));
        await tester.pumpAndSettle();

        expect(find.byType(CheckinReviewSheet), findsOneWidget);

        final acceptBtn = find.text('Accept & Update Program');
        expect(acceptBtn, findsOneWidget);
        await tester.tap(acceptBtn);
        await tester.pumpAndSettle();

        expect(find.byType(CheckinReviewSheet), findsNothing);
        expect(find.byType(SiqueToastCard), findsOneWidget);
        expect(find.text('Strategy updated for the week'), findsOneWidget);
        expect(depthController.progress, 0.0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Card07SaveStrategy invokes onFinishWithOrigin with non-null Offset',
      (tester) async {
        db.saveAccountSession(
          UserAccount.fromGoogle(
            googleUserId: 'test_google_id',
            displayName: 'Test Athlete',
            email: 'athlete@sique.app',
          ),
        );

        Offset? receivedOrigin;
        var legacyCalled = false;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              clockProvider.overrideWithValue(() => DateTime(2026, 5, 20, 9)),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Card07SaveStrategy(
                  program: _sampleProgram(),
                  onFinish: () => legacyCalled = true,
                  onFinishWithOrigin: (origin) => receivedOrigin = origin,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('step_24_continue_btn')));
        await tester.pumpAndSettle();

        expect(receivedOrigin, isNotNull);
        expect(legacyCalled, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Card07SaveStrategy falls back cleanly to onFinish when onFinishWithOrigin is omitted',
      (tester) async {
        db.saveAccountSession(
          UserAccount.fromGoogle(
            googleUserId: 'test_google_id_2',
            displayName: 'Test Athlete 2',
            email: 'athlete2@sique.app',
          ),
        );

        var legacyCalled = false;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              clockProvider.overrideWithValue(() => DateTime(2026, 5, 20, 9)),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Card07SaveStrategy(
                  program: _sampleProgram(),
                  onFinish: () => legacyCalled = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('step_24_continue_btn')));
        await tester.pumpAndSettle();

        expect(legacyCalled, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
