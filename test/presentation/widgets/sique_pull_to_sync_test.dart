import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_pull_to_sync.dart';

void main() {
  setUp(() {
    AppHaptics.testHook = null;
  });

  tearDown(() {
    AppHaptics.testHook = null;
  });

  Widget buildHarness({
    required Future<void> Function() onRefresh,
    ScrollPhysics physics = const AlwaysScrollableScrollPhysics(
      parent: ClampingScrollPhysics(),
    ),
    double triggerDistance = 72.0,
    bool disableAnimations = false,
    bool includeHorizontalList = false,
  }) {
    return MaterialApp(
      theme: AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(
          body: SiquePullToSync(
            triggerDistance: triggerDistance,
            onRefresh: onRefresh,
            child: ListView(
              key: const Key('vertical_list'),
              physics: physics,
              children: [
                if (includeHorizontalList)
                  SizedBox(
                    height: 120,
                    child: ListView(
                      key: const Key('horizontal_list'),
                      scrollDirection: Axis.horizontal,
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: ClampingScrollPhysics(),
                      ),
                      children: const [
                        SizedBox(width: 240, child: Center(child: Text('H1'))),
                        SizedBox(width: 240, child: Center(child: Text('H2'))),
                      ],
                    ),
                  ),
                const SizedBox(height: 900, child: Text('Content')),
              ],
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('dragging below triggerDistance does NOT call onRefresh', (
    tester,
  ) async {
    final haptics = <String>[];
    AppHaptics.testHook = haptics.add;

    int refreshCount = 0;
    await tester.pumpWidget(
      buildHarness(
        triggerDistance: 72.0,
        onRefresh: () async => refreshCount++,
      ),
    );
    await tester.pumpAndSettle();

    // Drag down by less than triggerDistance (50 < 72).
    await tester.drag(
      find.byKey(const Key('vertical_list')),
      const Offset(0, 50),
    );
    await tester.pumpAndSettle();

    expect(refreshCount, 0);
    expect(haptics, isNot(contains('thresholdSnap')));
  });

  testWidgets(
    'dragging past triggerDistance calls onRefresh once and collapses on completion (clamping)',
    (tester) async {
      final haptics = <String>[];
      AppHaptics.testHook = haptics.add;

      int refreshCount = 0;
      final completer = Completer<void>();

      await tester.pumpWidget(
        buildHarness(
          triggerDistance: 72.0,
          physics: const AlwaysScrollableScrollPhysics(
            parent: ClampingScrollPhysics(),
          ),
          onRefresh: () {
            refreshCount++;
            return completer.future;
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(
        find.byKey(const Key('vertical_list')),
        const Offset(0, 120),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(refreshCount, 1);
      expect(haptics.where((h) => h == 'thresholdSnap').length, 1);

      // Capsule is visible while refreshing.
      final opacityWhileRefreshing = tester
          .widget<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .opacity;
      expect(opacityWhileRefreshing, 1.0);

      // Complete refresh and verify clean collapse.
      completer.complete();
      await tester.pumpAndSettle();

      final opacityAfter = tester
          .widget<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .opacity;
      expect(opacityAfter, 0.0);
    },
  );

  testWidgets(
    'dragging past triggerDistance calls onRefresh once with BouncingScrollPhysics',
    (tester) async {
      final haptics = <String>[];
      AppHaptics.testHook = haptics.add;

      int refreshCount = 0;
      final completer = Completer<void>();

      await tester.pumpWidget(
        buildHarness(
          triggerDistance: 72.0,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          onRefresh: () {
            refreshCount++;
            return completer.future;
          },
        ),
      );
      await tester.pumpAndSettle();

      // Bouncing physics applies resistance (~0.5), so drag generously past trigger.
      await tester.drag(
        find.byKey(const Key('vertical_list')),
        const Offset(0, 220),
      );
      // Let the ballistic bounce-back finish so ScrollEndNotification fires.
      await tester.pump(const Duration(milliseconds: 50));
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(refreshCount, 1);
      expect(haptics.where((h) => h == 'thresholdSnap').length, 1);

      completer.complete();
      await tester.pumpAndSettle();

      final opacityAfter = tester
          .widget<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .opacity;
      expect(opacityAfter, 0.0);
    },
  );

  testWidgets('horizontal scroll overscroll does NOT trigger onRefresh', (
    tester,
  ) async {
    int refreshCount = 0;
    await tester.pumpWidget(
      buildHarness(
        triggerDistance: 72.0,
        includeHorizontalList: true,
        onRefresh: () async => refreshCount++,
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const Key('horizontal_list')),
      const Offset(200, 0),
    );
    await tester.pumpAndSettle();

    expect(refreshCount, 0);
  });

  testWidgets(
    'disableAnimations: true triggers cleanly and settles without stalling pumpAndSettle',
    (tester) async {
      int refreshCount = 0;
      final completer = Completer<void>();

      await tester.pumpWidget(
        buildHarness(
          triggerDistance: 72.0,
          disableAnimations: true,
          onRefresh: () {
            refreshCount++;
            return completer.future;
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(
        find.byKey(const Key('vertical_list')),
        const Offset(0, 120),
      );
      // Must NOT stall even while onRefresh future is still pending!
      await tester.pumpAndSettle();

      expect(refreshCount, 1);
      final opacityWhileRefreshing = tester
          .widget<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .opacity;
      expect(opacityWhileRefreshing, 1.0);

      completer.complete();
      await tester.pumpAndSettle();

      final opacityAfter = tester
          .widget<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .opacity;
      expect(opacityAfter, 0.0);
    },
  );

  testWidgets(
    'disposing while onRefresh is pending completes with zero error',
    (tester) async {
      final completer = Completer<void>();

      await tester.pumpWidget(
        buildHarness(triggerDistance: 72.0, onRefresh: () => completer.future),
      );
      await tester.pumpAndSettle();

      await tester.drag(
        find.byKey(const Key('vertical_list')),
        const Offset(0, 120),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Dispose the widget while onRefresh() is still awaiting.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      completer.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ballistic OverscrollNotification with null dragDetails does NOT trigger pull or onRefresh',
    (tester) async {
      final haptics = <String>[];
      AppHaptics.testHook = haptics.add;

      int refreshCount = 0;
      await tester.pumpWidget(
        buildHarness(
          triggerDistance: 72.0,
          onRefresh: () async => refreshCount++,
        ),
      );
      await tester.pumpAndSettle();

      final listContext = tester.element(
        find.byKey(const Key('vertical_list')),
      );
      final metrics = FixedScrollMetrics(
        minScrollExtent: 0.0,
        maxScrollExtent: 400.0,
        pixels: 0.0,
        viewportDimension: 600.0,
        axisDirection: AxisDirection.down,
        devicePixelRatio: 1.0,
      );

      OverscrollNotification(
        metrics: metrics,
        context: listContext,
        overscroll: -120.0,
        velocity: -1200.0,
      ).dispatch(listContext);
      ScrollEndNotification(
        metrics: metrics,
        context: listContext,
      ).dispatch(listContext);
      await tester.pumpAndSettle();

      expect(refreshCount, 0);
      expect(haptics, isNot(contains('thresholdSnap')));
      final opacity = tester
          .widget<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .opacity;
      expect(opacity, 0.0);
    },
  );
}
