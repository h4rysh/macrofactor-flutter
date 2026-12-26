import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/domain/models/workout_session.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/food/barcode_reticle_overlay.dart';
import 'package:sique/presentation/widgets/food/best_match_food_card.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

void main() {
  Widget wrap(Widget child, {bool disableAnimations = false}) {
    return MaterialApp(
      theme: AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(body: Center(child: child)),
      ),
    );
  }

  testWidgets(
    'TC-A11Y-01: BestMatchFoodCard quick-stage Semantics forwards tap action',
    (tester) async {
      final semantics = tester.ensureSemantics();
      var staged = 0;
      const food = FoodItem(
        id: 1,
        uuid: 'food-egg-1',
        name: 'Whole Egg',
        aliases: '',
        region: 'IN',
        category: 'Eggs',
        iconSvg: '',
        caloriesPer100g: 155,
        proteinPer100g: 12.6,
        carbsPer100g: 1.1,
        fatPer100g: 10.6,
        fiberPer100g: 0.0,
        source: 'ICMR-NIN IFCT 2017',
      );

      await tester.pumpWidget(
        wrap(
          BestMatchFoodCard(
            food: food,
            isStaged: false,
            onTap: () {},
            onQuickStage: () => staged++,
          ),
        ),
      );

      final finder = find.bySemanticsLabel('Stage Whole Egg on plate');
      expect(finder, findsOneWidget);
      final node = tester.getSemantics(finder);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      tester.semantics.tap(find.semantics.byLabel('Stage Whole Egg on plate'));
      await tester.pump();
      expect(staged, 1);
      semantics.dispose();
    },
  );

  testWidgets('TC-A11Y-02: inert SiqueBouncy does not announce as a button', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      wrap(
        const SiqueBouncy(
          semanticLabel: 'Static label',
          child: Text('Static label'),
        ),
      ),
    );

    final data = tester
        .getSemantics(find.byType(SiqueBouncy))
        .getSemanticsData();
    expect(data.flagsCollection.isButton, isFalse);
    semantics.dispose();
  });

  testWidgets(
    'TC-MOT-03: BarcodeReticleOverlay renders cleanly under reduced motion',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          const SizedBox(
            width: 240,
            height: 240,
            child: BarcodeReticleOverlay(),
          ),
          disableAnimations: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BarcodeReticleOverlay), findsOneWidget);
    },
  );

  test(
    'TC-DATA-02: models tolerate malformed date strings without throwing',
    () {
      final epoch = DateTime.fromMillisecondsSinceEpoch(0);
      final workout = WorkoutSession.fromMap(const {
        'id': 'w2',
        'start_time': 'bad-start',
        'end_time': 'bad-end',
        'duration_minutes': 45,
        'workout_type': 'strength',
        'created_at': 'bad-created',
      });
      expect(workout.startTime, epoch);
      expect(workout.endTime, epoch);
      expect(workout.createdAt, epoch);

      final challenge = WeeklyChallengeModel.fromMap(const {
        'id': 'c1',
        'week_start_date': 'invalid',
        'week_end_date': '',
        'completed_at': 'invalid',
        'created_at': 'invalid',
        'title': 'Protein',
        'description': 'Hit target',
        'target_metric': 'protein',
        'unit': 'days',
        'target_value': 5.0,
        'current_value': 2.0,
        'status': 'active',
      });
      expect(challenge.weekStartDate, epoch);
      expect(challenge.weekEndDate, epoch);
      expect(challenge.completedAt, isNull);
      expect(challenge.createdAt, epoch);
    },
  );
}
