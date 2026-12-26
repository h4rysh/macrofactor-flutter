import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_carousel_depth.dart';
import 'package:sique/presentation/widgets/sique_origin_menu.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
import 'package:sique/presentation/widgets/sique_status_reveal.dart';
import 'package:sique/presentation/widgets/sique_theme_wipe.dart';

Widget _wrap(
  Widget child, {
  bool disableAnimations = false,
  bool accessibleNavigation = false,
}) {
  return MaterialApp(
    theme: AppTheme.darkTheme,
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(412, 915),
        disableAnimations: disableAnimations,
        accessibleNavigation: accessibleNavigation,
      ),
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  tearDown(resetSiqueToastStackForTesting);

  group('concentricRadius (#3)', () {
    test('subtracts uniform padding from outer radius', () {
      expect(concentricRadius(20, const EdgeInsets.all(8)), 12.0);
      expect(
        AppRadii.concentricBorderRadius(22, const EdgeInsets.all(10)),
        BorderRadius.circular(12.0),
      );
    });

    test('uses minimum edge inset for asymmetric padding and clamps', () {
      expect(
        concentricRadius(
          22,
          const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
        10.0,
      );
      expect(concentricRadius(10, const EdgeInsets.all(20), min: 4), 4.0);
      expect(concentricRadius(6, const EdgeInsets.all(10), min: 8), 6.0);
    });
  });

  group('showSiqueOriginMenu / SiqueOriginMenuButton (#5)', () {
    testWidgets('opens menu, selects item, and honors disableAnimations', (
      tester,
    ) async {
      String? selected;

      await tester.pumpWidget(
        _wrap(
          disableAnimations: true,
          Align(
            alignment: Alignment.topRight,
            child: SiqueOriginMenuButton<String>(
              tooltip: 'Actions',
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (val) => selected = val,
              items: const [
                SiqueOriginMenuItem(value: 'edit', label: 'Edit'),
                SiqueOriginMenuItem(
                  value: 'delete',
                  label: 'Delete',
                  isDestructive: true,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.byTooltip('Actions'));
      await tester.pumpAndSettle();

      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      expect(selected, 'edit');
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('dismisses on outside tap', (tester) async {
      await tester.pumpWidget(
        _wrap(
          Center(
            child: SiqueOriginMenuButton<String>(
              tooltip: 'More',
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (_) {},
              items: const [SiqueOriginMenuItem(value: 'a', label: 'Option A')],
            ),
          ),
        ),
      );

      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      expect(find.text('Option A'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Option A'), findsNothing);
    });
  });

  group('Sique Toast Stack (#16)', () {
    testWidgets('stacks up to 3 toasts and evicts oldest on 4th', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                showSiqueSnackBar(context, 'Toast 1', aboveDock: true);
                showSiqueSnackBar(context, 'Toast 2', aboveDock: true);
                showSiqueSnackBar(context, 'Toast 3', aboveDock: true);
                showSiqueSnackBar(context, 'Toast 4', aboveDock: true);
              },
              child: const Text('Push 4'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Push 4'));
      await tester.pump();

      expect(find.text('Toast 1'), findsNothing);
      expect(find.text('Toast 2'), findsOneWidget);
      expect(find.text('Toast 3'), findsOneWidget);
      expect(find.text('Toast 4'), findsOneWidget);
      expect(find.byType(SiqueToastCard), findsNWidgets(3));

      final front = tester.widget<SiqueToastCard>(
        find.byType(SiqueToastCard).last,
      );
      expect(front.bottomMargin, kSiqueDockSnackBarBottomMargin);
      dismissSiqueSnackBars();
      await tester.pump();
    });

    testWidgets('supports action callback and swipe-to-dismiss', (
      tester,
    ) async {
      var undone = false;

      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                showSiqueSnackBar(
                  context,
                  'Deleted item',
                  action: SnackBarAction(
                    label: 'Undo',
                    onPressed: () => undone = true,
                  ),
                );
              },
              child: const Text('Delete'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Delete'));
      await tester.pump();
      expect(find.text('Deleted item'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pump();
      expect(undone, isTrue);
      expect(find.text('Deleted item'), findsNothing);

      await tester.tap(find.text('Delete'));
      await tester.pump();
      expect(find.text('Deleted item'), findsOneWidget);

      await tester.drag(find.text('Deleted item'), const Offset(400, 0));
      await tester.pumpAndSettle();
      expect(find.text('Deleted item'), findsNothing);
    });

    testWidgets('enforces 6s minimum under accessibleNavigation', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          accessibleNavigation: true,
          disableAnimations: true,
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                showSiqueSnackBar(
                  context,
                  'Accessible toast',
                  duration: const Duration(seconds: 2),
                );
              },
              child: const Text('Show'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Accessible toast'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Accessible toast'), findsNothing);
    });
  });

  group('SiqueStatusReveal (#13)', () {
    testWidgets(
      'renders immediately with disableAnimations and keeps semantics',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            disableAnimations: true,
            const SiqueStatusReveal(text: 'Synced'),
          ),
        );
        expect(find.text('Synced'), findsOneWidget);
        expect(find.bySemanticsLabel('Synced'), findsOneWidget);
      },
    );

    testWidgets('settles cleanly to target text after update', (tester) async {
      var label = 'Syncing';
      late StateSetter setLocalState;

      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) {
              setLocalState = setState;
              return SiqueStatusReveal(text: label);
            },
          ),
        ),
      );

      setLocalState(() => label = 'Active');
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('Active'), findsOneWidget);
    });
  });

  group('SiqueThemeWipeHost (#11)', () {
    testWidgets('switches theme immediately under disableAnimations/tests', (
      tester,
    ) async {
      var switched = false;

      await tester.pumpWidget(
        SiqueThemeWipeHost(
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  SiqueThemeWipeHost.maybeOf(context)?.triggerWipe(
                    origin: const Offset(100, 100),
                    onSwitchTheme: () => switched = true,
                  );
                },
                child: const Text('Switch'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Switch'));
      await tester.pumpAndSettle();
      expect(switched, isTrue);
    });
  });

  group('SiqueCarouselPageItem (#19)', () {
    testWidgets('renders cleanly with PageController and disableAnimations', (
      tester,
    ) async {
      final controller = PageController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          disableAnimations: true,
          PageView(
            controller: controller,
            children: [
              SiqueCarouselPageItem(
                controller: controller,
                index: 0,
                child: const Text('Step 1'),
              ),
              SiqueCarouselPageItem(
                controller: controller,
                index: 1,
                child: const Text('Step 2'),
              ),
            ],
          ),
        ),
      );

      expect(find.text('Step 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
