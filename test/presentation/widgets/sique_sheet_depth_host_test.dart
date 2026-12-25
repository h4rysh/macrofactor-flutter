import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_sheet_depth_host.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

void main() {
  Widget buildHarness({
    required SiqueSheetDepthController controller,
    required ThemeData theme,
    required WidgetBuilder bodyBuilder,
    bool disableAnimations = false,
  }) {
    return MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: SiqueSheetDepthScope(
        controller: controller,
        child: MaterialApp(
          theme: theme,
          home: SiqueSheetDepthHost(
            child: Scaffold(
              body: Builder(builder: bodyBuilder),
            ),
          ),
        ),
      ),
    );
  }

  group('SiqueSheetDepthHost & showSiqueSheet', () {
    testWidgets(
      'recesses underlying page on sheet open and restores on close',
      (tester) async {
        final controller = SiqueSheetDepthController();
        addTearDown(controller.dispose);

        // Dark mode verification
        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            theme: AppTheme.darkTheme,
            bodyBuilder: (context) => ElevatedButton(
              onPressed: () => showSiqueSheet<void>(
                context: context,
                builder: (_) => const SizedBox(
                  height: 200,
                  child: Center(child: Text('Sheet A')),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        );

        expect(controller.progress, 0.0);
        expect(find.byType(ClipRRect), findsNothing);

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(controller.progress, 1.0);
        expect(find.text('Sheet A'), findsOneWidget);

        // Verify scale transform (0.945)
        final transforms =
            tester.widgetList<Transform>(find.byType(Transform)).toList();
        final hasScale0945 = transforms.any((t) {
          final sx = t.transform.storage[0];
          final sy = t.transform.storage[5];
          return (sx - 0.945).abs() < 0.001 && (sy - 0.945).abs() < 0.001;
        });
        expect(hasScale0945, isTrue, reason: 'Expected scale transform 0.945');

        // Verify 10.0 vertical offset
        final hasOffset10 = transforms.any((t) {
          final ty = t.transform.getTranslation().y;
          return (ty - 10.0).abs() < 0.001;
        });
        expect(hasOffset10, isTrue, reason: 'Expected vertical offset 10.0');

        // Verify top BorderRadius.circular(24.0)
        final clipRRect = tester.widget<ClipRRect>(find.byType(ClipRRect));
        expect(
          clipRRect.borderRadius,
          const BorderRadius.vertical(top: Radius.circular(24.0)),
        );

        // Verify opaque dark backdrop ColoredBox(Colors.black) inside host
        final coloredBoxes = tester
            .widgetList<ColoredBox>(
              find.descendant(
                of: find.byType(SiqueSheetDepthHost),
                matching: find.byType(ColoredBox),
              ),
            )
            .toList();
        expect(
          coloredBoxes.any((b) => b.color == Colors.black),
          isTrue,
          reason: 'Expected opaque Colors.black backdrop in dark mode',
        );

        // Verify modal barrier accessibility labels match showModalBottomSheet
        final sheetRoute = ModalRoute.of(
          tester.element(find.text('Sheet A')),
        ) as ModalBottomSheetRoute<void>;
        expect(sheetRoute.barrierLabel, isNotNull);
        expect(sheetRoute.barrierLabel, isNotEmpty);
        expect(sheetRoute.barrierOnTapHint, isNotNull);
        expect(sheetRoute.barrierOnTapHint, isNotEmpty);

        // Close sheet and verify restoration
        Navigator.of(tester.element(find.text('Sheet A'))).pop();
        await tester.pumpAndSettle();

        expect(controller.progress, 0.0);
        expect(find.byType(ClipRRect), findsNothing);

        // Light mode backdrop check
        final lightController = SiqueSheetDepthController();
        addTearDown(lightController.dispose);

        await tester.pumpWidget(
          buildHarness(
            controller: lightController,
            theme: AppTheme.lightTheme,
            bodyBuilder: (context) => ElevatedButton(
              onPressed: () => showSiqueSheet<void>(
                context: context,
                builder: (_) => const SizedBox(
                  height: 200,
                  child: Center(child: Text('Light Sheet')),
                ),
              ),
              child: const Text('Open Light'),
            ),
          ),
        );

        await tester.tap(find.text('Open Light'));
        await tester.pumpAndSettle();

        final lightBoxes = tester
            .widgetList<ColoredBox>(
              find.descendant(
                of: find.byType(SiqueSheetDepthHost),
                matching: find.byType(ColoredBox),
              ),
            )
            .toList();
        expect(
          lightBoxes.any((b) => b.color == SiqueColors.light.background),
          isTrue,
          reason:
              'Expected opaque SiqueColors.light.background backdrop in light mode',
        );
      },
    );

    testWidgets(
      'does not rebuild trigger or wrapped page child during sheet animation',
      (tester) async {
        final controller = SiqueSheetDepthController();
        addTearDown(controller.dispose);

        var bodyBuilds = 0;
        var buttonBuilds = 0;

        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            theme: AppTheme.darkTheme,
            bodyBuilder: (context) {
              bodyBuilds++;
              return _BuildCounterButton(
                onBuild: () => buttonBuilds++,
                onPressed: () => showSiqueSheet<void>(
                  context: context,
                  builder: (_) => const SizedBox(
                    height: 200,
                    child: Center(child: Text('Animated Sheet')),
                  ),
                ),
              );
            },
          ),
        );

        final initialBodyBuilds = bodyBuilds;
        final initialButtonBuilds = buttonBuilds;

        await tester.tap(find.text('Trigger'));
        await tester.pump();
        // First animation frame crosses the 0.001 threshold (attaches depth wrapper).
        await tester.pump(const Duration(milliseconds: 50));
        final midOpenBodyBuilds = bodyBuilds;
        final midOpenButtonBuilds = buttonBuilds;

        // Remaining open animation frames must not rebuild body or trigger.
        await tester.pump(const Duration(milliseconds: 80));
        await tester.pump(const Duration(milliseconds: 80));
        await tester.pumpAndSettle();

        expect(controller.progress, 1.0);
        expect(bodyBuilds, midOpenBodyBuilds);
        expect(buttonBuilds, midOpenButtonBuilds);

        Navigator.of(tester.element(find.text('Animated Sheet'))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final midCloseBodyBuilds = bodyBuilds;
        final midCloseButtonBuilds = buttonBuilds;

        await tester.pump(const Duration(milliseconds: 80));
        await tester.pumpAndSettle();

        expect(controller.progress, 0.0);
        expect(bodyBuilds, midCloseBodyBuilds);
        expect(buttonBuilds, midCloseButtonBuilds);
        // Never rebuilds per frame — at most 1 reparent pass on open/close threshold.
        expect(bodyBuilds, lessThanOrEqualTo(initialBodyBuilds + 2));
        expect(buttonBuilds, lessThanOrEqualTo(initialButtonBuilds + 2));
      },
    );

    testWidgets(
      'nested sheet keeps max progress without snapping',
      (tester) async {
        final controller = SiqueSheetDepthController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            theme: AppTheme.darkTheme,
            bodyBuilder: (context) => ElevatedButton(
              onPressed: () => showSiqueSheet<void>(
                context: context,
                builder: (sheetAContext) => SizedBox(
                  height: 260,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Sheet A'),
                        ElevatedButton(
                          onPressed: () => showSiqueSheet<void>(
                            context: sheetAContext,
                            builder: (_) => const SizedBox(
                              height: 180,
                              child: Center(child: Text('Sheet B')),
                            ),
                          ),
                          child: const Text('Open B'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              child: const Text('Open A'),
            ),
          ),
        );

        await tester.tap(find.text('Open A'));
        await tester.pumpAndSettle();
        expect(controller.progress, 1.0);

        await tester.tap(find.text('Open B'));
        await tester.pumpAndSettle();
        expect(controller.progress, 1.0);

        Navigator.of(tester.element(find.text('Sheet B'))).pop();
        await tester.pumpAndSettle();
        expect(controller.progress, 1.0);

        Navigator.of(tester.element(find.text('Sheet A'))).pop();
        await tester.pumpAndSettle();
        expect(controller.progress, 0.0);
      },
    );

    testWidgets(
      'Navigator.removeRoute unregisters depth token cleanly',
      (tester) async {
        final controller = SiqueSheetDepthController();
        addTearDown(controller.dispose);

        Object? capturedToken;
        Route<dynamic>? capturedRoute;

        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            theme: AppTheme.darkTheme,
            bodyBuilder: (context) => ElevatedButton(
              onPressed: () => showSiqueSheet<void>(
                context: context,
                onTokenRegistered: (token) => capturedToken = token,
                builder: (sheetContext) {
                  capturedRoute = ModalRoute.of(sheetContext);
                  return const SizedBox(
                    height: 200,
                    child: Center(child: Text('Removable Sheet')),
                  );
                },
              ),
              child: const Text('Open Removable'),
            ),
          ),
        );

        await tester.tap(find.text('Open Removable'));
        await tester.pumpAndSettle();

        expect(capturedToken, isNotNull);
        expect(capturedRoute, isNotNull);
        expect(controller.progress, 1.0);

        Navigator.of(tester.element(find.text('Open Removable')))
            .removeRoute(capturedRoute!);
        await tester.pumpAndSettle();

        expect(controller.progress, 0.0);
      },
    );

    testWidgets(
      'disableAnimations keeps progress at 0.0 with no transform or clip',
      (tester) async {
        final controller = SiqueSheetDepthController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            theme: AppTheme.darkTheme,
            disableAnimations: true,
            bodyBuilder: (context) => ElevatedButton(
              onPressed: () => showSiqueSheet<void>(
                context: context,
                builder: (_) => const SizedBox(
                  height: 200,
                  child: Center(child: Text('Instant Sheet')),
                ),
              ),
              child: const Text('Open Instant'),
            ),
          ),
        );

        await tester.tap(find.text('Open Instant'));
        await tester.pumpAndSettle();

        expect(controller.progress, 0.0);
        expect(find.byType(ClipRRect), findsNothing);
      },
    );
  });
}

class _BuildCounterButton extends StatelessWidget {
  const _BuildCounterButton({
    required this.onBuild,
    required this.onPressed,
  });

  final VoidCallback onBuild;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    onBuild();
    return ElevatedButton(
      onPressed: onPressed,
      child: const Text('Trigger'),
    );
  }
}
