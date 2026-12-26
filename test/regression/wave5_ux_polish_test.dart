import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/services/open_food_facts_service.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/recipe_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/providers/plate_staging_provider.dart';
import 'package:sique/presentation/providers/recipes_providers.dart';
import 'package:sique/presentation/screens/onboarding/cards/card_07_save_strategy.dart';
import 'package:sique/presentation/screens/onboarding/onboarding_flow_screen.dart';
import 'package:sique/presentation/screens/plate_serving_sheet.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/charts/metabolic_series_chart.dart';
import 'package:sique/presentation/widgets/food/barcode_scanner_sheet.dart';
import 'package:sique/presentation/widgets/food/quick_add_macros_sheet.dart';
import 'package:sique/presentation/widgets/food/staging_plate_sheet.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

import '../mocks/mock_health_sync_adapter.dart';

class _FakeOpenFoodFactsService extends OpenFoodFactsService {
  _FakeOpenFoodFactsService({
    required super.barcodeDao,
    required this.onLookup,
  });

  final Future<BarcodeFoodProduct?> Function(String code) onLookup;
  int lookupCount = 0;

  @override
  Future<BarcodeFoodProduct?> lookupBarcode(String barcode) async {
    lookupCount++;
    return onLookup(barcode);
  }
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.inMemory();
  });

  tearDown(() {
    db.close();
  });

  group('Wave 5b Onboarding fixes', () {
    testWidgets(
      'Onboarding Step 1 progress bar starts at >= 0.25 without backwards jump',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              clockProvider.overrideWithValue(() => DateTime(2026, 12, 12, 9)),
              healthSyncAdapterProvider.overrideWithValue(
                MockHealthSyncAdapter(
                  isAvailableResult: true,
                  hasPermissionsResult: false,
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const OnboardingFlowScreen(initialStep: 0),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final indicator = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(indicator.value, isNotNull);
        expect(indicator.value!, closeTo(0.25, 0.001));
      },
    );

    testWidgets(
      'Card 7 defaults Health Connect toggle to false and shows dailyAverageCalories',
      (tester) async {
        final workoutShiftedProgram = WeeklyMacroProgram(
          id: 'prog_shifted',
          style: MacroProgramStyle.balanced,
          mode: ProgramMode.coached,
          allocationType: DayAllocationType.shiftedWorkout,
          workoutDays: const {1, 3, 5},
          dailyAverageCalories: 2050,
          days: const [
            DayMacroTarget(
              dayOfWeek: 1,
              dayName: 'Mon',
              isWorkoutDay: true,
              calories: 2300,
              proteinGrams: 160,
              carbsGrams: 260,
              fatGrams: 68,
            ),
            DayMacroTarget(
              dayOfWeek: 2,
              dayName: 'Tue',
              isWorkoutDay: false,
              calories: 1850,
              proteinGrams: 160,
              carbsGrams: 170,
              fatGrams: 58,
            ),
          ],
          createdAt: DateTime(2026, 12, 12),
          lastCheckInDate: DateTime(2026, 12, 12),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              clockProvider.overrideWithValue(() => DateTime(2026, 12, 12, 9)),
              healthSyncAdapterProvider.overrideWithValue(
                MockHealthSyncAdapter(
                  isAvailableResult: true,
                  hasPermissionsResult: false,
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Card07SaveStrategy(
                  program: workoutShiftedProgram,
                  onFinish: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('2050'), findsOneWidget);
        expect(find.text('2300'), findsNothing);

        final toggleFinder = find.byKey(
          const Key('onboarding_health_connect_toggle'),
        );
        await tester.scrollUntilVisible(toggleFinder, 200);
        await tester.pumpAndSettle();

        final switchWidget = tester.widget<Switch>(toggleFinder);
        expect(switchWidget.value, isFalse);
      },
    );
  });

  group('Wave 5b QuickAddMacrosSheet polish', () {
    testWidgets(
      'Empty name defaults on submit, manual kcal stays locked, and MealType selector applies',
      (tester) async {
        final fixedNow = DateTime(2026, 12, 12, 13, 30);
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => fixedNow),
            selectedDateProvider.overrideWith(
              () => SelectedDateNotifier('2026-12-12'),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: QuickAddMacrosSheet(
                  date: fixedNow,
                  mealType: MealType.lunch,
                  loggedAt: fixedNow,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Name field starts empty with hint text
        final nameField = tester.widget<TextField>(
          find.byKey(const Key('quick_add_name_field')),
        );
        expect(nameField.controller!.text, isEmpty);
        expect(nameField.decoration?.hintText, 'e.g., Chicken Shawarma');

        // Select Dinner meal pill
        await tester.tap(find.byKey(const Key('quick_add_meal_dinner')));
        await tester.pumpAndSettle();

        // Enter manual calories first, then edit protein — calories must stay locked at 650
        await tester.enterText(
          find.byKey(const Key('quick_add_kcal_field')),
          '650',
        );
        await tester.enterText(find.widgetWithText(TextField, 'Protein'), '40');
        await tester.pumpAndSettle();

        final kcalField = tester.widget<TextField>(
          find.byKey(const Key('quick_add_kcal_field')),
        );
        expect(kcalField.controller!.text, '650');

        // Submit with empty label -> falls back to 'Quick Add Macros'
        await tester.tap(find.text('Log Macros'));
        await tester.pumpAndSettle();

        final logs = container.read(dailyFoodLogsProvider);
        expect(logs, hasLength(1));
        expect(logs.first.foodName, 'Quick Add Macros');
        expect(logs.first.calories, closeTo(650.0, 0.1));
        expect(logs.first.protein, closeTo(40.0, 0.1));
        expect(logs.first.mealType, MealType.dinner);
      },
    );
  });

  group('Wave 5b PlateServingSheet unit-aware steppers', () {
    const sampleFood = FoodItem(
      id: 101,
      uuid: 'food_101',
      name: 'Grilled Chicken Breast',
      category: 'Protein',
      region: 'Global',
      caloriesPer100g: 165,
      proteinPer100g: 31,
      carbsPer100g: 0,
      fatPer100g: 3.6,
      fiberPer100g: 0,
      iconSvg: 'i1.svg',
      source: 'IFCT',
      aliases: 'chicken',
    );
    const gramsUnit = PortionUnit(
      id: 1,
      foodId: 101,
      unitName: 'Grams',
      gramsPerUnit: 1.0,
      isDefault: true,
    );
    const pieceUnit = PortionUnit(
      id: 2,
      foodId: 101,
      unitName: 'Piece',
      gramsPerUnit: 120.0,
    );
    const targets = MacroTargets(
      calories: 2200,
      proteinGrams: 160,
      carbsGrams: 220,
      fatGrams: 70,
    );

    testWidgets('Steps by 10g (min 5g) when Grams is selected', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: PlateServingSheet(
              food: sampleFood,
              portionUnits: const [gramsUnit, pieceUnit],
              macroTargets: targets,
              initialLoggedAt: DateTime(2026, 12, 12, 12),
              initialUnit: gramsUnit,
              initialQuantity: 100.0,
              onLogConfirmed:
                  ({
                    required unit,
                    required quantity,
                    required oilModifier,
                    required loggedAt,
                  }) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final incFinder = find.byKey(const Key('plate_serving_increment_btn'));
      final decFinder = find.byKey(const Key('plate_serving_decrement_btn'));
      final fieldFinder = find.byKey(const Key('plate_serving_numeric_field'));

      await tester.ensureVisible(incFinder);
      await tester.tap(incFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(fieldFinder).controller!.text, '110');

      await tester.tap(decFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(fieldFinder).controller!.text, '100');
    });

    testWidgets('Steps by 0.5 for non-gram units', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: PlateServingSheet(
              food: sampleFood,
              portionUnits: const [gramsUnit, pieceUnit],
              macroTargets: targets,
              initialLoggedAt: DateTime(2026, 12, 12, 12),
              initialUnit: pieceUnit,
              initialQuantity: 1.0,
              onLogConfirmed:
                  ({
                    required unit,
                    required quantity,
                    required oilModifier,
                    required loggedAt,
                  }) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final incFinder = find.byKey(const Key('plate_serving_increment_btn'));
      final fieldFinder = find.byKey(const Key('plate_serving_numeric_field'));

      await tester.ensureVisible(incFinder);
      await tester.tap(incFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(fieldFinder).controller!.text, '1.5');
    });
  });

  group('Wave 5b BarcodeScannerSheet oil default & miss reset', () {
    testWidgets(
      'Resets lastScannedCode on miss and logs OilModifier.none on match',
      (tester) async {
        final fixedNow = DateTime(2026, 12, 12, 14);
        var returnProduct = false;
        final fakeOff = _FakeOpenFoodFactsService(
          barcodeDao: db.barcodeDao,
          onLookup: (code) async {
            if (!returnProduct) return null;
            return BarcodeFoodProduct(
              barcode: code,
              foodName: 'Amul Taaza Milk',
              brandName: 'Amul',
              servingSizeG: 200,
              caloriesPer100g: 58,
              proteinPer100g: 3.0,
              carbsPer100g: 4.8,
              fatPer100g: 3.0,
              fiberPer100g: 0,
              cachedAt: fixedNow,
            );
          },
        );

        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => fixedNow),
            selectedDateProvider.overrideWith(
              () => SelectedDateNotifier('2026-12-12'),
            ),
            openFoodFactsServiceProvider.overrideWithValue(fakeOff),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: BarcodeScannerSheet(
                  mealType: MealType.snacks,
                  loggedAt: fixedNow,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // First lookup misses -> should reset _lastScannedCode so immediate retry works
        await tester.enterText(find.byType(TextField), '8901262010016');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(fakeOff.lookupCount, 1);
        expect(find.textContaining('not found'), findsOneWidget);

        // Retry same barcode via onSubmitted (without pressing Lookup button)
        returnProduct = true;
        await tester.tap(find.byType(TextField));
        await tester.pump();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(fakeOff.lookupCount, 2);
        expect(find.text('Log Now'), findsOneWidget);

        // Tap Log Now and verify OilModifier.none
        await tester.ensureVisible(find.text('Log Now'));
        await tester.tap(find.text('Log Now'));
        await tester.pumpAndSettle();

        final logs = container.read(dailyFoodLogsProvider);
        expect(logs, hasLength(1));
        expect(logs.first.oilModifier, OilModifier.none);
      },
    );
  });

  group('Wave 5b StagingPlateSheet Undo on decrement-to-zero', () {
    testWidgets(
      'Decrementing a staged item to zero shows 5s Undo SnackBar and restores on Undo',
      (tester) async {
        final fixedNow = DateTime(2026, 12, 12, 12);
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => fixedNow),
            selectedDateProvider.overrideWith(
              () => SelectedDateNotifier('2026-12-12'),
            ),
          ],
        );
        addTearDown(container.dispose);

        const banana = FoodItem(
          id: 202,
          uuid: 'food_202',
          name: 'Banana',
          category: 'Fruit',
          region: 'Global',
          caloriesPer100g: 89,
          proteinPer100g: 1.1,
          carbsPer100g: 23,
          fatPer100g: 0.3,
          fiberPer100g: 2.6,
          iconSvg: 'i1.svg',
          source: 'IFCT',
          aliases: 'banana',
        );
        const unit = PortionUnit(
          id: 1,
          foodId: 202,
          unitName: 'Medium',
          gramsPerUnit: 118,
          isDefault: true,
        );

        container
            .read(plateStagingProvider.notifier)
            .addItem(banana, unit: unit, quantity: 0.5);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: StagingPlateSheet(
                  mealType: MealType.snacks,
                  loggedAt: fixedNow,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(container.read(plateStagingProvider), hasLength(1));

        await tester.tap(find.byTooltip('Decrease quantity'));
        await tester.pumpAndSettle();

        expect(container.read(plateStagingProvider), isEmpty);
        expect(find.text('Removed Banana from plate'), findsOneWidget);
        expect(find.text('Undo'), findsOneWidget);

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();

        expect(container.read(plateStagingProvider), hasLength(1));
        expect(container.read(plateStagingProvider).first.food.name, 'Banana');
      },
    );
  });

  group(
    'Wave 5b MetabolicSeriesChart scrub clear chip & SiqueBouncy pills',
    () {
      testWidgets(
        'Shows × clear chip on pinned scrub readout and dismisses on tap',
        (tester) async {
          final points = [
            const ChartSeriesPoint(dateLabel: 'Dec 1', value: 78.0),
            const ChartSeriesPoint(dateLabel: 'Dec 2', value: 77.8),
            const ChartSeriesPoint(dateLabel: 'Dec 3', value: 77.5),
          ];

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: MetabolicSeriesChart(
                    points: points,
                    accentColor: AppTheme.activeBlue,
                    unitLabel: 'kg',
                    decimals: 1,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Timeframe pills use SiqueBouncy (30D, 90D, ALL)
          expect(find.byType(SiqueBouncy), findsNWidgets(3));
          expect(
            find.byKey(const Key('metabolic_chart_scrub_clear')),
            findsNothing,
          );

          // Tap on the chart CustomPaint to pin a scrubbed point
          final chartPaint = find.byType(CustomPaint).last;
          await tester.tap(chartPaint);
          await tester.pumpAndSettle();

          final clearChip = find.byKey(
            const Key('metabolic_chart_scrub_clear'),
          );
          expect(clearChip, findsOneWidget);
          expect(find.text('×'), findsOneWidget);

          // Tap the clear chip to dismiss the pinned readout
          await tester.tap(clearChip);
          await tester.pumpAndSettle();

          expect(clearChip, findsNothing);
          expect(find.text('Dec 1 — Dec 3'), findsOneWidget);
        },
      );
    },
  );
}
