import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/charts/metabolic_series_chart.dart';

void main() {
  const samplePoints = [
    ChartSeriesPoint(dateLabel: 'Mon', value: 72.0),
    ChartSeriesPoint(dateLabel: 'Tue', value: 71.8),
    ChartSeriesPoint(dateLabel: 'Wed', value: 71.5),
    ChartSeriesPoint(dateLabel: 'Thu', value: 71.3),
  ];

  Widget wrapChart({bool disableAnimations = false}) {
    return MaterialApp(
      theme: AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          disableAnimations: disableAnimations,
        ),
        child: const Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: MetabolicSeriesChart(
                points: samplePoints,
                accentColor: AppTheme.activeBlue,
                unitLabel: 'kg',
                decimals: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Finder chartPaintFinder() => find.descendant(
    of: find.byType(MetabolicSeriesChart),
    matching: find.byType(CustomPaint),
  );

  Positioned calloutPositioned(WidgetTester tester) {
    return tester.widget<Positioned>(
      find.ancestor(
        of: find.byKey(const Key('chart_scrub_callout')),
        matching: find.byType(Positioned),
      ),
    );
  }

  group('MetabolicSeriesChart smooth scrub interpolation', () {
    testWidgets(
      'initial tap snaps immediately at 0ms latency and shows pinned readout + clear pill',
      (tester) async {
        await tester.pumpWidget(wrapChart());
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('chart_scrub_callout')), findsNothing);
        expect(
          find.byKey(const Key('metabolic_chart_scrub_clear')),
          findsNothing,
        );

        final rect = tester.getRect(chartPaintFinder());
        // Tap near the right end (index 3: Thu, 71.3 kg) without settling.
        await tester.tapAt(Offset(rect.right - 5, rect.center.dy));
        await tester.pump();

        expect(find.byKey(const Key('chart_scrub_callout')), findsOneWidget);
        expect(find.text('71.3 kg'), findsOneWidget);
        expect(find.text('Thu: 71.3 kg'), findsOneWidget);
        expect(
          find.byKey(const Key('metabolic_chart_scrub_clear')),
          findsOneWidget,
        );

        // Immediately positioned at clamped right target (300 - 108 = 192.0).
        expect(calloutPositioned(tester).left, closeTo(192.0, 0.01));
      },
    );

    testWidgets(
      'tapping a second point smoothly interpolates at 40ms and settles after 120ms',
      (tester) async {
        await tester.pumpWidget(wrapChart());
        await tester.pumpAndSettle();

        final rect = tester.getRect(chartPaintFinder());

        // First tap at index 0 (Mon, 72.0 kg) -> snaps immediately to left 0.0.
        await tester.tapAt(Offset(rect.left + 5, rect.center.dy));
        await tester.pump();
        expect(calloutPositioned(tester).left, closeTo(0.0, 0.01));
        expect(find.text('Mon: 72.0 kg'), findsOneWidget);

        // Second tap at index 2 (Wed, 71.5 kg, ratio 2/3 -> left 146.0) -> starts 120ms interpolation.
        await tester.tapAt(Offset(rect.left + 200, rect.center.dy));
        await tester.pump();
        expect(find.text('Wed: 71.5 kg'), findsOneWidget);
        expect(calloutPositioned(tester).left, closeTo(0.0, 0.01));

        // At 40ms, callout is mid-flight strictly between 0.0 and 146.0.
        await tester.pump(const Duration(milliseconds: 40));
        final midLeft = calloutPositioned(tester).left!;
        expect(midLeft, greaterThan(0.0));
        expect(midLeft, lessThan(146.0));

        // After remaining 80ms (120ms total), callout settles at 146.0.
        await tester.pump(const Duration(milliseconds: 80));
        expect(calloutPositioned(tester).left, closeTo(146.0, 0.01));
      },
    );

    testWidgets(
      'horizontal drag smoothly interpolates callout across points and settles',
      (tester) async {
        await tester.pumpWidget(wrapChart());
        await tester.pumpAndSettle();

        final rect = tester.getRect(chartPaintFinder());
        final gesture = await tester.startGesture(
          Offset(rect.left + 5, rect.center.dy),
        );
        // Move past touch slop (18px) then deliver an update within index 0.
        await gesture.moveBy(const Offset(20, 0));
        await gesture.moveBy(const Offset(5, 0));
        await tester.pump();
        expect(find.text('Mon: 72.0 kg'), findsOneWidget);
        expect(calloutPositioned(tester).left, closeTo(0.0, 0.01));

        // Drag to index 2 (Wed, ratio 2/3 -> target left 146.0).
        await gesture.moveTo(Offset(rect.left + 200, rect.center.dy));
        await tester.pump();
        expect(find.text('Wed: 71.5 kg'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 40));
        final midLeft = calloutPositioned(tester).left!;
        expect(midLeft, greaterThan(0.0));
        expect(midLeft, lessThan(146.0));

        await gesture.up();
        await tester.pump(const Duration(milliseconds: 80));
        expect(calloutPositioned(tester).left, closeTo(146.0, 0.01));
      },
    );

    testWidgets(
      'clearing scrub resets state cleanly and next tap snaps immediately',
      (tester) async {
        await tester.pumpWidget(wrapChart());
        await tester.pumpAndSettle();

        final rect = tester.getRect(chartPaintFinder());

        // Tap point 0, then tap point 3 and clear mid-animation.
        await tester.tapAt(Offset(rect.left + 5, rect.center.dy));
        await tester.pump();
        await tester.tapAt(Offset(rect.right - 5, rect.center.dy));
        await tester.pump(const Duration(milliseconds: 40));

        final clearChip = find.byKey(const Key('metabolic_chart_scrub_clear'));
        expect(clearChip, findsOneWidget);
        await tester.tap(clearChip);
        await tester.pump();

        expect(find.byKey(const Key('chart_scrub_callout')), findsNothing);
        expect(clearChip, findsNothing);
        expect(find.text('Mon — Thu'), findsOneWidget);

        // Subsequent initial tap at right edge must snap immediately (0ms).
        await tester.tapAt(Offset(rect.right - 5, rect.center.dy));
        await tester.pump();
        expect(find.byKey(const Key('chart_scrub_callout')), findsOneWidget);
        expect(calloutPositioned(tester).left, closeTo(192.0, 0.01));
      },
    );

    testWidgets(
      'disableAnimations: true snaps instantaneously on second tap with zero lag',
      (tester) async {
        await tester.pumpWidget(wrapChart(disableAnimations: true));
        await tester.pumpAndSettle();

        final rect = tester.getRect(chartPaintFinder());

        await tester.tapAt(Offset(rect.left + 5, rect.center.dy));
        await tester.pump();
        expect(calloutPositioned(tester).left, closeTo(0.0, 0.01));

        // Second tap must jump directly to target 192.0 on the very first frame.
        await tester.tapAt(Offset(rect.right - 5, rect.center.dy));
        await tester.pump();
        expect(find.text('Thu: 71.3 kg'), findsOneWidget);
        expect(calloutPositioned(tester).left, closeTo(192.0, 0.01));
      },
    );
  });
}
