import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/macro_gauge_ring.dart';
import 'package:sique/presentation/widgets/sique_rolling_digits.dart';

void main() {
  const defaultTargets = MacroTarget(
    calories: 2200,
    proteinGrams: 160,
    carbsGrams: 220,
    fatGrams: 70,
  );

  const defaultConsumed = NutritionalValues(
    calories: 780,
    protein: 60,
    carbs: 85,
    fat: 22,
    fiber: 10,
  );

  Widget wrap(
    Widget child, {
    bool disableAnimations = false,
    ThemeData? theme,
  }) {
    return MaterialApp(
      theme: theme ?? AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  tearDown(() {
    AppHaptics.testHook = null;
  });

  group('MacroGaugeRing interactive tap-to-toggle & specular sheen', () {
    testWidgets(
      'tapping center readout toggles Remaining <-> Consumed and suppresses outer card onTap',
      (tester) async {
        final haptics = <String>[];
        AppHaptics.testHook = haptics.add;
        var cardTaps = 0;

        await tester.pumpWidget(
          wrap(
            MacroGaugeRing(
              scopeKey: '2026-12-25',
              consumed: defaultConsumed,
              targets: defaultTargets,
              onTap: () => cardTaps++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1,420 left'), findsOneWidget);
        expect(find.text('780 consumed'), findsOneWidget);
        expect(find.byType(SiqueRollingDigits), findsOneWidget);

        await tester.tap(find.text('1,420 left'));
        await tester.pumpAndSettle();

        expect(find.text('780 kcal'), findsOneWidget);
        expect(find.text('1,420 left'), findsOneWidget);
        expect(find.byType(SiqueRollingDigits), findsOneWidget);
        expect(cardTaps, 0);
        expect(haptics, ['selection']);

        await tester.tap(find.text('780 kcal'));
        await tester.pumpAndSettle();

        expect(find.text('1,420 left'), findsOneWidget);
        expect(find.text('780 consumed'), findsOneWidget);
        expect(cardTaps, 0);
        expect(haptics, ['selection', 'selection']);
      },
    );

    testWidgets(
      'tapping center readout in over-budget state shows consumed kcal and X over secondary',
      (tester) async {
        const overConsumed = NutritionalValues(
          calories: 2500,
          protein: 180,
          carbs: 260,
          fat: 80,
          fiber: 20,
        );

        await tester.pumpWidget(
          wrap(
            const MacroGaugeRing(
              scopeKey: '2026-12-25',
              consumed: overConsumed,
              targets: defaultTargets,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('+300 over'), findsOneWidget);
        expect(find.text('2,500 consumed'), findsOneWidget);

        await tester.tap(find.text('+300 over'));
        await tester.pumpAndSettle();

        expect(find.text('2,500 kcal'), findsOneWidget);
        expect(find.text('300 over'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping outer card outside center readout invokes outer onTap without toggling',
      (tester) async {
        var cardTaps = 0;

        await tester.pumpWidget(
          wrap(
            MacroGaugeRing(
              scopeKey: '2026-12-25',
              consumed: defaultConsumed,
              targets: defaultTargets,
              onTap: () => cardTaps++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Protein'));
        await tester.pumpAndSettle();

        expect(cardTaps, 1);
        expect(find.text('1,420 left'), findsOneWidget);
        expect(find.text('780 consumed'), findsOneWidget);
      },
    );

    testWidgets(
      'toggle state persists across scopeKey date switches while mounted',
      (tester) async {
        await tester.pumpWidget(
          wrap(
            const MacroGaugeRing(
              scopeKey: '2026-12-25',
              consumed: defaultConsumed,
              targets: defaultTargets,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('1,420 left'));
        await tester.pumpAndSettle();
        expect(find.text('780 kcal'), findsOneWidget);

        await tester.pumpWidget(
          wrap(
            const MacroGaugeRing(
              scopeKey: '2026-12-26',
              consumed: NutritionalValues(
                calories: 1200,
                protein: 90,
                carbs: 130,
                fat: 35,
                fiber: 12,
              ),
              targets: defaultTargets,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1,200 kcal'), findsOneWidget);
        expect(find.text('1,000 left'), findsOneWidget);
      },
    );

    testWidgets(
      'disableAnimations: true switches readout instantaneously with zero errors',
      (tester) async {
        var cardTaps = 0;

        await tester.pumpWidget(
          wrap(
            disableAnimations: true,
            MacroGaugeRing(
              scopeKey: '2026-12-25',
              consumed: defaultConsumed,
              targets: defaultTargets,
              onTap: () => cardTaps++,
            ),
          ),
        );
        await tester.pump();

        expect(find.text('1,420 left'), findsOneWidget);

        await tester.tap(find.text('1,420 left'));
        await tester.pump();

        expect(find.text('780 kcal'), findsOneWidget);
        expect(find.text('1,420 left'), findsOneWidget);
        expect(cardTaps, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'exposes focusable button semantics with toggle hint while preserving Tooltip and card tap',
      (tester) async {
        final semantics = tester.ensureSemantics();
        var cardTaps = 0;

        await tester.pumpWidget(
          wrap(
            MacroGaugeRing(
              scopeKey: '2026-12-25',
              consumed: defaultConsumed,
              targets: defaultTargets,
              onTap: () => cardTaps++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Tooltip), findsOneWidget);

        final toggleFinder =
            find.bySemanticsLabel('Remaining: 1,420 left, 780 consumed');
        expect(toggleFinder, findsOneWidget);
        final data = tester.getSemantics(toggleFinder).getSemanticsData();
        expect(data.flagsCollection.isButton, isTrue);
        expect(data.flagsCollection.isFocused, isNot(Tristate.none));
        expect(
          data.hint,
          'Double tap to switch between remaining and consumed calories',
        );
        expect(data.hasAction(SemanticsAction.tap), isTrue);

        final cardFinder = find.bySemanticsLabel(
          RegExp(r'Daily Nutrition Gauge\. Consumed: 780 of 2200 kcal'),
        );
        expect(cardFinder, findsOneWidget);
        expect(
          tester
              .getSemantics(cardFinder)
              .getSemanticsData()
              .hasAction(SemanticsAction.tap),
          isTrue,
        );

        tester.semantics.tap(
          find.semantics.byLabel('Remaining: 1,420 left, 780 consumed'),
        );
        await tester.pumpAndSettle();

        expect(find.text('780 kcal'), findsOneWidget);
        expect(cardTaps, 0);
        expect(
          find.bySemanticsLabel('Consumed: 780 kcal, 1,420 left'),
          findsOneWidget,
        );

        semantics.dispose();
      },
    );

    testWidgets(
      'paints specular arc sheen mid-pulse across light and dark themes cleanly',
      (tester) async {
        for (final theme in [AppTheme.darkTheme, AppTheme.lightTheme]) {
          await tester.pumpWidget(
            wrap(
              theme: theme,
              const MacroGaugeRing(
                scopeKey: '2026-12-25',
                consumed: defaultConsumed,
                targets: defaultTargets,
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.pumpWidget(
            wrap(
              theme: theme,
              const MacroGaugeRing(
                scopeKey: '2026-12-25',
                consumed: NutritionalValues(
                  calories: 1400,
                  protein: 100,
                  carbs: 150,
                  fat: 45,
                  fiber: 15,
                ),
                targets: defaultTargets,
              ),
            ),
          );
          // Sample mid-flight during 420ms tipPulse when 0 < tipPulse < 1
          await tester.pump(const Duration(milliseconds: 120));
          await tester.pump(const Duration(milliseconds: 120));
          expect(tester.takeException(), isNull);

          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
