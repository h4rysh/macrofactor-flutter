import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/services/local_notification_service.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/services/notification_schedule_planner.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/food_search_screen.dart';
import 'package:sique/presentation/screens/notifications_screen.dart';
import 'package:sique/presentation/screens/plate_serving_sheet.dart';
import 'package:sique/presentation/theme/app_theme.dart';

class _NoopNotificationClient implements NotificationPlatformClient {
  @override
  Future<bool> areNotificationsEnabled() async => true;

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<SiqueNotificationRoute?> getLaunchRoute() async => null;

  @override
  Future<void> initialize({
    required void Function(String? payload, String? actionId) onResponse,
  }) async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> schedule(PlannedNotification notification) async {}

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required String channelId,
    String? payload,
  }) async {}
}

void main() {
  group('v5.1.1 Hotfix Regressions', () {
    test(
      'recentLoggedFoodsProvider pads growably with 1 logged food (Crashlytics P0)',
      () {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        for (var i = 1; i <= 6; i++) {
          db.foodDao.insertFood(
            FoodItem(
              id: -i,
              uuid: 'u-$i',
              name: 'Test Food $i',
              category: 'Breakfast & Tiffin',
              region: 'Pan-Indian',
              aliases: 'food $i',
              caloriesPer100g: 140,
              proteinPer100g: 4,
              carbsPer100g: 28,
              fatPer100g: 1,
              fiberPer100g: 2,
              iconSvg: 'i23.svg',
              source: 'Custom',
            ),
          );
        }
        db.insertFoodLog(
          FoodLogEntry(
            id: 0,
            date: '2026-12-25',
            mealType: MealType.breakfast,
            foodId: -1,
            foodName: 'Test Food 1',
            servingQuantity: 1,
            unitName: 'piece',
            gramWeight: 100,
            calories: 140,
            protein: 4,
            carbs: 28,
            fat: 1,
            fiber: 2,
            oilModifier: OilModifier.standard,
            loggedAt: DateTime(2026, 12, 25, 8, 30),
          ),
        );

        final container = ProviderContainer(
          overrides: [databaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        final recent = container.read(recentLoggedFoodsProvider);
        expect(recent.length, greaterThanOrEqualTo(6));
        expect(recent.first.id, -1);
      },
    );

    test(
      'recentLoggedFoodsProvider does not throw on fresh DB with 0 logged foods',
      () {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        db.foodDao.insertFood(
          const FoodItem(
            id: -1,
            uuid: 'u-1',
            name: 'Test Idli',
            category: 'Breakfast & Tiffin',
            region: 'South Indian',
            aliases: 'idli',
            caloriesPer100g: 140,
            proteinPer100g: 4,
            carbsPer100g: 28,
            fatPer100g: 1,
            fiberPer100g: 2,
            iconSvg: 'i23.svg',
            source: 'Custom',
          ),
        );

        final container = ProviderContainer(
          overrides: [databaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        expect(
          () => container.read(recentLoggedFoodsProvider),
          returnsNormally,
        );
        expect(container.read(recentLoggedFoodsProvider), isNotEmpty);
      },
    );

    testWidgets('FoodSearchScreen opens cleanly with 0 logged foods', (
      tester,
    ) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(
              () => DateTime(2026, 12, 25, 12, 0),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const FoodSearchScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Search Food'), findsOneWidget);
      expect(
        find.text('Something went wrong displaying this section.'),
        findsNothing,
      );
    });

    testWidgets('PlateServingSheet caps non-gram serving quantity at 100', (
      tester,
    ) async {
      const chai = FoodItem(
        id: 211,
        uuid: 'chai-211',
        name: 'Masala Chai',
        category: 'Beverages & Cafe',
        region: 'Pan-Indian',
        aliases: 'tea chai',
        caloriesPer100g: 18,
        proteinPer100g: 0.7,
        carbsPer100g: 1.5,
        fatPer100g: 1.0,
        fiberPer100g: 0,
        iconSvg: 'i105.svg',
        source: 'ICMR-NIN IFCT 2017',
      );
      const cup = PortionUnit(
        id: 1,
        foodId: 211,
        unitName: '1 Cup (150ml)',
        gramWeight: 150,
        isDefault: true,
      );
      double? loggedQty;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: PlateServingSheet(
              food: chai,
              portionUnits: const [cup],
              initialUnit: cup,
              initialMealType: MealType.snacks,
              initialLoggedAt: DateTime(2026, 12, 25, 18, 0),
              macroTargets: const MacroTarget(
                calories: 2400,
                proteinGrams: 180,
                carbsGrams: 240,
                fatGrams: 75,
              ),
              onLogConfirmed:
                  ({
                    required unit,
                    required quantity,
                    required oilModifier,
                    required loggedAt,
                  }) {
                    loggedQty = quantity;
                  },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('plate_serving_numeric_field')),
        '9999',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to Plate'));
      await tester.pumpAndSettle();

      expect(loggedQty, lessThanOrEqualTo(100.0));
      expect(loggedQty, greaterThan(0));
    });

    testWidgets(
      'NotificationsScreen toggles Breakfast reminder independently',
      (tester) async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              clockProvider.overrideWithValue(
                () => DateTime(2026, 12, 25, 8, 0),
              ),
              notificationServiceProvider.overrideWithValue(
                LocalNotificationService(client: _NoopNotificationClient()),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const NotificationsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('notif_master_switch')));
        await tester.pumpAndSettle();

        final breakfastSwitch = find.byKey(const Key('notif_breakfast_switch'));
        await tester.scrollUntilVisible(breakfastSwitch, 200);
        expect(tester.widget<Switch>(breakfastSwitch).value, isTrue);

        await tester.tap(breakfastSwitch);
        await tester.pumpAndSettle();
        expect(tester.widget<Switch>(breakfastSwitch).value, isFalse);
        expect(
          tester
              .widget<Switch>(find.byKey(const Key('notif_lunch_switch')))
              .value,
          isTrue,
        );
      },
    );
  });
}
