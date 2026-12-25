import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/providers/food_log_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/timeline_food_card.dart';
import 'package:sique/presentation/widgets/timeline_hour_slot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  DailyFoodLogEntry makeEntry({
    int id = 42,
    String name = 'Dal Tadka',
    DateTime? loggedAt,
  }) {
    return DailyFoodLogEntry(
      id: id,
      date: '2026-12-25',
      mealType: MealType.lunch,
      foodId: 101,
      foodName: name,
      servingQuantity: 1.0,
      unitName: '1 katori',
      gramWeight: 150.0,
      calories: 180.0,
      protein: 9.0,
      carbs: 22.0,
      fat: 6.0,
      fiber: 4.0,
      oilModifier: OilModifier.standard,
      loggedAt: loggedAt ?? DateTime(2026, 12, 25, 13, 15),
      iconSvg: 'bowl',
    );
  }

  Widget buildCard({
    required DailyFoodLogEntry entry,
    required bool isFreshArrival,
    VoidCallback? onArrivalHighlightComplete,
    bool disableAnimations = false,
  }) {
    return MaterialApp(
      theme: AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          disableAnimations: disableAnimations,
        ),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: TimelineFoodCard(
              entry: entry,
              isFreshArrival: isFreshArrival,
              onArrivalHighlightComplete: onArrivalHighlightComplete,
              onTap: () {},
              onDelete: () {},
            ),
          ),
        ),
      ),
    );
  }

  group('pruneAndRecordLoggedIds', () {
    test('prunes entries older than 6 seconds and ignores non-positive IDs',
        () {
      final base = DateTime(2026, 12, 25, 12, 0, 0);
      final current = <int, DateTime>{
        1: base.subtract(const Duration(seconds: 7)),
        2: base.subtract(const Duration(seconds: 6)),
        3: base.subtract(const Duration(seconds: 2)),
      };

      final next = pruneAndRecordLoggedIds(current, [0, -5, 4], base);

      expect(next.containsKey(1), isFalse);
      expect(next[2], base.subtract(const Duration(seconds: 6)));
      expect(next[3], base.subtract(const Duration(seconds: 2)));
      expect(next[4], base);
      expect(next.containsKey(0), isFalse);
      expect(next.containsKey(-5), isFalse);
      expect(() => next[99] = base, throwsUnsupportedError);
    });
  });

  group('TimelineFoodCard arrival highlight', () {
    testWidgets(
      'plays 380ms arrival animation once and calls onArrivalHighlightComplete',
      (tester) async {
        var completedCount = 0;
        final entry = makeEntry();

        await tester.pumpWidget(
          buildCard(
            entry: entry,
            isFreshArrival: true,
            onArrivalHighlightComplete: () => completedCount++,
          ),
        );

        await tester.pump(const Duration(milliseconds: 120));
        expect(completedCount, 0);
        expect(find.byType(DecoratedBox), findsWidgets);

        await tester.pump(const Duration(milliseconds: 280));
        expect(completedCount, 1);

        // Rebuild with changed MediaQuery — animation must not restart.
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(412, 915),
                disableAnimations: false,
              ),
              child: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: TimelineFoodCard(
                    entry: entry,
                    isFreshArrival: true,
                    onArrivalHighlightComplete: () => completedCount++,
                    onTap: () {},
                    onDelete: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(completedCount, 1);
      },
    );

    testWidgets(
      'does not invoke onArrivalHighlightComplete when isFreshArrival is false',
      (tester) async {
        var completedCount = 0;
        await tester.pumpWidget(
          buildCard(
            entry: makeEntry(),
            isFreshArrival: false,
            onArrivalHighlightComplete: () => completedCount++,
          ),
        );

        await tester.pumpAndSettle();
        expect(completedCount, 0);
      },
    );

    testWidgets(
      'skips arrival animation and settles cleanly when disableAnimations is true',
      (tester) async {
        var completedCount = 0;
        await tester.pumpWidget(
          buildCard(
            entry: makeEntry(),
            isFreshArrival: true,
            disableAnimations: true,
            onArrivalHighlightComplete: () => completedCount++,
          ),
        );

        await tester.pumpAndSettle();
        expect(completedCount, 0);
        expect(find.text('Dal Tadka'), findsOneWidget);
      },
    );

    testWidgets(
      'didUpdateWidget starts arrival when isFreshArrival turns true and settles at 1.0',
      (tester) async {
        var completedCount = 0;
        final entry = makeEntry();

        await tester.pumpWidget(
          buildCard(
            entry: entry,
            isFreshArrival: false,
            onArrivalHighlightComplete: () => completedCount++,
          ),
        );
        await tester.pumpAndSettle();
        expect(completedCount, 0);

        await tester.pumpWidget(
          buildCard(
            entry: entry,
            isFreshArrival: true,
            onArrivalHighlightComplete: () => completedCount++,
          ),
        );

        await tester.pump(const Duration(milliseconds: 120));
        expect(completedCount, 0);

        await tester.pump(const Duration(milliseconds: 280));
        expect(completedCount, 1);

        final transforms = tester.widgetList<Transform>(
          find.descendant(
            of: find.byType(TimelineFoodCard),
            matching: find.byType(Transform),
          ),
        );
        for (final t in transforms) {
          expect(t.transform.getMaxScaleOnAxis(), closeTo(1.0, 0.001));
        }

        await tester.pumpWidget(
          buildCard(
            entry: entry,
            isFreshArrival: false,
            onArrivalHighlightComplete: () => completedCount++,
          ),
        );
        await tester.pumpAndSettle();
        expect(completedCount, 1);
      },
    );
  });

  group('TimelineHourSlot keyed arrival rows', () {
    testWidgets(
      'inserting earlier entry before fresh TimelineFoodCard does not stick scale at 0.985 and completes exact fresh ID',
      (tester) async {
        final completedIds = <int>[];
        final freshEntry = makeEntry(
          id: 42,
          name: 'Dal Tadka',
          loggedAt: DateTime(2026, 12, 25, 13, 30),
        );
        final earlierEntry = makeEntry(
          id: 41,
          name: 'Cucumber Raita',
          loggedAt: DateTime(2026, 12, 25, 13, 10),
        );

        Widget buildSlot(
          List<DailyFoodLogEntry> entries,
          Set<int> freshIds,
        ) {
          return MaterialApp(
            theme: AppTheme.darkTheme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(390, 844),
                disableAnimations: false,
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: TimelineHourSlot(
                    hour: 13,
                    entries: entries,
                    isCollapsed: false,
                    freshEntryIds: freshIds,
                    onArrivalHighlightComplete: completedIds.add,
                    onAddTap: () {},
                    onEntryTap: (_) {},
                    onEntryDelete: (_) {},
                  ),
                ),
              ),
            ),
          );
        }

        await tester.pumpWidget(buildSlot([freshEntry], const {42}));
        await tester.pump(const Duration(milliseconds: 120));
        expect(completedIds, isEmpty);

        // Insert an earlier-timestamped entry in front of the active fresh card.
        await tester.pumpWidget(
          buildSlot([earlierEntry, freshEntry], const {42}),
        );

        await tester.pump(const Duration(milliseconds: 280));
        expect(completedIds, [42]);

        await tester.pumpAndSettle();
        expect(completedIds, [42]);

        final cards = find.byType(TimelineFoodCard);
        expect(cards, findsNWidgets(2));
        for (var i = 0; i < 2; i++) {
          final transforms = tester.widgetList<Transform>(
            find.descendant(
              of: cards.at(i),
              matching: find.byType(Transform),
            ),
          );
          for (final t in transforms) {
            expect(
              t.transform.getMaxScaleOnAxis(),
              closeTo(1.0, 0.001),
              reason: 'Row $i must not remain stuck at 0.985 scale',
            );
          }
        }
      },
    );
  });
}
