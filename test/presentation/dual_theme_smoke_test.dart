import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/dashboard_screen.dart';
import 'package:sique/presentation/screens/food_log_screen.dart';
import 'package:sique/presentation/screens/more_screen.dart';
import 'package:sique/presentation/screens/strategy_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/screens/quick_actions_sheet.dart';
import 'package:sique/presentation/screens/scaffold_with_nav_bar.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.inMemory();
  });

  tearDown(() {
    db.close();
  });

  void configureViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Widget buildThemedApp({required Widget home, required ThemeData theme}) {
    return ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(theme: theme, home: home),
    );
  }

  for (final entry in <String, ThemeData>{
    'lightTheme': AppTheme.lightTheme,
    'darkTheme': AppTheme.darkTheme,
  }.entries) {
    final themeName = entry.key;
    final themeData = entry.value;

    group('Dual-theme smoke tests ($themeName)', () {
      testWidgets('DashboardScreen renders without overflow or exceptions', (
        tester,
      ) async {
        configureViewport(tester);
        await tester.pumpWidget(
          buildThemedApp(home: const DashboardScreen(), theme: themeData),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DashboardScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('FoodLogScreen renders without overflow or exceptions', (
        tester,
      ) async {
        configureViewport(tester);
        await tester.pumpWidget(
          buildThemedApp(home: const FoodLogScreen(), theme: themeData),
        );
        await tester.pumpAndSettle();

        expect(find.byType(FoodLogScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('StrategyScreen renders without overflow or exceptions', (
        tester,
      ) async {
        configureViewport(tester);
        await tester.pumpWidget(
          buildThemedApp(home: const StrategyScreen(), theme: themeData),
        );
        await tester.pumpAndSettle();

        expect(find.byType(StrategyScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'MoreScreen renders and switches System -> Light -> Dark without exceptions',
        (tester) async {
          configureViewport(tester);
          await tester.pumpWidget(
            buildThemedApp(home: const MoreScreen(), theme: themeData),
          );
          await tester.pumpAndSettle();

          expect(find.byType(MoreScreen), findsOneWidget);
          final segmentedFinder = find.byKey(
            const Key('more_appearance_segmented'),
          );
          expect(segmentedFinder, findsOneWidget);

          await tester.tap(
            find.descendant(of: segmentedFinder, matching: find.text('Light')),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.descendant(of: segmentedFinder, matching: find.text('Dark')),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('ScaffoldWithNavBar renders without overflow or exceptions', (
        tester,
      ) async {
        configureViewport(tester);
        await tester.pumpWidget(
          buildThemedApp(home: const ScaffoldWithNavBar(), theme: themeData),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ScaffoldWithNavBar), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('QuickActionsSheet renders without overflow or exceptions', (
        tester,
      ) async {
        configureViewport(tester);
        await tester.pumpWidget(
          buildThemedApp(
            home: const Scaffold(body: QuickActionsSheet()),
            theme: themeData,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(QuickActionsSheet), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }
}
