import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/food_log_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_lottie.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';

FoodItem _sampleFood() => const FoodItem(
  id: 901,
  uuid: 'food_901',
  name: 'Oats Porridge',
  category: 'Breakfast',
  region: 'Global',
  caloriesPer100g: 150,
  proteinPer100g: 5,
  carbsPer100g: 27,
  fatPer100g: 2.5,
  fiberPer100g: 4,
  iconSvg: 'bowl',
  source: 'test',
  aliases: '',
);

PortionUnit _sampleUnit() => const PortionUnit(
  id: 901,
  foodId: 901,
  unitName: 'bowl',
  gramWeight: 200,
  isDefault: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    resetSiqueToastStackForTesting();
  });

  group('first_meal_spark Lottie asset contract', () {
    test('asset exists, parses as valid Lottie JSON, and is <= 15 KB', () {
      final file = File(SiqueLottie.firstMealSpark);
      expect(file.existsSync(), isTrue);

      final byteLength = file.lengthSync();
      expect(byteLength, greaterThan(0));
      expect(byteLength, lessThanOrEqualTo(15 * 1024));

      final decoded = jsonDecode(file.readAsStringSync());
      expect(decoded, isA<Map<String, dynamic>>());
      final map = decoded as Map<String, dynamic>;

      final layers = map['layers'];
      expect(layers, isA<List<dynamic>>());
      expect((layers as List<dynamic>), isNotEmpty);

      expect((map['w'] as num) > 0, isTrue);
      expect((map['h'] as num) > 0, isTrue);
      expect((map['fr'] as num) > 0, isTrue);
      expect(map['ip'], isA<num>());
      expect((map['op'] as num) > (map['ip'] as num), isTrue);
      expect(map['assets'], anyOf(isNull, isEmpty));
    });

    test(
      'SiqueLottie.firstMealSpark is registered in SiqueLottie.allAssets',
      () {
        expect(SiqueLottie.allAssets, contains(SiqueLottie.firstMealSpark));
      },
    );

    testWidgets(
      'SiqueLottie renders fallback cleanly under disableAnimations',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: Scaffold(
                body: SiqueLottie(
                  assetPath: SiqueLottie.firstMealSpark,
                  size: 32,
                  fallback: Icon(Icons.auto_awesome_rounded, size: 22),
                ),
              ),
            ),
          ),
        );

        await tester.pump();
        expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('FoodLogScreen first meal milestone ritual', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.inMemory();
    });

    tearDown(() {
      resetSiqueToastStackForTesting();
      db.close();
    });

    testWidgets(
      'does not fire on initial mount with 0 entries, fires once on 0 -> 1, not on 1 -> 2',
      (tester) async {
        final fixedNow = DateTime(2026, 12, 25, 12, 0);
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => fixedNow),
            selectedDateProvider.overrideWith(
              () => SelectedDateNotifier('2026-12-25'),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const FoodLogScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // No celebration on initial empty mount.
        expect(find.text('First meal logged today'), findsNothing);

        // Verified 0 -> 1 transition on the same date triggers celebration once.
        container
            .read(dailyFoodLogsProvider.notifier)
            .addEntry(
              food: _sampleFood(),
              portionUnit: _sampleUnit(),
              quantity: 1,
              mealType: MealType.lunch,
              oilModifier: OilModifier.standard,
              loggedAt: fixedNow,
            );
        await tester.pump();

        expect(find.text('First meal logged today'), findsOneWidget);
        expect(find.byType(SiqueLottie), findsWidgets);

        // Dismiss and verify 1 -> 2 does NOT fire again.
        dismissSiqueSnackBars();
        await tester.pump();
        expect(find.text('First meal logged today'), findsNothing);

        container
            .read(dailyFoodLogsProvider.notifier)
            .addEntry(
              food: _sampleFood(),
              portionUnit: _sampleUnit(),
              quantity: 1,
              mealType: MealType.dinner,
              oilModifier: OilModifier.standard,
              loggedAt: fixedNow.add(const Duration(hours: 6)),
            );
        await tester.pump();

        expect(find.text('First meal logged today'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'does not fire on initial mount with existing entries or on date switch',
      (tester) async {
        final fixedNow = DateTime(2026, 12, 25, 12, 0);
        const dayA = '2026-12-25';
        const dayB = '2026-12-24';

        // Seed dayB with an existing meal so switching empty dayA -> populated dayB
        // simulates a hydration transition rather than a user logging action.
        db.insertFoodLog(
          FoodLogEntry(
            id: 0,
            date: dayB,
            mealType: MealType.lunch,
            foodId: 901,
            foodName: 'Oats Porridge',
            servingQuantity: 1,
            unitName: 'bowl',
            gramWeight: 200,
            calories: 300,
            protein: 10,
            carbs: 54,
            fat: 5,
            fiber: 8,
            oilModifier: OilModifier.standard,
            loggedAt: DateTime(2026, 12, 24, 12, 0),
          ),
        );

        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => fixedNow),
          ],
        );
        addTearDown(container.dispose);

        // Start on populated dayB: initial mount must NOT celebrate.
        container.read(selectedDateProvider.notifier).set(dayB);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const FoodLogScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('First meal logged today'), findsNothing);

        // Switch to empty dayA, then back to populated dayB: must NOT celebrate.
        container.read(selectedDateProvider.notifier).set(dayA);
        await tester.pumpAndSettle();
        expect(find.text('First meal logged today'), findsNothing);

        container.read(selectedDateProvider.notifier).set(dayB);
        await tester.pumpAndSettle();
        expect(find.text('First meal logged today'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'does not fire on Undo restoreEntry (0 -> 1 without lastLoggedEntryIdsProvider)',
      (tester) async {
        final fixedNow = DateTime(2026, 12, 25, 12, 0);
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => fixedNow),
            selectedDateProvider.overrideWith(
              () => SelectedDateNotifier('2026-12-25'),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const FoodLogScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final restoredEntry = FoodLogEntry(
          id: 0,
          date: '2026-12-25',
          mealType: MealType.lunch,
          foodId: 901,
          foodName: 'Oats Porridge',
          servingQuantity: 1,
          unitName: 'bowl',
          gramWeight: 200,
          calories: 300,
          protein: 10,
          carbs: 54,
          fat: 5,
          fiber: 8,
          oilModifier: OilModifier.standard,
          loggedAt: fixedNow,
        );
        container
            .read(dailyFoodLogsProvider.notifier)
            .restoreEntry(restoredEntry);
        await tester.pump();

        expect(find.text('First meal logged today'), findsNothing);
        expect(find.text('First meal logged'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'does not fire a second time after deleting and re-logging on the same date',
      (tester) async {
        final fixedNow = DateTime(2026, 12, 25, 12, 0);
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => fixedNow),
            selectedDateProvider.overrideWith(
              () => SelectedDateNotifier('2026-12-25'),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const FoodLogScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final notifier = container.read(dailyFoodLogsProvider.notifier);
        final firstId = notifier.addEntry(
          food: _sampleFood(),
          portionUnit: _sampleUnit(),
          quantity: 1,
          mealType: MealType.lunch,
          oilModifier: OilModifier.standard,
          loggedAt: fixedNow,
        );
        await tester.pump();
        expect(find.text('First meal logged today'), findsOneWidget);

        dismissSiqueSnackBars();
        await tester.pump();
        expect(find.text('First meal logged today'), findsNothing);

        notifier.removeEntry(firstId);
        await tester.pump();

        notifier.addEntry(
          food: _sampleFood(),
          portionUnit: _sampleUnit(),
          quantity: 1,
          mealType: MealType.dinner,
          oilModifier: OilModifier.standard,
          loggedAt: fixedNow.add(const Duration(hours: 6)),
        );
        await tester.pump();

        expect(find.text('First meal logged today'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'shows non-today copy when logging first meal on a different date',
      (tester) async {
        final fixedNow = DateTime(2026, 12, 25, 12, 0);
        final yesterday = DateTime(2026, 12, 24, 12, 0);
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => fixedNow),
            selectedDateProvider.overrideWith(
              () => SelectedDateNotifier('2026-12-24'),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const FoodLogScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        container
            .read(dailyFoodLogsProvider.notifier)
            .addEntry(
              food: _sampleFood(),
              portionUnit: _sampleUnit(),
              quantity: 1,
              mealType: MealType.lunch,
              oilModifier: OilModifier.standard,
              loggedAt: yesterday,
            );
        await tester.pump();

        expect(find.text('First meal logged'), findsOneWidget);
        expect(find.text('First meal logged today'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
