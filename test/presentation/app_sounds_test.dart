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
    test('trigger dispatches all 13 sound names and skips none', () async {
      final played = <String>[];
      AppSounds.testHook = played.add;

      for (final sound in SiqueSound.values) {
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
          'water_drop',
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

    test('detent throttles rapid consecutive calls within minInterval',
        () async {
      final played = <String>[];
      AppSounds.testHook = played.add;

      await AppSounds.detent(minInterval: const Duration(milliseconds: 200));
      await AppSounds.detent(minInterval: const Duration(milliseconds: 200));
      await AppSounds.detent(minInterval: const Duration(milliseconds: 200));

      expect(played, equals(['detent']));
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

    testWidgets('MoreScreen Sound Effects toggle updates state and plays tick',
        (tester) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      final played = <String>[];
      AppSounds.testHook = played.add;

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
    });
  });
}
