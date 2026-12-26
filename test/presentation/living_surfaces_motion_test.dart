import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/dashboard_screen.dart';
import 'package:sique/presentation/screens/food_log_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/food_search_indian_staples.dart';

void main() {
  Widget wrapWithDb(
    AppDatabase db,
    Widget child, {
    bool disableAnimations = false,
  }) {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 25, 12, 0)),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: disableAnimations),
          child: child,
        ),
      ),
    );
  }

  group('Wave M2 Living Surfaces Motion', () {
    testWidgets('PlateReviewBar pulses on increment and opens on swipe-up', (
      tester,
    ) async {
      var expanded = 0;
      var done = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Stack(
              children: [
                PlateReviewBar(
                  itemCount: 1,
                  totalCalories: 250,
                  onExpand: () => expanded++,
                  onDone: () => done++,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Stack(
              children: [
                PlateReviewBar(
                  itemCount: 2,
                  totalCalories: 520,
                  onExpand: () => expanded++,
                  onDone: () => done++,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.fling(
        find.byType(PlateReviewBar),
        const Offset(0, -120),
        800,
      );
      await tester.pumpAndSettle();
      expect(expanded, 1);
      expect(done, 0);
    });

    testWidgets(
      'Dashboard sticky macro pill reveals after scrolling past hero',
      (tester) async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        await tester.pumpWidget(wrapWithDb(db, const DashboardScreen()));
        await tester.pumpAndSettle();

        final pill = find.byKey(const Key('dashboard_sticky_macro_pill'));
        expect(pill, findsOneWidget);

        await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
        await tester.pumpAndSettle();

        final opacityWidget = tester.widget<AnimatedOpacity>(
          find.ancestor(of: pill, matching: find.byType(AnimatedOpacity)).first,
        );
        expect(opacityWidget.opacity, 1.0);
      },
    );

    testWidgets('FoodLogScreen date header horizontal fling steps day safely', (
      tester,
    ) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 25, 12, 0)),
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

      final initial = container.read(selectedDateProvider);
      await tester.fling(find.text('Today').first, const Offset(220, 0), 900);
      await tester.pumpAndSettle();
      expect(container.read(selectedDateProvider), isNot(initial));
    });
  });
}
