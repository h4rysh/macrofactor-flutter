import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/animated_primitives.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_celebration.dart';
import 'package:sique/presentation/widgets/sique_controls.dart';
import 'package:sique/presentation/widgets/sique_entrance.dart';
import 'package:sique/presentation/widgets/sique_frosted_chrome.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';
import 'package:sique/presentation/widgets/sique_shimmer.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';

Widget _wrap(
  Widget child, {
  bool disableAnimations = false,
  Brightness brightness = Brightness.dark,
}) {
  return MaterialApp(
    theme: brightness == Brightness.dark
        ? AppTheme.darkTheme
        : AppTheme.lightTheme,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final hapticCalls = <String>[];

  setUp(() {
    hapticCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            hapticCalls.add(call.arguments?.toString() ?? 'vibrate');
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('SiqueBouncy fires single haptic and settles cleanly', (
    tester,
  ) async {
    var tapped = 0;
    await tester.pumpWidget(
      _wrap(
        SiqueBouncy(
          haptic: SiqueHaptic.medium,
          scaleDown: 0.97,
          onTap: () => tapped++,
          child: const SizedBox(width: 100, height: 48, child: Text('Tap')),
        ),
      ),
    );

    await tester.tap(find.text('Tap'));
    await tester.pumpAndSettle();

    expect(tapped, 1);
    expect(hapticCalls, hasLength(1));
  });

  testWidgets('SiqueBouncy stays pressed when long-press wins gesture arena', (
    tester,
  ) async {
    var longPressStarted = false;
    var longPressEnded = false;

    await tester.pumpWidget(
      _wrap(
        SiqueBouncy(
          scaleDown: 0.97,
          onTap: () {},
          onLongPressStart: (_) => longPressStarted = true,
          onLongPressEnd: (_) => longPressEnded = true,
          child: const SizedBox(width: 80, height: 48, child: Text('Hold')),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Hold')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 550));
    expect(longPressStarted, isTrue);

    final transformDuringHold = tester.widget<Transform>(
      find.descendant(
        of: find.byType(SiqueBouncy),
        matching: find.byType(Transform),
      ),
    );
    expect(transformDuringHold.transform.storage[0], lessThan(0.99));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(longPressEnded, isTrue);
  });

  testWidgets(
    'SiqueButton supports parent-controlled async states without timers',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          SiqueButton(
            label: 'Save',
            asyncState: SiqueAsyncState.success,
            successLabel: 'Saved',
            onPressed: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Saved'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          SiqueButton(
            label: 'Delete',
            variant: SiqueButtonVariant.destructive,
            onPressed: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final container = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byType(SiqueButton),
          matching: find.byType(AnimatedContainer),
        ),
      );
      final decoration = container.decoration! as BoxDecoration;
      expect(
        decoration.color,
        AppTheme.darkTheme.extension<SiqueColors>()!.errorText,
      );
    },
  );

  testWidgets('SiqueEntrance gates playback on TickerMode', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const TickerMode(
          enabled: false,
          child: SiqueEntrance(index: 1, child: Text('Hidden')),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final hiddenFade = tester.widget<FadeTransition>(
      find.descendant(
        of: find.byType(SiqueEntrance),
        matching: find.byType(FadeTransition),
      ),
    );
    expect(hiddenFade.opacity.value, 0.0);

    await tester.pumpWidget(
      _wrap(
        const TickerMode(
          enabled: true,
          child: SiqueEntrance(index: 1, child: Text('Hidden')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final visibleFade = tester.widget<FadeTransition>(
      find.descendant(
        of: find.byType(SiqueEntrance),
        matching: find.byType(FadeTransition),
      ),
    );
    expect(visibleFade.opacity.value, 1.0);
  });

  testWidgets('SiquePopBadge replays on triggerKey change without remount', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const SiquePopBadge(triggerKey: 1, child: Text('1x'))),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      _wrap(const SiquePopBadge(triggerKey: 2, child: Text('2x'))),
    );
    await tester.pump(const Duration(milliseconds: 40));
    final duringPop = tester.widget<Transform>(
      find.descendant(
        of: find.byType(SiquePopBadge),
        matching: find.byType(Transform),
      ),
    );
    expect(duringPop.transform.storage[0], isNot(equals(1.0)));

    await tester.pumpAndSettle();
  });

  testWidgets('SiqueShimmer stops ticker under disableAnimations', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const SiqueShimmer(width: 120, height: 16),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(SiqueShimmer),
        matching: find.byType(AnimatedBuilder),
      ),
      findsNothing,
    );
  });

  testWidgets(
    'SiqueFrostedChrome allows borderRadius with non-uniform borders',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const SiqueFrostedChrome(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            showTopBorder: true,
            showBottomBorder: false,
            child: Text('Dock'),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Dock'), findsOneWidget);
    },
  );

  testWidgets(
    'SiqueSparkleBurst returns SizedBox.shrink under reduced motion',
    (tester) async {
      await tester.pumpWidget(
        _wrap(const SiqueSparkleBurst(), disableAnimations: true),
      );
      expect(
        find.descendant(
          of: find.byType(SiqueSparkleBurst),
          matching: find.byType(CustomPaint),
        ),
        findsNothing,
      );
      expect(find.byType(SizedBox), findsWidgets);
    },
  );

  testWidgets('AnimatedCountText interpolates oldValue to newValue', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const AnimatedCountText(value: 100, initialValue: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.text('100'), findsOneWidget);

    await tester.pumpWidget(
      _wrap(const AnimatedCountText(value: 200, initialValue: 0)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    final midText = tester.widget<Text>(find.byType(Text)).data!;
    final midValue = int.parse(midText);
    expect(midValue, greaterThan(100));
    expect(midValue, lessThanOrEqualTo(200));
    await tester.pumpAndSettle();
    expect(find.text('200'), findsOneWidget);
  });

  testWidgets('showSiqueSnackBar clears dock margin and deduplicates toasts', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => ElevatedButton(
            onPressed: () {
              showSiqueSnackBar(context, 'First', aboveDock: true);
              showSiqueSnackBar(context, 'Second', aboveDock: true);
            },
            child: const Text('Toast'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Toast'));
    await tester.pump();

    expect(find.text('First'), findsOneWidget);
    expect(find.text('Second'), findsOneWidget);
    final toast = tester.widget<SiqueToastCard>(
      find.byType(SiqueToastCard).last,
    );
    expect(toast.bottomMargin, kSiqueDockSnackBarBottomMargin);
    dismissSiqueSnackBars();
    await tester.pump();
  });

  testWidgets('SiqueFrostedChrome handles both top and bottom borders safely', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const SiqueFrostedChrome(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          showTopBorder: true,
          showBottomBorder: true,
          child: Text('BothBorders'),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('BothBorders'), findsOneWidget);
  });
}
