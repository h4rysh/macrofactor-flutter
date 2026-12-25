import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';
import 'package:sique/presentation/widgets/strategy/goal_and_metabolic_hero_card.dart';
import 'package:sique/presentation/widgets/strategy/seven_day_distribution_chart.dart';
import 'package:sique/presentation/widgets/weekly_challenge_card.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.inMemory();
  });

  tearDown(() {
    db.close();
  });

  Widget wrap(Widget child) {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(child: child),
        ),
      ),
    );
  }

  WeeklyChallengeModel sampleChallenge() {
    final start = DateTime(2026, 12, 21);
    return WeeklyChallengeModel(
      id: 'wc_test_1',
      title: 'Protein Anchor',
      description: 'Hit 30g protein at breakfast 4 times this week.',
      type: ChallengeType.proteinAnchor,
      targetMetric: 'breakfast_protein_30g',
      targetValue: 4,
      currentValue: 1,
      unit: 'days',
      weekStartDate: start,
      weekEndDate: start.add(const Duration(days: 6)),
      createdAt: start,
    );
  }

  testWidgets('GoalAndMetabolicHeroCard omits confidence percentage badge',
      (tester) async {
    await tester.pumpWidget(wrap(const GoalAndMetabolicHeroCard()));
    await tester.pumpAndSettle();

    expect(find.textContaining('% conf'), findsNothing);
    expect(find.text('Adaptive Burn'), findsOneWidget);
    expect(find.text('Goal Progress'), findsOneWidget);
  });

  testWidgets(
      'SevenDayDistributionChart omits WORKOUT/REST pill and filler footer',
      (tester) async {
    await tester.pumpWidget(wrap(const SevenDayDistributionChart()));
    await tester.pumpAndSettle();

    expect(find.text('WORKOUT'), findsNothing);
    expect(find.text('REST'), findsNothing);
    expect(find.text('7-day total matches your weekly goal.'), findsNothing);
  });

  testWidgets('WeeklyChallengeCard omits outer SiqueTonalCard when embedded',
      (tester) async {
    final challenge = sampleChallenge();

    await tester.pumpWidget(
      wrap(WeeklyChallengeCard(challenge: challenge, embedded: true)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SiqueTonalCard), findsNothing);

    await tester.pumpWidget(
      wrap(WeeklyChallengeCard(challenge: challenge, embedded: false)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SiqueTonalCard), findsOneWidget);
  });
}
