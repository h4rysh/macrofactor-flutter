import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/expenditure_kalman_v5.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/strategy_screen.dart';

void main() {
  group('Strategy & Kalman Water Removal (Task 1.4)', () {
    testWidgets('StrategyScreen omits Water telemetry UI completely', (
      tester,
    ) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => DateTime(2026, 4, 10)),
          ],
          child: const MaterialApp(home: StrategyScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Water'), findsNothing);
      expect(find.byIcon(Icons.water_drop_rounded), findsNothing);
    });

    test(
      'expenditureStateProvider ignores water intake spikes in WaterDao',
      () {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        final today = DateTime(2026, 4, 10);
        for (var d = 3; d <= 10; d++) {
          final date = DateTime(2026, 4, d);
          final dateStr = '2026-04-${d.toString().padLeft(2, '0')}';
          db.insertWeightLog(dateStr, 75.0, 'scale');
          if (d < 10) {
            db.waterDao.logWater(2000, date: date, loggedAt: date);
          }
        }

        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => today),
          ],
        );
        addTearDown(container.dispose);

        final before = container.read(expenditureStateProvider);

        // Log a huge 3500ml water spike directly into WaterDao on 2026-04-10.
        // Expenditure Kalman V5 must ignore water completely.
        db.waterDao.logWater(3500, date: today, loggedAt: today);
        container.invalidate(expenditureStateProvider);
        final after = container.read(expenditureStateProvider);

        expect(after.weightVariance, equals(before.weightVariance));
        expect(after.expenditureKcal, equals(before.expenditureKcal));
      },
    );

    test(
      'weeklyChallengesProvider does not rebuild on WaterDao mutations',
      () async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => DateTime(2026, 4, 10)),
          ],
        );
        addTearDown(container.dispose);

        var rebuildCount = 0;
        container.listen(weeklyChallengesProvider, (_, __) => rebuildCount++);
        final initialCount = rebuildCount;

        db.waterDao.logWater(
          1000,
          date: DateTime(2026, 4, 10),
          loggedAt: DateTime(2026, 4, 10),
        );
        await Future<void>.delayed(Duration.zero);

        expect(rebuildCount, equals(initialCount));
      },
    );

    test(
      'ExpenditureKalmanV5 processes days cleanly without waterMl parameter',
      () {
        final filter = ExpenditureKalmanV5(
          initialExpenditureKcal: 2300,
          initialWeightKg: 75.0,
        );
        final state = filter.processDay(
          DailyExpenditureInputV5(
            date: DateTime(2026, 4, 1),
            scaleWeightKg: 75.2,
            loggedIntakeKcal: 2100,
            sodiumMg: 2000,
            hadExtendedFast: false,
          ),
        );
        expect(state.expenditureKcal, greaterThan(0));
        expect(state.weightVariance, closeTo(0.25, 0.25));
      },
    );
  });
}
