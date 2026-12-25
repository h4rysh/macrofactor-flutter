import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/quick_actions_sheet.dart';
import 'package:sique/presentation/screens/scaffold_with_nav_bar.dart';
import 'package:sique/presentation/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const expectedLabels = <String>[
    'Search Food',
    'Scan Barcode',
    'Quick Add Macros',
    'Log Scale Weight',
    "Copy Yesterday's Meals",
    'Add Day Note',
  ];

  double resolveTileOpacity(WidgetTester tester, String label) {
    final textFinder = find.text(label);
    expect(textFinder, findsOneWidget);

    final fadeFinder = find.ancestor(
      of: textFinder,
      matching: find.byType(FadeTransition),
    );
    if (fadeFinder.evaluate().isNotEmpty) {
      return tester.widget<FadeTransition>(fadeFinder.first).opacity.value;
    }

    final opacityFinder = find.ancestor(
      of: textFinder,
      matching: find.byType(Opacity),
    );
    if (opacityFinder.evaluate().isNotEmpty) {
      return tester.widget<Opacity>(opacityFinder.first).opacity;
    }

    fail('Expected FadeTransition or Opacity ancestor for "$label"');
  }

  group('QuickActionsSheet radial bloom', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.inMemory();
    });

    tearDown(() {
      db.close();
    });

    testWidgets('renders all 6 quick actions with and without origin',
        (tester) async {
      for (final origin in <Offset?>[const Offset(200, 760), null]) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: QuickActionsSheet(origin: origin),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        for (final label in expectedLabels) {
          expect(find.text(label), findsOneWidget);
          expect(resolveTileOpacity(tester, label), closeTo(1.0, 0.001));
        }
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('tile is tappable mid-flight at 120ms', (tester) async {
      late NavigatorState navigator;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            selectedDateProvider.overrideWith((ref) => '2026-11-22'),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  navigator = Navigator.of(context);
                  return ElevatedButton(
                    onPressed: () => QuickActionsSheet.show(
                      context,
                      origin: const Offset(200, 760),
                    ),
                    child: const Text('Open'),
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.byType(QuickActionsSheet), findsOneWidget);
      expect(navigator.canPop(), isTrue);

      await tester.tap(find.text("Copy Yesterday's Meals"));
      await tester.pump();

      // Sheet route popped immediately without waiting for 360ms bloom.
      expect(navigator.canPop(), isFalse);
      expect(find.text('No meals logged yesterday to copy'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.byType(QuickActionsSheet), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dismissing mid-bloom leaves zero pending timers',
        (tester) async {
      late NavigatorState navigator;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  navigator = Navigator.of(context);
                  return ElevatedButton(
                    onPressed: () => QuickActionsSheet.show(
                      context,
                      origin: const Offset(200, 760),
                    ),
                    child: const Text('Open'),
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.byType(QuickActionsSheet), findsOneWidget);
      navigator.pop();
      await tester.pumpAndSettle();

      expect(find.byType(QuickActionsSheet), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('disableAnimations renders immediately at opacity 1.0',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: Scaffold(
                body: QuickActionsSheet(origin: Offset(200, 760)),
              ),
            ),
          ),
        ),
      );

      await tester.pump();

      for (final label in expectedLabels) {
        expect(find.text(label), findsOneWidget);
        expect(resolveTileOpacity(tester, label), closeTo(1.0, 0.001));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'ScaffoldWithNavBar center FAB tap opens QuickActionsSheet with non-null origin',
        (tester) async {
      db.setSetting('onboarding_completed', 'true');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const ScaffoldWithNavBar(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Open quick actions menu'));
      await tester.pumpAndSettle();

      final sheet = tester.widget<QuickActionsSheet>(
        find.byType(QuickActionsSheet),
      );
      expect(sheet.origin, isNotNull);
      expect(tester.takeException(), isNull);
    });
  });
}
