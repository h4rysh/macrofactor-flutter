import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_weight_ruler.dart';

void main() {
  setUp(() {
    AppHaptics.testHook = null;
    AppHaptics.resetDetentThrottleForTest();
  });

  tearDown(() {
    AppHaptics.testHook = null;
  });

  Widget buildHarness({
    required double value,
    double minValue = 20.0,
    double maxValue = 350.0,
    String unitLabel = 'kg',
    required ValueChanged<double> onChanged,
    double tickSpacing = 12.0,
    bool disableAnimations = false,
  }) {
    return MaterialApp(
      theme: AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: SiqueWeightRuler(
                value: value,
                minValue: minValue,
                maxValue: maxValue,
                unitLabel: unitLabel,
                tickSpacing: tickSpacing,
                onChanged: onChanged,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets(
    'dragging the ruler updates value via onChanged and emits haptics',
    (tester) async {
      final haptics = <String>[];
      AppHaptics.testHook = haptics.add;

      final emitted = <double>[];
      double current = 70.0;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return buildHarness(
              value: current,
              onChanged: (val) {
                emitted.add(val);
                setState(() => current = val);
              },
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      // Drag left to increase weight (+5 tenths = +0.5 kg).
      await tester.drag(find.byType(SiqueWeightRuler), const Offset(-60, 0));
      await tester.pumpAndSettle();

      expect(emitted, isNotEmpty);
      expect(current, greaterThan(70.0));
      expect(haptics, isNotEmpty);
    },
  );

  testWidgets('external value update syncs scroll without feedback loop', (
    tester,
  ) async {
    int callbackCount = 0;
    double current = 70.0;
    late StateSetter outerSetState;

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          outerSetState = setState;
          return buildHarness(
            value: current,
            onChanged: (_) => callbackCount++,
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    outerSetState(() => current = 75.4);
    await tester.pumpAndSettle();

    expect(callbackCount, 0);

    final scrollable = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    // (75.4 - 20.0) * 10 * 12.0 = 6648.0
    expect(scrollable.controller!.offset, closeTo(6648.0, 0.01));
  });

  testWidgets('values clamp cleanly at minValue and maxValue for kg and lbs', (
    tester,
  ) async {
    double kgVal = 20.0;
    await tester.pumpWidget(
      buildHarness(
        value: 10.0,
        minValue: 20.0,
        maxValue: 350.0,
        unitLabel: 'kg',
        onChanged: (v) => kgVal = v,
      ),
    );
    await tester.pumpAndSettle();

    var scrollable = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    expect(scrollable.controller!.offset, closeTo(0.0, 0.01));
    expect(kgVal, 20.0);

    // Drag right past min should clamp cleanly at 20.0.
    await tester.drag(find.byType(SiqueWeightRuler), const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(scrollable.controller!.offset, closeTo(0.0, 0.01));
    expect(kgVal, 20.0);

    // Now verify lbs upper clamp.
    double lbsVal = 771.6;
    await tester.pumpWidget(
      buildHarness(
        value: 999.0,
        minValue: 44.1,
        maxValue: 771.6,
        unitLabel: 'lb',
        onChanged: (v) => lbsVal = v,
      ),
    );
    await tester.pumpAndSettle();

    scrollable = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    // (771.6 - 44.1) * 10 * 12.0 = 87300.0
    expect(scrollable.controller!.offset, closeTo(87300.0, 0.01));
    expect(lbsVal, 771.6);

    // Drag left past max should clamp cleanly at 771.6.
    await tester.drag(find.byType(SiqueWeightRuler), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(scrollable.controller!.offset, closeTo(87300.0, 0.01));
    expect(lbsVal, 771.6);
  });

  testWidgets('semantics onIncrease and onDecrease step by 0.1', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      final emitted = <double>[];
      double current = 70.0;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return buildHarness(
              value: current,
              onChanged: (val) {
                emitted.add(val);
                setState(() => current = val);
              },
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      final node = tester.getSemantics(find.byType(SiqueWeightRuler));
      final data = node.getSemanticsData();
      expect(data.flagsCollection.isSlider, isTrue);
      expect(data.value, '70.0 kg');
      expect(data.increasedValue, '70.1 kg');
      expect(data.decreasedValue, '69.9 kg');

      final semanticsOwner = node.owner!;
      semanticsOwner.performAction(node.id, SemanticsAction.increase);
      await tester.pumpAndSettle();
      expect(current, closeTo(70.1, 0.001));

      semanticsOwner.performAction(node.id, SemanticsAction.decrease);
      await tester.pumpAndSettle();
      expect(current, closeTo(70.0, 0.001));

      expect(emitted, [70.1, 70.0]);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('disableAnimations snaps instantaneously with zero errors', (
    tester,
  ) async {
    double current = 70.0;

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          return buildHarness(
            value: current,
            disableAnimations: true,
            onChanged: (val) => setState(() => current = val),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    // Drag a fractional pixel distance (between ticks) to trigger snap.
    await tester.drag(find.byType(SiqueWeightRuler), const Offset(-19, 0));
    await tester.pump();

    final scrollable = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    final remainder = scrollable.controller!.offset % 12.0;
    expect(remainder == 0 || (12.0 - remainder).abs() < 0.01, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'overlapping rapid onIncrease taps settle cleanly at final target value',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        double current = 70.0;
        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              return buildHarness(
                value: current,
                onChanged: (val) => setState(() => current = val),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        final node = tester.getSemantics(find.byType(SiqueWeightRuler));
        final semanticsOwner = node.owner!;

        // Fire 3 rapid overlapping increase actions before animations settle.
        semanticsOwner.performAction(node.id, SemanticsAction.increase);
        await tester.pump(const Duration(milliseconds: 20));
        semanticsOwner.performAction(node.id, SemanticsAction.increase);
        await tester.pump(const Duration(milliseconds: 20));
        semanticsOwner.performAction(node.id, SemanticsAction.increase);
        await tester.pumpAndSettle();

        expect(current, closeTo(70.3, 0.001));
        final scrollable = tester.widget<SingleChildScrollView>(
          find.byType(SingleChildScrollView),
        );
        // (70.3 - 20.0) * 10 * 12.0 = 6036.0
        expect(scrollable.controller!.offset, closeTo(6036.0, 0.01));
        expect(tester.takeException(), isNull);
      } finally {
        handle.dispose();
      }
    },
  );
}
