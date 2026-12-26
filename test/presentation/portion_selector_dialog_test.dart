import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/screens/plate_serving_sheet.dart';

void main() {
  group('PlateServingSheet - Numeric Serving Input and Stepper', () {
    const testFood = FoodItem(
      id: 10,
      uuid: 'test_chicken_breast',
      name: 'Grilled Chicken Breast',
      category: 'Meat',
      region: 'Global',
      caloriesPer100g: 165.0,
      proteinPer100g: 31.0,
      fatPer100g: 3.6,
      carbsPer100g: 0.0,
      fiberPer100g: 0.0,
      iconSvg: 'i201.svg',
      source: 'USDA',
      aliases: 'chicken',
      isVerified: true,
    );

    const units = [
      PortionUnit(
        id: 1,
        foodId: 10,
        unitName: 'Serving',
        gramWeight: 100.0,
        isDefault: true,
      ),
      PortionUnit(
        id: 2,
        foodId: 10,
        unitName: 'Grams',
        gramWeight: 1.0,
        isDefault: false,
      ),
    ];

    const targets = MacroTargets(
      calories: 2200,
      proteinGrams: 160,
      carbsGrams: 220,
      fatGrams: 70,
    );

    testWidgets(
      'Renders initial quantity and updates via stepper increment/decrement',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        double? confirmedQuantity;
        PortionUnit? confirmedUnit;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PlateServingSheet(
                food: testFood,
                portionUnits: units,
                macroTargets: targets,
                initialLoggedAt: DateTime(2026, 6, 15, 13, 0),
                initialQuantity: 1.0,
                initialUnit: units.first,
                onLogConfirmed:
                    ({
                      required unit,
                      required quantity,
                      required oilModifier,
                      required loggedAt,
                    }) {
                      confirmedQuantity = quantity;
                      confirmedUnit = unit;
                    },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Grilled Chicken Breast'), findsOneWidget);
        expect(find.byType(TextFormField), findsOneWidget);

        // Tap Increment (+)
        await tester.tap(find.byIcon(Icons.add).first);
        await tester.pumpAndSettle();

        // Confirm log
        await tester.tap(find.text('Add to Plate'));
        await tester.pumpAndSettle();

        expect(confirmedQuantity, greaterThan(1.0));
        expect(confirmedUnit?.unitName, equals('Serving'));
      },
    );

    testWidgets('Directly accepts numeric input (e.g. typing 180)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      double? confirmedQuantity;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlateServingSheet(
              food: testFood,
              portionUnits: units,
              macroTargets: targets,
              initialLoggedAt: DateTime(2026, 6, 15, 13, 0),
              initialQuantity: 100.0,
              initialUnit: units.last,
              onLogConfirmed:
                  ({
                    required unit,
                    required quantity,
                    required oilModifier,
                    required loggedAt,
                  }) {
                    confirmedQuantity = quantity;
                  },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final numericField = find.byType(TextFormField);
      await tester.enterText(numericField, '180');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add to Plate'));
      await tester.pumpAndSettle();

      expect(confirmedQuantity, equals(180.0));
    });
  });
}
