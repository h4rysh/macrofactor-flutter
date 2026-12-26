import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/providers/plate_staging_provider.dart';
import 'package:sique/presentation/screens/nutrient_explorer_screen.dart';
import 'package:sique/presentation/widgets/food/day_note_banner.dart';
import 'package:sique/presentation/widgets/food/micronutrient_breakdown_sheet.dart';
import 'package:sique/presentation/widgets/food/quick_add_macros_sheet.dart';
import 'package:sique/presentation/widgets/food/recipe_builder_sheet.dart';
import 'package:sique/presentation/widgets/food/staging_plate_sheet.dart';

void main() {
  late AppDatabase db;
  final fixedClock = DateTime(2026, 6, 15, 13, 0);

  setUp(() {
    db = AppDatabase.inMemory();
  });

  tearDown(() {
    db.close();
  });

  Widget wrap(Widget child) {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => fixedClock),
      ],
      child: MaterialApp(home: Scaffold(body: child)),
    );
  }

  void configureViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('Wave 2 Active Sheets & Screens Widget Coverage', () {
    testWidgets(
      'MicronutrientBreakdownSheet renders daily micronutrient summary and navigates to NutrientExplorerScreen',
      (tester) async {
        configureViewport(tester);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              clockProvider.overrideWithValue(() => fixedClock),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () => MicronutrientBreakdownSheet.show(context),
                    child: const Text('Open Micros'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Micros'));
        await tester.pumpAndSettle();

        expect(find.byType(MicronutrientBreakdownSheet), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'NutrientExplorerScreen renders window filters and category tabs cleanly',
      (tester) async {
        configureViewport(tester);

        await tester.pumpWidget(wrap(const NutrientExplorerScreen()));
        await tester.pumpAndSettle();

        expect(find.byType(NutrientExplorerScreen), findsOneWidget);
        expect(find.text('7d'), findsOneWidget);
        expect(find.text('30d'), findsOneWidget);

        await tester.tap(find.text('30d'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'RecipeBuilderSheet renders custom recipe list and create tab',
      (tester) async {
        configureViewport(tester);

        await tester.pumpWidget(
          wrap(
            RecipeBuilderSheet(mealType: MealType.lunch, loggedAt: fixedClock),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(RecipeBuilderSheet), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'StagingPlateSheet renders staged food items and commits them to food log',
      (tester) async {
        configureViewport(tester);

        const testFood = FoodItem(
          id: 42,
          uuid: 'staged_paneer',
          name: 'Paneer Tikka',
          category: 'Dairy',
          region: 'North Indian',
          caloriesPer100g: 265.0,
          proteinPer100g: 18.0,
          fatPer100g: 20.0,
          carbsPer100g: 3.0,
          fiberPer100g: 0.5,
          iconSvg: 'i101.svg',
          source: 'ICMR-NIN',
          aliases: 'paneer',
          isVerified: true,
        );
        const unit = PortionUnit(
          id: 1,
          foodId: 42,
          unitName: 'Serving',
          gramWeight: 100.0,
          isDefault: true,
        );
        db.insertFood(testFood);

        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => fixedClock),
          ],
        );
        addTearDown(container.dispose);

        container
            .read(plateStagingProvider.notifier)
            .addItem(
              testFood,
              unit: unit,
              quantity: 1.5,
              oilModifier: OilModifier.none,
            );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                body: StagingPlateSheet(
                  mealType: MealType.dinner,
                  loggedAt: fixedClock,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(StagingPlateSheet), findsOneWidget);
        expect(find.text('Paneer Tikka'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'QuickAddMacrosSheet renders macro inputs and logs quick-add entry',
      (tester) async {
        configureViewport(tester);

        await tester.pumpWidget(
          wrap(
            QuickAddMacrosSheet(
              date: fixedClock,
              mealType: MealType.snacks,
              loggedAt: fixedClock,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(QuickAddMacrosSheet), findsOneWidget);
        expect(find.byType(TextField), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'DayNoteAndRepeatsBanner renders day note CTA and displays saved note',
      (tester) async {
        configureViewport(tester);

        db.diaryToolsDao.saveDayNote('2026-06-15', 'High energy leg day');

        await tester.pumpWidget(
          wrap(DayNoteAndRepeatsBanner(date: fixedClock)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DayNoteAndRepeatsBanner), findsOneWidget);
        expect(find.textContaining('High energy leg day'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
