import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/expenditure_settings_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.inMemory();
    db.setUserId('athlete_1');
    db.saveUserProfile(
      const UserProfile(
        id: 'prof_1',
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
        baselineExpenditureKcal: 2200.0,
      ),
    );

    final start = DateTime(2026, 5, 1);
    for (var i = 0; i < 20; i++) {
      final dStr = DateFormat(
        'yyyy-MM-dd',
      ).format(start.add(Duration(days: i)));
      db.insertWeightLog(dStr, 75.0, null);
      db.insertFoodLog(
        FoodLogEntry(
          date: dStr,
          mealType: MealType.breakfast,
          foodId: 1,
          foodName: 'Breakfast',
          servingQuantity: 1.0,
          unitName: 'serving',
          gramWeight: 200.0,
          calories: 1200.0,
          protein: 75.0,
          carbs: 135.0,
          fat: 40.0,
          fiber: 6.0,
          oilModifier: OilModifier.standard,
          loggedAt: DateTime.parse('${dStr}T09:00:00'),
        ),
      );
      db.insertFoodLog(
        FoodLogEntry(
          date: dStr,
          mealType: MealType.dinner,
          foodId: 2,
          foodName: 'Dinner',
          servingQuantity: 1.0,
          unitName: 'serving',
          gramWeight: 200.0,
          calories: 1250.0,
          protein: 78.0,
          carbs: 140.0,
          fat: 42.0,
          fiber: 6.0,
          oilModifier: OilModifier.standard,
          loggedAt: DateTime.parse('${dStr}T20:00:00'),
        ),
      );
    }
  });

  tearDown(() {
    db.close();
  });

  testWidgets(
    'tapping sensitivity options in ExpenditureSettingsScreen immediately recomputes expenditureStateProvider',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2026, 5, 22)),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: ExpenditureSettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final standardState = container.read(expenditureStateProvider);

      await tester.tap(find.text('Fast'));
      await tester.pumpAndSettle();

      expect(db.getSetting('expenditure_sensitivity', ''), 'Dynamic');
      final dynamicState = container.read(expenditureStateProvider);
      expect(dynamicState.variance, greaterThan(standardState.variance));
      expect(dynamicState.confidence, lessThan(standardState.confidence));
      expect(
        dynamicState.expenditureKcal,
        greaterThan(standardState.expenditureKcal),
      );

      await tester.tap(find.text('Slow'));
      await tester.pumpAndSettle();

      expect(db.getSetting('expenditure_sensitivity', ''), 'Conservative');
      final conservativeState = container.read(expenditureStateProvider);
      expect(conservativeState.variance, lessThan(standardState.variance));
      expect(
        conservativeState.confidence,
        greaterThan(standardState.confidence),
      );
      expect(
        conservativeState.expenditureKcal,
        lessThan(standardState.expenditureKcal),
      );

      expect(find.text('Expenditure Settings'), findsOneWidget);
      expect(find.text('Starting Daily Burn'), findsOneWidget);
      expect(find.text('Adaptation Pace'), findsOneWidget);
      expect(find.text('Use Daily Step Count'), findsOneWidget);
      expect(find.text('Live Adaptive State'), findsNothing);
      expect(find.text('Adherence Neutrality Guarantee'), findsNothing);
    },
  );
}
