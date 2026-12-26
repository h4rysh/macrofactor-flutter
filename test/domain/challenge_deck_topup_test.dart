import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/presentation/providers/app_providers.dart';

void main() {
  test(
    'WeeklyChallengesNotifier tops up partial 2-challenge deck to 3 without dropping existing rows',
    () {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final now = DateTime(2026, 12, 25, 10, 0);
      final weekStart = DateTime(2026, 12, 21);
      final weekEnd = DateTime(2026, 12, 28, 23, 59);

      db.challengesDao.upsertChallenge(
        WeeklyChallengeModel(
          id: 'existing_habit_1',
          userId: 'default_user',
          type: ChallengeType.proteinAnchor,
          templateId: 'hab_protein_anchor',
          title: 'Protein Anchor',
          description: 'Hit daily protein target.',
          targetMetric: 'days_hit',
          targetValue: 4.0,
          currentValue: 1.0,
          unit: 'days',
          status: ChallengeStatus.active,
          weekStartDate: weekStart,
          weekEndDate: weekEnd,
          createdAt: weekStart,
        ),
      );
      db.challengesDao.upsertChallenge(
        WeeklyChallengeModel(
          id: 'existing_wc_1',
          userId: 'default_user',
          type: ChallengeType.fiberBuilder,
          templateId: 'wc_whole_food_fiber_day',
          title: 'Whole-Food 30g Fiber Day',
          description: 'Hit 30g fiber in one day.',
          targetMetric: 'fiber_30g_day',
          targetValue: 1.0,
          currentValue: 0.0,
          unit: 'day',
          status: ChallengeStatus.active,
          isWildcard: true,
          weekStartDate: weekStart,
          weekEndDate: weekEnd,
          createdAt: weekStart,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);

      final deck = container.read(weeklyChallengesProvider);
      expect(deck.length, equals(3));
      expect(deck.any((c) => c.id == 'existing_habit_1'), isTrue);
      expect(deck.any((c) => c.id == 'existing_wc_1'), isTrue);
      expect(deck.where((c) => c.isWildcard).length, equals(1));
    },
  );
}
