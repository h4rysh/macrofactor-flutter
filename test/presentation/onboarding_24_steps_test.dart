import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/onboarding/cards/card_02_biometrics.dart';
import 'package:sique/presentation/screens/onboarding/cards/card_03_weight_pacing.dart';
import 'package:sique/presentation/screens/onboarding/onboarding_flow_screen.dart';
import 'package:sqlite3/sqlite3.dart';
import '../mocks/fake_auth_repository.dart';

void main() {
  group('7-Card Honest Onboarding Flow & Clinical Guardrail Tests', () {
    late Database rawDb;
    late AppDatabase db;
    late FakeAuthRepository fakeAuth;

    setUp(() {
      rawDb = sqlite3.openInMemory();
      db = AppDatabase(rawDb);
      db.initUserTables();
      fakeAuth = FakeAuthRepository();
    });

    tearDown(() {
      db.close();
    });

    Widget createTestWidget(Widget child) {
      return ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          authRepositoryProvider.overrideWithValue(fakeAuth),
        ],
        child: MaterialApp(home: Scaffold(body: child)),
      );
    }

    testWidgets(
      '1. Card 2 Age Lock: blocks progression when age < 18 with guardrail banner',
      (tester) async {
        tester.view.physicalSize = const Size(450, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        bool continued = false;

        await tester.pumpWidget(
          createTestWidget(
            Card02Biometrics(
              initialIsMale: true,
              initialAge: 17,
              initialHeightCm: 175.0,
              initialWeightKg: 70.0,
              onBiometricsChanged:
                  ({
                    required isMale,
                    required age,
                    required heightCm,
                    required weightKg,
                  }) {},
              onNext: () => continued = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Guardrail banner must be visible
        expect(
          find.byKey(const Key('step_03_age_guardrail_banner')),
          findsOneWidget,
        );
        expect(find.text('Age 18+ Required'), findsOneWidget);

        // Continue button must be disabled (tapping does nothing)
        await tester.tap(
          find.byKey(const Key('onboarding_card_2_continue_btn')),
        );
        await tester.pumpAndSettle();
        expect(continued, isFalse);
      },
    );

    testWidgets(
      '2. Card 3 BMI Guardrail: blocks progression when target BMI < 18.5 for fat loss',
      (tester) async {
        tester.view.physicalSize = const Size(450, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        double? submittedTarget;
        bool continued = false;

        // 45 kg at 175 cm => BMI = 45 / (1.75^2) = 14.7 (< 18.5)
        await tester.pumpWidget(
          createTestWidget(
            Card03WeightPacing(
              goalType: GoalType.fatLoss,
              currentWeightKg: 75.0,
              heightCm: 175.0,
              initialTargetWeightKg: 45.0,
              initialRatePct: -0.5,
              onPacingChanged: ({required targetWeightKg, required ratePct}) {
                submittedTarget = targetWeightKg;
              },
              onNext: () => continued = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Guardrail banner must be displayed
        expect(
          find.byKey(const Key('step_15_bmi_guardrail_banner')),
          findsOneWidget,
        );
        expect(
          find.textContaining('clinical underweight range (< 18.5)'),
          findsOneWidget,
        );

        // Continue button is disabled
        await tester.tap(find.byKey(const Key('step_15_continue_btn')));
        await tester.pumpAndSettle();
        expect(continued, isFalse);

        // Change target weight to safe 65 kg (BMI ~ 21.2)
        await tester.enterText(
          find.byKey(const Key('step_15_target_weight_input')),
          '65.0',
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('step_15_bmi_guardrail_banner')),
          findsNothing,
        );
        await tester.tap(find.byKey(const Key('step_15_continue_btn')));
        await tester.pumpAndSettle();

        expect(continued, isTrue);
        expect(submittedTarget, equals(65.0));
      },
    );

    testWidgets(
      '3. Card 2 Height & Weight Unit Toggles work seamlessly (cm/ft & kg/lb)',
      (tester) async {
        tester.view.physicalSize = const Size(450, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        bool continued = false;
        await tester.pumpWidget(
          createTestWidget(
            Card02Biometrics(
              initialIsMale: true,
              initialAge: 28,
              initialHeightCm: 180.0,
              initialWeightKg: 80.0,
              onBiometricsChanged:
                  ({
                    required isMale,
                    required age,
                    required heightCm,
                    required weightKg,
                  }) {},
              onNext: () => continued = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Default cm chip
        expect(find.byKey(const Key('step_04_unit_toggle_cm')), findsOneWidget);

        // Switch to Imperial (ft/in)
        await tester.tap(find.byKey(const Key('step_04_unit_toggle_ft')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('step_04_feet_input')), findsOneWidget);
        expect(find.byKey(const Key('step_04_inches_input')), findsOneWidget);

        // Weight slider + numeric input + lb toggle
        expect(find.byKey(const Key('step_05_weight_slider')), findsOneWidget);
        expect(find.byKey(const Key('step_05_weight_input')), findsOneWidget);

        await tester.tap(find.byKey(const Key('step_05_unit_toggle_lb')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('onboarding_card_2_continue_btn')),
        );
        await tester.pumpAndSettle();
        expect(continued, isTrue);
      },
    );

    testWidgets('4. Resume after restart: restores persisted onboarding_step', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(450, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Simulate earlier progress saved at step 3 (0-indexed => step 4)
      db.setSetting('onboarding_step', '3');

      await tester.pumpWidget(createTestWidget(const OnboardingFlowScreen()));
      await tester.pumpAndSettle();

      // Renders Step 4 of 7 directly
      expect(find.text('Step 4 of 7'), findsOneWidget);
      expect(find.textContaining('Activity & Training'), findsOneWidget);
    });
  });
}
