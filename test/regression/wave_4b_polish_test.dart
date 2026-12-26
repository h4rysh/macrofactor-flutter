import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/providers/food_log_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_secondary_controls.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      theme: AppTheme.darkTheme,
      home: MediaQuery(
        data: const MediaQueryData(size: Size(400, 800)),
        child: Scaffold(body: child),
      ),
    );
  }

  group('Wave 4b Polish & Code-Review Regressions', () {
    testWidgets(
      'SiquePillChip stays compact inside bounded Wrap and exposes semantic tap',
      (tester) async {
        final semantics = tester.ensureSemantics();
        var selected = false;

        await tester.pumpWidget(
          wrap(
            StatefulBuilder(
              builder: (context, setState) {
                return SizedBox(
                  width: 400,
                  child: Wrap(
                    spacing: 8,
                    children: [
                      SiquePillChip(
                        label: '7d',
                        selected: selected,
                        onSelected: (next) => setState(() => selected = next),
                      ),
                      SiquePillChip(
                        label: '14d',
                        selected: !selected,
                        onSelected: (_) {},
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );

        final chipFinder = find.widgetWithText(SiquePillChip, '7d');
        expect(tester.getSize(chipFinder).width, lessThan(200));

        final node = tester.getSemantics(chipFinder);
        final data = node.getSemanticsData();
        expect(data.flagsCollection.isButton, isTrue);
        expect(data.flagsCollection.isSelected, Tristate.isFalse);
        expect(data.hasAction(SemanticsAction.tap), isTrue);

        tester.semantics.tap(find.semantics.byLabel('7d'));
        await tester.pumpAndSettle();

        expect(selected, isTrue);
        expect(
          tester
              .getSemantics(chipFinder)
              .getSemanticsData()
              .flagsCollection
              .isSelected,
          Tristate.isTrue,
        );

        semantics.dispose();
      },
    );

    testWidgets(
      'SiqueSwitchRow toggles on tap and exposes single toggled semantics',
      (tester) async {
        final semantics = tester.ensureSemantics();
        var value = false;

        await tester.pumpWidget(
          wrap(
            StatefulBuilder(
              builder: (context, setState) {
                return SiqueSwitchRow(
                  title: const Text('Auto-expand meals'),
                  value: value,
                  onChanged: (next) => setState(() => value = next),
                );
              },
            ),
          ),
        );

        final rowFinder = find.byType(SiqueSwitchRow);
        final initialData = tester.getSemantics(rowFinder).getSemanticsData();
        expect(initialData.flagsCollection.isToggled, Tristate.isFalse);
        expect(initialData.hasAction(SemanticsAction.tap), isTrue);

        await tester.tap(rowFinder);
        await tester.pumpAndSettle();

        expect(value, isTrue);
        expect(
          tester
              .getSemantics(rowFinder)
              .getSemanticsData()
              .flagsCollection
              .isToggled,
          Tristate.isTrue,
        );

        semantics.dispose();
      },
    );

    test(
      'copyFromDateReturningIds generates fresh syncUuids distinct from source rows',
      () {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        db.insertFoodLog(
          FoodLogEntry(
            id: 0,
            date: '2026-12-24',
            mealType: MealType.breakfast,
            foodId: 1,
            foodName: 'Idli',
            servingQuantity: 2,
            unitName: 'piece',
            gramWeight: 100,
            calories: 140,
            protein: 4,
            carbs: 28,
            fat: 1,
            fiber: 2,
            oilModifier: OilModifier.standard,
            loggedAt: DateTime(2026, 12, 24, 8, 30),
            syncUuid: 'src-uuid-1',
            updatedAt: DateTime.utc(2026, 12, 24, 8, 30),
          ),
        );

        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            selectedDateProvider.overrideWith(
              () => SelectedDateNotifier('2026-12-25'),
            ),
          ],
        );
        addTearDown(container.dispose);
        final notifier = container.read(dailyFoodLogsProvider.notifier);

        final insertedIds = notifier.copyFromDateReturningIds('2026-12-24');
        expect(insertedIds, hasLength(1));

        final copied = db.getFoodLogsForDate('2026-12-25');
        expect(copied, hasLength(1));
        expect(copied.single.syncUuid, isNotNull);
        expect(copied.single.syncUuid, isNot('src-uuid-1'));
        expect(copied.single.updatedAt, isNotNull);
        expect(
          copied.single.updatedAt!.isAfter(DateTime.utc(2026, 12, 24, 8, 30)),
          isTrue,
        );
      },
    );

    test(
      'Fresh v10 schema seeds 36 nutrient definitions and drops redundant v4 indexes',
      () {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        final nutrientCount =
            db.rawDb
                    .select('SELECT COUNT(*) AS cnt FROM nutrient_definitions;')
                    .first['cnt']
                as int;
        expect(nutrientCount, 36);

        final indexRows = db.rawDb
            .select("SELECT name FROM sqlite_master WHERE type = 'index';")
            .map((r) => r['name'] as String)
            .toSet();

        expect(indexRows, isNot(contains('idx_food_logs_date')));
        expect(indexRows, isNot(contains('idx_weight_logs_date')));
        expect(indexRows, isNot(contains('idx_day_completions_date')));
        expect(indexRows, contains('idx_food_logs_user_food'));
        expect(indexRows, contains('idx_food_logs_sync_uuid'));
      },
    );
  });
}
