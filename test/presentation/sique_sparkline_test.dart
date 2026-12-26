import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/widgets/charts/sique_sparkline.dart';

void main() {
  Widget wrap(Widget child, {bool disableAnimations = false}) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(
          body: Center(child: SizedBox(width: 160, child: child)),
        ),
      ),
    );
  }

  testWidgets('SiqueSparkline handles empty, single, and multi-point series', (
    tester,
  ) async {
    for (final series in <List<double>>[
      [],
      [74.2],
      [75.0, 74.8, 74.5, 74.2],
    ]) {
      await tester.pumpWidget(
        wrap(
          SiqueSparkline(
            values: series,
            color: const Color(0xFF0E5138),
            semanticLabel: 'Trend sparkline',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SiqueSparkline), findsOneWidget);
      expect(find.bySemanticsLabel('Trend sparkline'), findsOneWidget);
    }
  });

  testWidgets('SiqueSparkline respects disableAnimations', (tester) async {
    await tester.pumpWidget(
      wrap(
        const SiqueSparkline(
          values: [2300, 2320, 2350],
          color: Color(0xFF34D399),
          showAreaFill: true,
        ),
        disableAnimations: true,
      ),
    );
    await tester.pump();
    expect(find.byType(SiqueSparkline), findsOneWidget);
  });
}
