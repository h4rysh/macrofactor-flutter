import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/repositories/backup_export_repository.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/providers/profile_providers.dart';

void main() {
  group('ThemeModeNotifier & themeModeProvider', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.inMemory();
    });

    tearDown(() {
      db.close();
    });

    test('defaults to ThemeMode.system when unset', () {
      final container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      expect(container.read(themeModeProvider), ThemeMode.system);
    });

    test('persists light, dark, and system modes in AppDatabase', () {
      final container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(themeModeProvider.notifier);

      notifier.setThemeMode(ThemeMode.light);
      expect(container.read(themeModeProvider), ThemeMode.light);
      expect(db.getSetting('theme_mode', 'system'), 'light');

      notifier.setThemeMode(ThemeMode.dark);
      expect(container.read(themeModeProvider), ThemeMode.dark);
      expect(db.getSetting('theme_mode', 'system'), 'dark');

      notifier.setThemeMode(ThemeMode.system);
      expect(container.read(themeModeProvider), ThemeMode.system);
      expect(db.getSetting('theme_mode', 'system'), 'system');
    });

    test('restorableSettingKeys includes theme_mode', () {
      expect(
        BackupExportRepository.restorableSettingKeys.contains('theme_mode'),
        isTrue,
      );
    });
  });
}
