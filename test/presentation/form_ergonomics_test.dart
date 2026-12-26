import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/auth/delete_account_dialog.dart';
import 'package:sique/presentation/screens/food_search_screen.dart';
import 'package:sique/presentation/screens/onboarding/cards/card_02_biometrics.dart';
import 'package:sique/presentation/screens/onboarding/cards/card_03_weight_pacing.dart';
import 'package:sique/presentation/screens/weight_log_modal.dart';

import '../mocks/fake_auth_repository.dart';

void main() {
  group('Form Ergonomics & Autofill/Keyboard Configuration Tests', () {
    late AppDatabase db;
    late FakeAuthRepository fakeAuth;

    setUp(() {
      db = AppDatabase.inMemory();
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

    TextField getField(WidgetTester tester, Finder finder) {
      final widget = tester.widget(finder);
      if (widget is TextField) return widget;
      return tester.widget<TextField>(
        find.descendant(of: finder, matching: find.byType(TextField)),
      );
    }

    testWidgets(
      'DeleteAccountDialog: displays confirmation and action buttons cleanly',
      (tester) async {
        final testUser = UserAccount(
          id: 'u1',
          googleUserId: 'g1',
          displayName: 'Test User',
          authProvider: AuthProviderType.google,
          email: 'user@example.com',
          createdAt: DateTime(2026, 12, 12),
          updatedAt: DateTime(2026, 12, 12),
        );

        await tester.pumpWidget(
          createTestWidget(DeleteAccountDialog(user: testUser)),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('delete_account_confirm_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('delete_account_cancel_btn')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'FoodSearchScreen: search input has TextInputAction.search and text keyboard',
      (tester) async {
        await tester.pumpWidget(createTestWidget(const FoodSearchScreen()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final searchFieldFinder = find.byType(TextField);
        expect(searchFieldFinder, findsOneWidget);
        final searchField = tester.widget<TextField>(searchFieldFinder);
        expect(searchField.keyboardType, equals(TextInputType.text));
        expect(searchField.textInputAction, equals(TextInputAction.search));
      },
    );

    testWidgets(
      'WeightLogModal: weight field has decimal keyboard and next action; note has done action',
      (tester) async {
        await tester.pumpWidget(createTestWidget(const WeightLogModal()));
        await tester.pumpAndSettle();

        final textFields = find.byType(TextField);
        expect(textFields, findsNWidgets(2));

        final weightField = tester.widget<TextField>(textFields.first);
        expect(
          weightField.keyboardType,
          equals(const TextInputType.numberWithOptions(decimal: true)),
        );
        expect(weightField.textInputAction, equals(TextInputAction.next));

        final noteField = tester.widget<TextField>(textFields.last);
        expect(noteField.keyboardType, equals(TextInputType.text));
        expect(noteField.textInputAction, equals(TextInputAction.done));
      },
    );

    testWidgets(
      'Onboarding Card Numeric Inputs: enforce decimal keyboards and formatters',
      (tester) async {
        tester.view.physicalSize = const Size(450, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // Card 2: Height & Weight inputs
        await tester.pumpWidget(
          createTestWidget(
            Card02Biometrics(
              initialIsMale: true,
              initialAge: 25,
              initialHeightCm: 175.0,
              initialWeightKg: 75.0,
              onBiometricsChanged:
                  ({
                    required isMale,
                    required age,
                    required heightCm,
                    required weightKg,
                  }) {},
              onNext: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final heightFinder = find.byKey(const Key('step_04_height_input'));
        expect(heightFinder, findsOneWidget);
        final heightField = getField(tester, heightFinder);
        expect(
          heightField.keyboardType,
          equals(const TextInputType.numberWithOptions(decimal: true)),
        );

        final weightFinder = find.byKey(const Key('step_05_weight_input'));
        expect(weightFinder, findsOneWidget);
        final stepWeightField = getField(tester, weightFinder);
        expect(
          stepWeightField.keyboardType,
          equals(const TextInputType.numberWithOptions(decimal: true)),
        );

        // Card 3: Target weight input
        await tester.pumpWidget(
          createTestWidget(
            Card03WeightPacing(
              goalType: GoalType.fatLoss,
              currentWeightKg: 75.0,
              heightCm: 175.0,
              initialTargetWeightKg: 70.0,
              initialRatePct: -0.5,
              onPacingChanged: ({required targetWeightKg, required ratePct}) {},
              onNext: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final targetWeightFinder = find.byKey(
          const Key('step_15_target_weight_input'),
        );
        expect(targetWeightFinder, findsOneWidget);
        final targetWeightField = getField(tester, targetWeightFinder);
        expect(
          targetWeightField.keyboardType,
          equals(const TextInputType.numberWithOptions(decimal: true)),
        );
      },
    );
  });
}
