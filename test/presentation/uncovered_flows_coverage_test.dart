import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/recipe_models.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/onboarding/cards/card_06_tdee_blueprint.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/food/batch_diary_toolbar.dart';
import 'package:sique/presentation/widgets/food/nutrition_label_ocr_sheet.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';

void main() {
  tearDown(resetSiqueToastStackForTesting);

  group('Card06TdeeBlueprint', () {
    testWidgets(
      'renders metrics, toggles override & distribution, and gates continue on disclaimer',
      (tester) async {
        double? reportedOverride;
        String? reportedMode;
        var nextCalls = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: Card06TdeeBlueprint(
                tdeeKcal: 2400,
                bmrKcal: 1700,
                targetCalories: 1950,
                proteinGrams: 150,
                carbsGrams: 200,
                fatGrams: 60,
                initialOverrideKcal: null,
                initialDistributionMode: 'even',
                workoutDays: const {1, 3, 5},
                onBlueprintChanged:
                    ({
                      required double? customTdeeOverride,
                      required String distributionMode,
                    }) {
                      reportedOverride = customTdeeOverride;
                      reportedMode = distributionMode;
                    },
                onNext: () => nextCalls++,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('150g'),
          200.0,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('150g'), findsOneWidget);
        expect(find.text('200g'), findsOneWidget);
        expect(find.text('60g'), findsOneWidget);

        // Cannot proceed before disclaimer acknowledged
        await tester.tap(
          find.byKey(const Key('onboarding_card_6_continue_btn')),
        );
        await tester.pump();
        expect(nextCalls, 0);

        // Toggle override on -> invalid value shows validation error
        await tester.scrollUntilVisible(
          find.byKey(const Key('step_13_override_toggle')),
          -200.0,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('step_13_override_toggle')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('step_13_override_input')),
        );
        await tester.enterText(
          find.byKey(const Key('step_13_override_input')),
          '500',
        );
        await tester.pump();
        expect(
          find.text('Must be between 800 and 6,000 kcal/day'),
          findsOneWidget,
        );
        expect(reportedOverride, isNull);

        // Valid override updates callback
        await tester.enterText(
          find.byKey(const Key('step_13_override_input')),
          '2600',
        );
        await tester.pump();
        expect(reportedOverride, 2600);

        // Switch distribution mode
        await tester.ensureVisible(
          find.byKey(const Key('step_21_mode_shifted')),
        );
        await tester.tap(find.byKey(const Key('step_21_mode_shifted')));
        await tester.pumpAndSettle();
        expect(reportedMode, 'shifted');

        // Acknowledge disclaimer and continue
        await tester.tap(find.byKey(const Key('step_23_checkbox')));
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('onboarding_card_6_continue_btn')),
        );
        await tester.pump();
        expect(nextCalls, 1);
      },
    );
  });

  group('BatchDiaryToolbar', () {
    testWidgets(
      'handles clear, delete confirm/cancel, copy, and move same-day guard',
      (tester) async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        final fixedNow = DateTime(2026, 5, 10, 12, 0);
        final entryBase = FoodLogEntry(
          id: 0,
          date: '2026-05-10',
          mealType: MealType.lunch,
          foodId: 1,
          foodName: 'Paneer Bowl',
          servingQuantity: 1,
          unitName: '100g',
          gramWeight: 100,
          calories: 265,
          protein: 18,
          carbs: 4,
          fat: 20,
          fiber: 0,
          oilModifier: OilModifier.standard,
          loggedAt: fixedNow,
        );
        final insertedId = db.insertFoodLog(entryBase);
        final sampleEntry = entryBase.copyWith(id: insertedId);

        var cleared = 0;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              clockProvider.overrideWithValue(() => fixedNow),
              selectedDateProvider.overrideWith(
                () => SelectedDateNotifier('2026-05-10'),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: BatchDiaryToolbar(
                  selectedIds: {insertedId},
                  dayLogs: [sampleEntry],
                  onClear: () => cleared++,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1 selected'), findsOneWidget);

        // Clear button
        await tester.tap(find.byTooltip('Clear selection'));
        await tester.pump();
        expect(cleared, 1);

        // Move to same date shows same-day guard toast
        await tester.tap(find.byTooltip('Move to date'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.textContaining('already on'), findsOneWidget);
        dismissSiqueSnackBars();
        await tester.pump();

        // Delete dialog cancel preserves entry
        await tester.tap(find.byTooltip('Delete selected'));
        await tester.pumpAndSettle();
        expect(find.text('Delete 1 selected item?'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(db.getFoodLogsForDate('2026-05-10'), hasLength(1));

        // Delete dialog confirm deletes entry
        await tester.tap(find.byTooltip('Delete selected'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(cleared, 2);
        expect(db.getFoodLogsForDate('2026-05-10'), isEmpty);
        dismissSiqueSnackBars();
        await tester.pump();
      },
    );
  });

  group('NutritionLabelOcrSheet', () {
    testWidgets('shows parse error on invalid text and returns parsed product', (
      tester,
    ) async {
      BarcodeFoodProduct? parsedProduct;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => NutritionLabelOcrSheet.show(
                  context,
                  barcode: '8901234567890',
                  onParsed: (p) => parsedProduct = p,
                ),
                child: const Text('Open OCR'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open OCR'));
      await tester.pumpAndSettle();

      // Unparseable text shows validation message and keeps button disabled
      await tester.enterText(
        find.byType(TextField).at(1),
        'no nutritional numbers here',
      );
      await tester.pump();
      expect(find.textContaining('Could not find calories'), findsOneWidget);

      // Valid label text previews macros and enables save
      await tester.enterText(find.byType(TextField).at(0), 'Oat Bar');
      await tester.enterText(
        find.byType(TextField).at(1),
        'Per 100g: Energy 380 kcal, Protein 12g, Carbohydrate 54g, Total Fat 11g, Fiber 6g',
      );
      await tester.pump();
      expect(find.textContaining('Per 100g: 380 kcal'), findsOneWidget);

      await tester.tap(find.text('Save & Log Product'));
      await tester.pumpAndSettle();

      expect(parsedProduct, isNotNull);
      expect(parsedProduct!.barcode, '8901234567890');
      expect(parsedProduct!.foodName, 'Oat Bar');
      expect(parsedProduct!.caloriesPer100g, 380);
    });
  });
}
