import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/food_search_indian_staples.dart';
import 'package:sique/presentation/widgets/indian_serving_controls.dart';
import 'package:sique/presentation/widgets/plate_metric_dials.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';
import 'package:sique/presentation/widgets/sique_rolling_digits.dart';

Widget _wrap(Widget child, {bool disableAnimations = false}) {
  return MaterialApp(
    theme: AppTheme.darkTheme,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  testWidgets(
    'PlateHeaderSummary uses SiqueNumberTick and tabular figures on 40pt kcal',
    (tester) async {
      const food = FoodItem(
        id: 1,
        uuid: 'paneer_1',
        name: 'Paneer',
        aliases: 'cottage cheese',
        category: 'Dairy',
        region: 'India',
        source: 'IFCT',
        caloriesPer100g: 265,
        proteinPer100g: 18,
        carbsPer100g: 1.2,
        fatPer100g: 20,
        fiberPer100g: 0,
        iconSvg: '',
      );

      await tester.pumpWidget(
        _wrap(
          const PlateHeaderSummary(
            food: food,
            effectiveCalories: 265,
            budgetText: '1,200 kcal left',
            budgetColor: Colors.green,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SiqueNumberTick), findsOneWidget);
      final kcalText = tester.widget<Text>(find.text('265'));
      expect(
        kcalText.style?.fontFeatures?.any((f) => f.feature == 'tnum'),
        isTrue,
      );
    },
  );

  testWidgets('PlateTargetDial animates ring with rounded stroke cap', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const PlateTargetDial(
          label: 'Protein',
          percentage: 65,
          color: Colors.red,
        ),
      ),
    );
    await tester.pump();
    final indicator = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(indicator.strokeCap, StrokeCap.round);
    expect(find.byType(TweenAnimationBuilder<double>), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('PlateReviewBar ticks item count and calorie total', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Stack(
            children: [
              PlateReviewBar(
                itemCount: 2,
                totalCalories: 420,
                onExpand: () {},
                onDone: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SiqueNumberTick), findsOneWidget);
    expect(find.byType(SiqueRollingDigits), findsOneWidget);
    expect(find.text('420 kcal total'), findsOneWidget);
  });
}
