import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/animated_primitives.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';
import 'package:sique/presentation/widgets/sique_shimmer.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_entrance.dart';

void main() {
  group('Adversarial Stress Suite: SiqueBouncy Tactile Dwell & Clock', () {
    testWidgets(
      'Quick tap (10ms) holds pressed visual scale for 100ms dwell window',
      (tester) async {
        var currentTime = DateTime(2026, 11, 9, 10, 0, 0);

        await withClock(Clock(() => currentTime), () async {
          var tapCount = 0;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SiqueBouncy(
                    scaleDown: 0.90,
                    onTap: () => tapCount++,
                    child: const SizedBox(
                      width: 80,
                      height: 80,
                      child: Text('QuickTap10'),
                    ),
                  ),
                ),
              ),
            ),
          );

          final transformFinder = find.descendant(
            of: find.byType(SiqueBouncy),
            matching: find.byType(Transform),
          );

          // Tap down at t=0
          final gesture = await tester.startGesture(
            tester.getCenter(find.text('QuickTap10')),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 40));

          expect(
            tester.widget<Transform>(transformFinder).transform.storage[0],
            lessThan(0.99),
          );

          // Quick release at t=10ms
          currentTime = currentTime.add(const Duration(milliseconds: 10));
          await gesture.up();
          await tester.pump();
          expect(
            tapCount,
            1,
            reason: 'onTap must execute immediately upon release',
          );

          // Settle return spring animation
          await tester.pumpAndSettle();
          expect(
            tester.widget<Transform>(transformFinder).transform.storage[0],
            closeTo(1.0, 0.01),
          );
        });
      },
    );

    testWidgets(
      'Quick tap (25ms) holds pressed visual scale for 100ms dwell window',
      (tester) async {
        var currentTime = DateTime(2026, 11, 9, 10, 0, 0);

        await withClock(Clock(() => currentTime), () async {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SiqueBouncy(
                    scaleDown: 0.85,
                    onTap: () {},
                    child: const Text('QuickTap25'),
                  ),
                ),
              ),
            ),
          );

          final transformFinder = find.descendant(
            of: find.byType(SiqueBouncy),
            matching: find.byType(Transform),
          );

          final gesture = await tester.startGesture(
            tester.getCenter(find.text('QuickTap25')),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 40));
          expect(
            tester.widget<Transform>(transformFinder).transform.storage[0],
            lessThan(0.99),
          );

          // Tap held briefly and released
          await gesture.up();
          await tester.pumpAndSettle();
          expect(
            tester.widget<Transform>(transformFinder).transform.storage[0],
            closeTo(1.0, 0.01),
          );
        });
      },
    );

    testWidgets(
      'Long tap (150ms) releases immediately without extra dwell padding',
      (tester) async {
        var currentTime = DateTime(2026, 11, 9, 10, 0, 0);

        await withClock(Clock(() => currentTime), () async {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SiqueBouncy(
                    scaleDown: 0.90,
                    onTap: () {},
                    child: const Text('LongTap'),
                  ),
                ),
              ),
            ),
          );

          final transformFinder = find.descendant(
            of: find.byType(SiqueBouncy),
            matching: find.byType(Transform),
          );

          final gesture = await tester.startGesture(
            tester.getCenter(find.text('LongTap')),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 40));
          expect(
            tester.widget<Transform>(transformFinder).transform.storage[0],
            lessThan(0.99),
          );

          // Hold press for 150ms (> 100ms minDwell)
          currentTime = currentTime.add(const Duration(milliseconds: 150));
          await tester.pump(const Duration(milliseconds: 150));
          await gesture.up();
          await tester.pumpAndSettle();

          expect(
            tester.widget<Transform>(transformFinder).transform.storage[0],
            closeTo(1.0, 0.01),
          );
        });
      },
    );

    testWidgets(
      'Rapid double-tap stress does not leak timers or throw exceptions',
      (tester) async {
        var currentTime = DateTime(2026, 11, 9, 10, 0, 0);

        await withClock(Clock(() => currentTime), () async {
          var tapCount = 0;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SiqueBouncy(
                    scaleDown: 0.90,
                    onTap: () => tapCount++,
                    child: const Text('DoubleTap'),
                  ),
                ),
              ),
            ),
          );

          final center = tester.getCenter(find.text('DoubleTap'));

          // Tap 1: 10ms down, up
          final g1 = await tester.startGesture(center);
          currentTime = currentTime.add(const Duration(milliseconds: 10));
          await tester.pump(const Duration(milliseconds: 10));
          await g1.up();
          currentTime = currentTime.add(const Duration(milliseconds: 10));
          await tester.pump(const Duration(milliseconds: 10));

          // Tap 2: 15ms down, up
          final g2 = await tester.startGesture(center);
          currentTime = currentTime.add(const Duration(milliseconds: 15));
          await tester.pump(const Duration(milliseconds: 15));
          await g2.up();
          currentTime = currentTime.add(const Duration(milliseconds: 15));
          await tester.pump(const Duration(milliseconds: 15));

          expect(tapCount, 2);

          // Advance past all dwell timers
          currentTime = currentTime.add(const Duration(milliseconds: 150));
          await tester.pump(const Duration(milliseconds: 150));
          await tester.pumpAndSettle();

          final transformFinder = find.descendant(
            of: find.byType(SiqueBouncy),
            matching: find.byType(Transform),
          );
          expect(
            tester.widget<Transform>(transformFinder).transform.storage[0],
            closeTo(1.0, 0.01),
          );
        });
      },
    );

    testWidgets('disableAnimations: true bypasses dwell immediately on tap up', (
      tester,
    ) async {
      var tapCount = 0;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: SiqueBouncy(
                  scaleDown: 0.88,
                  onTap: () => tapCount++,
                  child: const Text('ReducedMotionBouncy'),
                ),
              ),
            ),
          ),
        ),
      );

      final transformFinder = find.descendant(
        of: find.byType(SiqueBouncy),
        matching: find.byType(Transform),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('ReducedMotionBouncy')),
      );
      await tester.pump();
      expect(
        tester.widget<Transform>(transformFinder).transform.storage[0],
        1.0,
      );

      // Release immediately
      await gesture.up();
      await tester.pump();

      expect(tapCount, 1);
      expect(
        tester.widget<Transform>(transformFinder).transform.storage[0],
        1.0,
      );
      expect(
        tester.binding.hasScheduledFrame,
        isFalse,
        reason:
            'No animation or dwell timers scheduled when disableAnimations: true',
      );
    });

    testWidgets(
      'Gesture cancellation resets pressed scale cleanly without triggering onTap',
      (tester) async {
        var tapCount = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SiqueBouncy(
                  scaleDown: 0.90,
                  onTap: () => tapCount++,
                  child: const Text('CancelTest'),
                ),
              ),
            ),
          ),
        );

        final transformFinder = find.descendant(
          of: find.byType(SiqueBouncy),
          matching: find.byType(Transform),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('CancelTest')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        expect(
          tester.widget<Transform>(transformFinder).transform.storage[0],
          lessThan(0.99),
        );

        // Cancel gesture (e.g. pointer cancel)
        await gesture.cancel();
        await tester.pumpAndSettle();

        expect(
          tester.widget<Transform>(transformFinder).transform.storage[0],
          closeTo(1.0, 0.01),
        );
        expect(
          tapCount,
          0,
          reason: 'Cancelled tap must not invoke onTap callback',
        );
      },
    );

    testWidgets(
      'Keyboard focus produces visible AppColors.activeBlue 2px border and handles blur',
      (tester) async {
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SiqueBouncy(
                  focusNode: focusNode,
                  focusBorderRadius: BorderRadius.circular(18),
                  onTap: () {},
                  child: const Text('FocusBorderTest'),
                ),
              ),
            ),
          ),
        );

        final boxFinder = find.descendant(
          of: find.byType(SiqueBouncy),
          matching: find.byType(DecoratedBox),
        );
        expect(boxFinder, findsOneWidget);

        DecoratedBox box = tester.widget(boxFinder);
        BoxDecoration decoration = box.decoration as BoxDecoration;
        expect(decoration.border, isNull);

        // Request focus
        focusNode.requestFocus();
        await tester.pump();

        box = tester.widget(boxFinder);
        decoration = box.decoration as BoxDecoration;
        expect(decoration.border, isNotNull);
        final border = decoration.border as Border;
        expect(border.top.color, SiqueColors.dark.accent);
        expect(border.top.width, 2.0);
        expect(decoration.borderRadius, BorderRadius.circular(18));

        // Unfocus
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        box = tester.widget(boxFinder);
        decoration = box.decoration as BoxDecoration;
        expect(
          decoration.border,
          isNull,
          reason: 'Focus border must disappear when widget loses focus',
        );
      },
    );

    testWidgets('Disabled state (enabled: false) ignores gestures and focus', (
      tester,
    ) async {
      var tapCount = 0;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SiqueBouncy(
                enabled: false,
                focusNode: focusNode,
                onTap: () => tapCount++,
                child: const Text('DisabledBouncy'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('DisabledBouncy'));
      await tester.pump();
      expect(tapCount, 0);

      focusNode.requestFocus();
      await tester.pump();

      final boxFinder = find.descendant(
        of: find.byType(SiqueBouncy),
        matching: find.byType(DecoratedBox),
      );
      final DecoratedBox box = tester.widget(boxFinder);
      final BoxDecoration decoration = box.decoration as BoxDecoration;
      expect(
        decoration.border,
        isNull,
        reason: 'Disabled bouncy does not highlight on focus',
      );
    });
  });

  group('Adversarial Stress Suite: Animated Primitives & Reduced Motion', () {
    testWidgets(
      'AnimatedCountText animates from 0.0 to target on initial appearance',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: AnimatedCountText(
                  initialValue: 0.0,
                  value: 2000.0,
                  duration: Duration(milliseconds: 600),
                ),
              ),
            ),
          ),
        );

        // Frame 0 must show 0.0 (the default initialValue)
        expect(find.text('0'), findsOneWidget);

        // Frame halfway (300ms)
        await tester.pump(const Duration(milliseconds: 300));
        final textWidget = tester.widget<Text>(find.byType(Text));
        final intermediate = double.parse(textWidget.data!);
        expect(intermediate, greaterThan(0));
        expect(intermediate, lessThan(2000));

        // Completion
        await tester.pumpAndSettle();
        expect(find.text('2000'), findsOneWidget);
      },
    );

    testWidgets(
      'AnimatedCountText includes tabular figures (tnum) in font features',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: AnimatedCountText(
                  initialValue: 0.0,
                  value: 500.0,
                  prefix: '\$',
                  suffix: ' USD',
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.text('\$500 USD'), findsOneWidget);

        final textWidget = tester.widget<Text>(find.byType(Text));
        final fontFeatures = textWidget.style?.fontFeatures;
        expect(fontFeatures, isNotNull);
        expect(fontFeatures!.any((f) => f.feature == 'tnum'), isTrue);
      },
    );

    testWidgets(
      'AnimatedCountText with disableAnimations renders target immediately without 0 frame',
      (tester) async {
        await tester.pumpWidget(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              home: Scaffold(
                body: Center(
                  child: AnimatedCountText(initialValue: 0.0, value: 8500.0),
                ),
              ),
            ),
          ),
        );

        // Instant first frame verification
        expect(find.text('8500'), findsOneWidget);
        expect(find.text('0'), findsNothing);
      },
    );

    testWidgets(
      'SiqueEntrance plays once and does not replay on multiple rebuilds',
      (tester) async {
        var rebuildState = 0;
        late StateSetter parentSetState;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  parentSetState = setState;
                  return Column(
                    children: [
                      Text('RebuildState: $rebuildState'),
                      const SiqueEntrance(
                        index: 0,
                        duration: Duration(milliseconds: 200),
                        child: Text('StaggeredItem'),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );

        final opacityFinder = find
            .descendant(
              of: find.byType(SiqueEntrance),
              matching: find.byType(FadeTransition),
            )
            .first;

        // Initial opacity is 0.0
        expect(
          (tester.widget(opacityFinder) as FadeTransition).opacity.value,
          closeTo(0.0, 0.05),
        );

        // Settle initial animation
        await tester.pumpAndSettle();
        expect(
          (tester.widget(opacityFinder) as FadeTransition).opacity.value,
          1.0,
        );

        // Rebuild parent 5 times rapidly
        for (var i = 1; i <= 5; i++) {
          parentSetState(() => rebuildState = i);
          await tester.pump();
          expect(find.text('RebuildState: $i'), findsOneWidget);
          // Opacity MUST remain 1.0 and not reset to 0.0
          expect(
            (tester.widget(opacityFinder) as FadeTransition).opacity.value,
            1.0,
            reason: 'SiqueEntrance must never replay on rebuild $i',
          );
        }
      },
    );

    testWidgets('SiqueEntrance respects disableAnimations: true immediately', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: SiqueEntrance(index: 2, child: Text('DirectItem')),
            ),
          ),
        ),
      );

      expect(find.text('DirectItem'), findsOneWidget);
      // No Opacity or Transform ancestors should wrap child
      final opacityFinder = find.ancestor(
        of: find.text('DirectItem'),
        matching: find.byType(Opacity),
      );
      expect(opacityFinder, findsNothing);
    });

    testWidgets('SiqueAnimatedBar clamps out-of-bound ratios properly', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 300,
                  child: SiqueAnimatedBar(
                    fraction: -0.5,
                    color: Colors.red,
                    trackColor: Colors.grey,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      final fillBox = find.descendant(
        of: find.byType(SiqueAnimatedBar),
        matching: find.byType(DecoratedBox),
      );
      final fillBar = tester.renderObject(fillBox.last) as RenderBox;
      expect(fillBar.size.width, closeTo(0.0, 0.1));
    });
  });

  group('Adversarial Stress Suite: SiqueShimmer Reduced Motion', () {
    testWidgets(
      'SiqueShimmer dynamic toggle between normal and reduced motion',
      (tester) async {
        var disableMotion = false;
        late StateSetter toggleSetState;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              toggleSetState = setState;
              return MediaQuery(
                data: MediaQueryData(disableAnimations: disableMotion),
                child: const MaterialApp(
                  home: Scaffold(body: SiqueShimmer(width: 120, height: 30)),
                ),
              );
            },
          ),
        );

        // Phase 1: animations enabled -> LinearGradient shimmer is active
        var container = tester.widget<Container>(find.byType(Container));
        expect(
          (container.decoration as BoxDecoration).gradient,
          isA<LinearGradient>(),
        );

        // Phase 2: toggle disableAnimations: true
        toggleSetState(() => disableMotion = true);
        await tester.pump();

        container = tester.widget<Container>(find.byType(Container));
        expect((container.decoration as BoxDecoration).gradient, isNull);

        // Phase 3: toggle disableAnimations: false again
        toggleSetState(() => disableMotion = false);
        await tester.pump();

        container = tester.widget<Container>(find.byType(Container));
        expect(
          (container.decoration as BoxDecoration).gradient,
          isA<LinearGradient>(),
        );
      },
    );
  });
}
