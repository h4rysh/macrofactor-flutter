import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/more_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';

void main() {
  setUp(() {
    AppSounds.resetForTest();
  });

  tearDown(() {
    AppSounds.resetForTest();
  });

  group('AppSounds', () {
    test('trigger dispatches all 12 active sound names and skips none',
        () async {
      final played = <String>[];
      AppSounds.testHook = played.add;

      // Space out tier-3 cues so the collision arbiter doesn't suppress them.
      for (final sound in SiqueSound.values) {
        if (sound == SiqueSound.barcodeLock ||
            sound == SiqueSound.weightSettle ||
            sound == SiqueSound.deleteUndo ||
            sound == SiqueSound.errorKnock) {
          await Future<void>.delayed(const Duration(milliseconds: 170));
        }
        if (sound == SiqueSound.sheetClose) {
          await AppSounds.trigger(sound);
          continue;
        }
        await AppSounds.trigger(sound);
      }

      expect(
        played,
        equals([
          'detent',
          'tick',
          'nav',
          'sheet_open',
          'sheet_close',
          'log_food',
          'barcode_lock',
          'weight_settle',
          'theme_wipe',
          'delete_undo',
          'error_knock',
          'milestone',
        ]),
      );
    });

    test('enabled = false suppresses all dispatches', () async {
      final played = <String>[];
      AppSounds.testHook = played.add;
      AppSounds.enabled = false;

      await AppSounds.detent();
      await AppSounds.tick();
      await AppSounds.logFood();
      await AppSounds.milestone();

      expect(played, isEmpty);
    });

    test('detent throttles rapid consecutive calls within shared 32ms window',
        () async {
      final played = <String>[];
      AppSounds.testHook = played.add;

      await AppSounds.detent(minInterval: AppMotion.detentThrottle);
      await AppSounds.detent(minInterval: AppMotion.detentThrottle);
      await AppSounds.detent(minInterval: AppMotion.detentThrottle);

      expect(played, equals(['detent']));
    });

    test('arbiter suppresses trailing sheet_close and duplicate tier-3 cues',
        () async {
      final played = <String>[];
      AppSounds.testHook = played.add;

      await AppSounds.logFood();
      await AppSounds.weightSettle(); // suppressed (< 160ms after tier 3)
      await AppSounds.sheetClose(); // suppressed (< 350ms after tier 3)
      await AppSounds.milestone(); // tier 4 always plays

      expect(played, equals(['log_food', 'milestone']));
    });
  });

  group('soundEffectsEnabledProvider & MoreScreen', () {
    test('defaults to true, persists false/true, and syncs AppSounds.enabled',
        () {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      expect(container.read(soundEffectsEnabledProvider), isTrue);
      expect(AppSounds.enabled, isTrue);

      container.read(soundEffectsEnabledProvider.notifier).setEnabled(false);
      expect(container.read(soundEffectsEnabledProvider), isFalse);
      expect(AppSounds.enabled, isFalse);
      expect(db.getSetting('sound_effects_enabled', 'true'), equals('false'));

      container.read(soundEffectsEnabledProvider.notifier).setEnabled(true);
      expect(container.read(soundEffectsEnabledProvider), isTrue);
      expect(AppSounds.enabled, isTrue);
      expect(db.getSetting('sound_effects_enabled', 'false'), equals('true'));
    });

    testWidgets(
        'MoreScreen shows Sound Effects toggle when supported and hides otherwise',
        (tester) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      final played = <String>[];
      AppSounds.testHook = played.add;
      AppSounds.debugIsSupportedOverride = true;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const MoreScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final switchFinder = find.byKey(const Key('more_sound_effects_switch'));
      await tester.scrollUntilVisible(
        switchFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(tester.widget<Switch>(switchFinder).value, isTrue);

      // Toggle OFF -> silent
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(switchFinder).value, isFalse);
      expect(AppSounds.enabled, isFalse);
      expect(played, isEmpty);

      // Toggle ON -> plays confirmation tick
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(switchFinder).value, isTrue);
      expect(AppSounds.enabled, isTrue);
      expect(played, contains('tick'));

      // Unsupported platform hides the row
      AppSounds.debugIsSupportedOverride = false;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const MoreScreen(key: ValueKey('unsupported')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('more_sound_effects_switch')), findsNothing);
    });
  });
}
