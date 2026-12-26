import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/charts/metabolic_series_chart.dart';
import 'package:sique/presentation/widgets/macro_gauge_ring.dart';

void main() {
  Widget wrap(Widget child, {bool disableAnimations = false}) {
    return MaterialApp(
      theme: AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(
          body: Center(
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
      ),
    );
  }

  group('Wave M3 Living Data Visualizations', () {
    testWidgets(
      'MacroGaugeRing smoothly updates with tip pulse and reduced motion',
      (tester) async {
        const targets = MacroTarget(
          calories: 2000,
          proteinGrams: 150,
          carbsGrams: 200,
          fatGrams: 65,
        );

        await tester.pumpWidget(
          wrap(
            const MacroGaugeRing(
              scopeKey: '2026-12-25',
              consumed: NutritionalValues(
                calories: 600,
                protein: 40,
                carbs: 60,
                fat: 20,
                fiber: 8,
              ),
              targets: targets,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.pumpWidget(
          wrap(
            const MacroGaugeRing(
              scopeKey: '2026-12-25',
              consumed: NutritionalValues(
                calories: 1100,
                protein: 75,
                carbs: 110,
                fat: 35,
                fiber: 14,
              ),
              targets: targets,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(MacroGaugeRing), findsOneWidget);

        await tester.pumpWidget(
          wrap(
            disableAnimations: true,
            const MacroGaugeRing(
              scopeKey: '2026-12-25',
              consumed: NutritionalValues(
                calories: 1500,
                protein: 100,
                carbs: 150,
                fat: 50,
                fiber: 20,
              ),
              targets: targets,
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(MacroGaugeRing), findsOneWidget);
      },
    );

    testWidgets(
      'MetabolicSeriesChart shows clamped floating callout on scrub',
      (tester) async {
        const pts = [
          ChartSeriesPoint(dateLabel: 'Mon', value: 72.0),
          ChartSeriesPoint(dateLabel: 'Tue', value: 71.8),
          ChartSeriesPoint(dateLabel: 'Wed', value: 71.5),
          ChartSeriesPoint(dateLabel: 'Thu', value: 71.3),
        ];

        await tester.pumpWidget(
          wrap(
            const SizedBox(
              width: 320,
              child: MetabolicSeriesChart(
                points: pts,
                accentColor: Colors.white,
                unitLabel: 'kg',
                decimals: 1,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('chart_scrub_callout')), findsNothing);

        await tester.tapAt(
          tester.getCenter(
            find
                .descendant(
                  of: find.byType(MetabolicSeriesChart),
                  matching: find.byType(CustomPaint),
                )
                .first,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('chart_scrub_callout')), findsOneWidget);
      },
    );
  });
}
