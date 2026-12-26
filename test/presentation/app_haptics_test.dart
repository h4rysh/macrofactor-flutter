import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/more_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final recorded = <String>[];

  setUp(() {
    recorded.clear();
    AppHaptics.resetForTest();
    AppSounds.resetForTest();
    AppHaptics.testHook = recorded.add;
  });

  tearDown(() {
    AppHaptics.resetForTest();
    AppSounds.resetForTest();
  });

  test(
    'AppHaptics.trigger routes every SiqueHaptic intent to expected pattern',
    () async {
      await AppHaptics.trigger(SiqueHaptic.none);
      await AppHaptics.trigger(SiqueHaptic.selection);
      await AppHaptics.trigger(SiqueHaptic.detent);
      await AppHaptics.trigger(SiqueHaptic.light);
      await AppHaptics.trigger(SiqueHaptic.medium);
      await AppHaptics.trigger(SiqueHaptic.heavy);
      await AppHaptics.trigger(SiqueHaptic.thresholdSnap);
      await AppHaptics.trigger(SiqueHaptic.success);
      await AppHaptics.trigger(SiqueHaptic.milestoneBloom);
      await AppHaptics.trigger(SiqueHaptic.warning);

      expect(recorded, [
        'selection',
        'detent',
        'light',
        'medium',
        'heavy',
        'thresholdSnap',
        'success',
        'milestoneBloom',
        'warning',
      ]);
    },
  );

  test('AppHaptics.enabled = false suppresses all dispatches', () async {
    AppHaptics.enabled = false;
    await AppHaptics.selectionClick();
    await AppHaptics.lightImpact();
    await AppHaptics.detent();
    await AppHaptics.heavyImpact();
    expect(recorded, isEmpty);
  });

  test('AppHaptics.detent throttles rapid bursts within minInterval', () async {
    await AppHaptics.detent(minInterval: const Duration(milliseconds: 40));
    await AppHaptics.detent(minInterval: const Duration(milliseconds: 40));
    await AppHaptics.detent(minInterval: const Duration(milliseconds: 40));
    expect(recorded, ['detent']);

    await Future<void>.delayed(const Duration(milliseconds: 50));
    await AppHaptics.detent(minInterval: const Duration(milliseconds: 40));
    expect(recorded, ['detent', 'detent']);
  });

  test(
    'AppHaptics absorbs unexpected errors gracefully without throwing',
    () async {
      AppHaptics.testHook = null;
      await expectLater(AppHaptics.thresholdSnap(), completes);
      await expectLater(AppHaptics.milestoneBloom(), completes);
      await expectLater(AppHaptics.warningFeedback(), completes);
    },
  );

  test(
    'hapticsEnabledProvider persists setting and syncs AppHaptics.enabled',
    () {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      expect(container.read(hapticsEnabledProvider), isTrue);
      expect(AppHaptics.enabled, isTrue);

      container.read(hapticsEnabledProvider.notifier).setEnabled(false);
      expect(container.read(hapticsEnabledProvider), isFalse);
      expect(AppHaptics.enabled, isFalse);
      expect(db.getSetting('haptics_enabled', 'true'), equals('false'));

      container.read(hapticsEnabledProvider.notifier).setEnabled(true);
      expect(container.read(hapticsEnabledProvider), isTrue);
      expect(AppHaptics.enabled, isTrue);
      expect(db.getSetting('haptics_enabled', 'false'), equals('true'));
    },
  );

  testWidgets('MoreScreen shows Haptic Feedback toggle and persists state', (
    tester,
  ) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final sounds = <String>[];
    AppSounds.testHook = sounds.add;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(theme: AppTheme.darkTheme, home: const MoreScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final switchFinder = find.byKey(const Key('more_haptics_switch'));
    await tester.scrollUntilVisible(
      switchFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(switchFinder).value, isTrue);

    // Toggle OFF -> silent (no haptic confirmation after disabling)
    recorded.clear();
    await tester.tap(switchFinder);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(switchFinder).value, isFalse);
    expect(AppHaptics.enabled, isFalse);
    expect(recorded, isEmpty);

    // Toggle ON -> plays confirmation selection (haptic-only, silence-first)
    await tester.tap(switchFinder);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(switchFinder).value, isTrue);
    expect(AppHaptics.enabled, isTrue);
    expect(recorded, contains('selection'));
    expect(sounds, isEmpty);
  });

  testWidgets(
    'SiqueHapticSplashFactory triggers light haptic on Material buttons',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Column(
              children: [
                ElevatedButton(onPressed: () {}, child: const Text('Go')),
                TextButton(onPressed: () {}, child: const Text('More')),
                IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(recorded, ['light', 'light', 'light']);
    },
  );

  testWidgets(
    'SiqueBouncy hapticOnPressDown fires haptic once on pointer down and sound on tap',
    (tester) async {
      final sounds = <String>[];
      AppSounds.testHook = sounds.add;
      var tapCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Center(
              child: SiqueBouncy(
                haptic: SiqueHaptic.medium,
                sound: SiqueSound.tick,
                hapticOnPressDown: true,
                onTap: () => tapCount++,
                child: const SizedBox(
                  width: 120,
                  height: 48,
                  child: Center(child: Text('Save')),
                ),
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Save')),
      );
      await tester.pump();
      // Haptic fired immediately on pointer-down; sound waits for confirmed tap.
      expect(recorded, ['medium']);
      expect(sounds, isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(tapCount, 1);
      expect(recorded, ['medium']); // no double haptic on release
      expect(sounds, ['tick']);
    },
  );

  testWidgets('SiqueBouncy does not fire sound when press is dragged off', (
    tester,
  ) async {
    final sounds = <String>[];
    AppSounds.testHook = sounds.add;
    var tapCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Center(
            child: SiqueBouncy(
              haptic: SiqueHaptic.medium,
              sound: SiqueSound.tick,
              hapticOnPressDown: true,
              onTap: () => tapCount++,
              child: const SizedBox(
                width: 120,
                height: 48,
                child: Center(child: Text('Drag')),
              ),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Drag')),
    );
    await tester.pump();
    await gesture.moveBy(const Offset(0, 60));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(tapCount, 0);
    expect(sounds, isEmpty);
  });
}
