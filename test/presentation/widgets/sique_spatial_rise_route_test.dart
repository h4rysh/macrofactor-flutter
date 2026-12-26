import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/food_search_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_sheet_depth_host.dart';

void main() {
  testWidgets(
    'FoodSearchScreen.route drives SiqueSheetDepthController, renders frame-0 results, and unregisters on pop',
    (tester) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      db.insertFood(
        const FoodItem(
          id: 1,
          uuid: 'food-masala-dosa',
          name: 'Masala Dosa',
          aliases: 'dosa',
          category: 'South Indian',
          region: 'South India',
          source: 'IFCT',
          iconSvg: 'i001.svg',
          caloriesPer100g: 250,
          proteinPer100g: 6,
          carbsPer100g: 38,
          fatPer100g: 8,
          fiberPer100g: 2,
          isVerified: true,
        ),
      );

      final depth = SiqueSheetDepthController();
      addTearDown(depth.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: SiqueSheetDepthScope(
            controller: depth,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).push(FoodSearchScreen.route());
                      },
                      child: const Text('Open Search'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(depth.progress, 0.0);

      await tester.tap(find.text('Open Search'));
      // Mid-transition pump: depth controller advances and frame-0 results appear immediately without spinner.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(depth.progress, greaterThan(0.0));
      expect(find.byType(FoodSearchScreen), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Masala Dosa'), findsWidgets);

      await tester.pumpAndSettle();
      expect(depth.progress, closeTo(1.0, 1e-3));

      Navigator.of(tester.element(find.byType(FoodSearchScreen))).pop();
      await tester.pumpAndSettle();
      expect(depth.progress, closeTo(0.0, 1e-3));
    },
  );

  testWidgets(
    'FoodSearchScreen.route skips depth animation with disableAnimations',
    (tester) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      final depth = SiqueSheetDepthController();
      addTearDown(depth.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: SiqueSheetDepthScope(
            controller: depth,
            child: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: MaterialApp(
                theme: AppTheme.darkTheme,
                home: Builder(
                  builder: (context) => Scaffold(
                    body: ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).push(FoodSearchScreen.route());
                      },
                      child: const Text('Open Search'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Search'));
      await tester.pumpAndSettle();

      expect(find.byType(FoodSearchScreen), findsOneWidget);
      expect(depth.progress, 0.0);
    },
  );
}
