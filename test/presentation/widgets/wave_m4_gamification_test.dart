import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/weight_trend_v2.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/nutrition_summary_banner.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';
import 'package:sique/presentation/widgets/strategy/strategy_preferences_sheet.dart';
import 'package:sique/presentation/widgets/weekly_challenge_card.dart';
import 'package:sique/presentation/widgets/weight_trend_card.dart';

void main() {
  testWidgets(
      'StrategyPreferencesSection defaults extreme wildcards off and disables empty reset',
      (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(child: StrategyPreferencesSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final extremeSwitch = tester.widget<Switch>(
      find.byKey(const Key('strategy_extreme_wildcards_switch')),
    );
    expect(extremeSwitch.value, isFalse);

    final resetBtn = tester.widget<OutlinedButton>(
      find.byKey(const Key('reset_retired_challenges_btn')),
    );
    expect(resetBtn.onPressed, isNull);
  });

  testWidgets('NutritionSummaryBanner renders calm 7-day continuity strip',
      (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: NutritionSummaryBanner(
              consumed: DailyNutritionAggregate(
                totalCalories: 1200,
                totalProtein: 90,
                totalFat: 40,
                totalCarbs: 120,
              ),
              targets: MacroTarget(
                calories: 2000,
                proteinGrams: 150,
                carbsGrams: 200,
                fatGrams: 67,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('/ 7 days logged'), findsOneWidget);
  });

  testWidgets('WeightTrendCard gates goal milestone celebration copy',
      (tester) async {
    final point = WeightTrendPoint(
      date: DateTime(2026, 12, 19),
      scaleWeightKg: 70.0,
      trendWeightKg: 70.0,
      noiseMinKg: 68.9,
      noiseMaxKg: 71.1,
    );
    var reachedCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: WeightTrendCard(
            latestTrendPoint: point,
            targetWeightKg: 70.0,
            weeklyRatePct: 0.5,
            compact: true,
            goalMilestoneCelebrated: false,
            onGoalMilestoneReached: () => reachedCount++,
            onLogWeightTap: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Goal weight reached!'), findsOneWidget);
    expect(reachedCount, 1);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: WeightTrendCard(
            latestTrendPoint: point,
            targetWeightKg: 70.0,
            weeklyRatePct: 0.5,
            compact: true,
            goalMilestoneCelebrated: true,
            onLogWeightTap: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Maintaining at goal weight'), findsOneWidget);
  });

  testWidgets('Completed WeeklyChallengeCard has no colored glow BoxShadow',
      (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    final challenge = WeeklyChallengeModel(
      id: 'ch_done',
      userId: db.currentUserId,
      type: ChallengeType.proteinAnchor,
      title: 'Protein Anchor',
      description: 'Hit 140g protein',
      targetMetric: 'days_hit',
      targetValue: 5,
      currentValue: 5,
      unit: 'days',
      status: ChallengeStatus.completed,
      weekStartDate: DateTime(2026, 12, 14),
      weekEndDate: DateTime(2026, 12, 20),
      createdAt: DateTime(2026, 12, 14),
      completedAt: DateTime(2026, 12, 18),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: WeeklyChallengeCard(challenge: challenge),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final card = tester.widget<SiqueTonalCard>(find.byType(SiqueTonalCard));
    expect(card.boxShadow, isNull);
  });
}
