import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/food/search_food_result_tile.dart';
import 'package:sique/presentation/widgets/macro_gauge_ring.dart';
import 'package:sique/presentation/widgets/nutrition_summary_banner.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.inMemory();
  });

  tearDown(() {
    db.close();
  });

  Widget wrapWorstCase(Widget child, {ThemeData? theme}) {
    return ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        theme: theme ?? AppTheme.darkTheme,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 740),
            textScaler: TextScaler.linear(1.5),
            disableAnimations: true,
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(width: 320, child: child),
            ),
          ),
        ),
      ),
    );
  }

  group('break-ui worst-case stress suite (320px @ 1.5x)', () {
    testWidgets(
      'MacroGaugeRing handles extreme overage in dark & light themes without overflow',
      (tester) async {
        const consumed = NutritionalValues(
          calories: 9999,
          protein: 450,
          carbs: 980,
          fat: 320,
          fiber: 95,
        );
        const targets = MacroTarget(
          calories: 1400,
          proteinGrams: 120,
          carbsGrams: 150,
          fatGrams: 40,
        );

        for (final theme in [AppTheme.darkTheme, AppTheme.lightTheme]) {
          await tester.pumpWidget(
            wrapWorstCase(
              const MacroGaugeRing(
                consumed: consumed,
                targets: targets,
                scopeKey: 'worst_case',
              ),
              theme: theme,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.textContaining('over'), findsWidgets);
        }
      },
    );

    testWidgets(
      'SearchFoodResultTile handles ultra-long name, 99x badge, and isolates sibling + tap',
      (tester) async {
        const worstFood = FoodItem(
          id: -42,
          uuid: 'custom_worst_case_biryani',
          name:
              'Homemade Hyderabadi Dum Mutton Biryani with Extra Caramelized Onions & Double Ghee Tadka (Family Pack)',
          category: 'Main Course',
          region: 'South Indian',
          caloriesPer100g: 245,
          proteinPer100g: 12,
          carbsPer100g: 28,
          fatPer100g: 9,
          fiberPer100g: 2.5,
          iconSvg: 'i1.svg',
          source: 'Custom',
          aliases: '',
          isVerified: true,
        );

        var rowTaps = 0;
        var badgeTaps = 0;
        await tester.pumpWidget(
          wrapWorstCase(
            SearchFoodResultTile(
              food: worstFood,
              searchQuery: 'Biryani',
              index: 0,
              totalCount: 1284,
              isStaged: true,
              stagedCount: 99,
              onTap: () => rowTaps++,
              onQuickStage: () => badgeTaps++,
              onStagedTap: () => badgeTaps++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('99×'), findsOneWidget);

        await tester.tap(find.text('99×'));
        await tester.pumpAndSettle();
        expect(badgeTaps, 1);
        expect(
          rowTaps,
          0,
          reason: 'Sibling SiqueBouncy must isolate + tap from outer row tap',
        );
      },
    );

    testWidgets(
      'NutritionSummaryBanner handles zero-item, huge overage, and 320px/1.5x safely',
      (tester) async {
        final scenarios = [
          (
            consumed: const DailyNutritionAggregate(
              totalCalories: 0,
              totalProtein: 0,
              totalCarbs: 0,
              totalFat: 0,
              totalFiber: 0,
            ),
            targets: const MacroTargets(
              calories: 0,
              proteinGrams: 0,
              carbsGrams: 0,
              fatGrams: 0,
            ),
          ),
          (
            consumed: const DailyNutritionAggregate(
              totalCalories: 8450,
              totalProtein: 380,
              totalCarbs: 910,
              totalFat: 290,
              totalFiber: 85,
            ),
            targets: const MacroTargets(
              calories: 1800,
              proteinGrams: 140,
              carbsGrams: 180,
              fatGrams: 55,
            ),
          ),
        ];

        for (final s in scenarios) {
          await tester.pumpWidget(
            wrapWorstCase(
              NutritionSummaryBanner(
                consumed: s.consumed,
                targets: s.targets,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'SiqueBouncy drag-cancel suppresses tap when pointer moves past kTouchSlop',
      (tester) async {
        var taps = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SiqueBouncy(
                  onTap: () => taps++,
                  child: const SizedBox(
                    width: 140,
                    height: 60,
                    child: Center(child: Text('DragCancelCard')),
                  ),
                ),
              ),
            ),
          ),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('DragCancelCard')),
        );
        await tester.pump(const Duration(milliseconds: 40));
        await gesture.moveBy(const Offset(0, 32)); // > kTouchSlop (18.0)
        await tester.pump(const Duration(milliseconds: 40));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(
          taps,
          0,
          reason: 'Dragging past kTouchSlop must cancel tap and release press',
        );
      },
    );
  });
}
