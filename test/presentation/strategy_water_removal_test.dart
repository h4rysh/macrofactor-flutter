import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/expenditure_kalman_v5.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/widgets/strategy/lifestyle_telemetry_strip.dart';

void main() {
  group('Strategy & Kalman Water Removal (Task 1.4)', () {
    testWidgets(
        'LifestyleTelemetryStrip renders Fasting and Workouts pills and omits Water',
        (tester) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: const MaterialApp(
            home: Scaffold(
              body: LifestyleTelemetryStrip(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fasting'), findsOneWidget);
      expect(find.text('Workouts'), findsOneWidget);
      expect(find.text('Water'), findsNothing);
      expect(find.byIcon(Icons.water_drop_rounded), findsNothing);
    });

    test(
        'expenditureStateProvider ignores water intake spikes and does not watch dailyWaterProvider',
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

      // Log a huge 3500ml water spike on 2026-04-10 (today) and read again.
      // With waterMl removed, expenditureStateProvider must not react to dailyWaterProvider.
      container.read(dailyWaterProvider.notifier).addWater(3500);
      final after = container.read(expenditureStateProvider);

      expect(after.weightVariance, equals(before.weightVariance));
      expect(after.expenditureKcal, equals(before.expenditureKcal));
    });

    test(
        'weeklyChallengesProvider does not rebuild on dailyWaterProvider changes',
        () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      var rebuildCount = 0;
      container.listen(
        weeklyChallengesProvider,
        (_, __) => rebuildCount++,
      );
      final initialCount = rebuildCount;

      container.read(dailyWaterProvider.notifier).addWater(1000);
      await Future<void>.delayed(Duration.zero);

      expect(rebuildCount, equals(initialCount));
    });

    test('ExpenditureKalmanV5 processes days cleanly without waterMl parameter',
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
    });
  });
}
