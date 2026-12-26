import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/repositories/backup_export_repository.dart';
import 'package:sique/domain/models/notification_preferences.dart';
import 'package:sique/domain/services/notification_schedule_planner.dart';

void main() {
  group('NotificationPreferences', () {
    test(
      'defaults to disabled with smart defaults and round-trips settings',
      () {
        const defaults = NotificationPreferences();
        expect(defaults.enabled, isFalse);
        expect(defaults.activeCount, 0);

        final enabled = defaults.copyWith(enabled: true);
        expect(enabled.activeCount, 6);

        final map = enabled.toSettingsMap();
        final restored = NotificationPreferences.fromSettings(
          (key, fallback) => map[key] ?? fallback,
        );
        expect(restored, enabled);
      },
    );

    test('BackupExportRepository allows restoring notif_* preference keys', () {
      for (final key in NotificationPreferences.allSettingKeys) {
        expect(
          BackupExportRepository.isRestorableSettingKey(key),
          isTrue,
          reason: 'Expected $key to be restorable',
        );
      }
      expect(
        BackupExportRepository.isRestorableSettingKey('notif_secret_key'),
        isFalse,
      );
    });
  });

  group('NotificationSchedulePlanner', () {
    test('returns empty list when master toggle is disabled', () {
      final result = NotificationSchedulePlanner.plan(
        prefs: const NotificationPreferences(enabled: false),
        now: DateTime(2026, 12, 28, 6, 0),
        snapshot: const NotificationContextSnapshot(),
      );
      expect(result, isEmpty);
    });

    test('schedules weigh-in today when unlogged, tomorrow when logged', () {
      const prefs = NotificationPreferences(
        enabled: true,
        mealsEnabled: false,
        weeklyCheckInEnabled: false,
        eodWrapEnabled: false,
      );
      final now = DateTime(2026, 12, 28, 6, 30);

      final unlogged = NotificationSchedulePlanner.plan(
        prefs: prefs,
        now: now,
        snapshot: const NotificationContextSnapshot(
          hasWeightLoggedToday: false,
        ),
      );
      expect(unlogged, hasLength(1));
      expect(unlogged.single.id, kNotifWeighIn);
      expect(unlogged.single.scheduledAt, DateTime(2026, 12, 28, 7, 30));
      expect(unlogged.single.route, SiqueNotificationRoute.weighIn);

      final logged = NotificationSchedulePlanner.plan(
        prefs: prefs,
        now: now,
        snapshot: const NotificationContextSnapshot(hasWeightLoggedToday: true),
      );
      expect(logged.single.scheduledAt, DateTime(2026, 12, 29, 7, 30));
    });

    test('auto-skips already-logged meal windows today', () {
      const prefs = NotificationPreferences(
        enabled: true,
        weighInEnabled: false,
        weeklyCheckInEnabled: false,
        eodWrapEnabled: false,
      );
      final now = DateTime(2026, 12, 28, 7, 0);

      final result = NotificationSchedulePlanner.plan(
        prefs: prefs,
        now: now,
        snapshot: const NotificationContextSnapshot(
          loggedMealWindowsToday: {MealReminderWindow.breakfast},
        ),
      );
      final byId = {for (final n in result) n.id: n};
      expect(byId[kNotifBreakfast]!.scheduledAt, DateTime(2026, 12, 29, 8, 30));
      expect(byId[kNotifLunch]!.scheduledAt, DateTime(2026, 12, 28, 13, 0));
      expect(byId[kNotifDinner]!.scheduledAt, DateTime(2026, 12, 28, 20, 0));
    });

    test(
      'weekly check-in advances 7 days when already checked in this week',
      () {
        const prefs = NotificationPreferences(
          enabled: true,
          weighInEnabled: false,
          mealsEnabled: false,
          eodWrapEnabled: false,
        );
        // Monday 2026-12-28 08:00
        final now = DateTime(2026, 12, 28, 8, 0);

        final due = NotificationSchedulePlanner.plan(
          prefs: prefs,
          now: now,
          snapshot: const NotificationContextSnapshot(
            checkInWeekday: DateTime.monday,
            hasCheckedInThisWeek: false,
          ),
        );
        expect(due.single.scheduledAt, DateTime(2026, 12, 28, 9, 0));

        final done = NotificationSchedulePlanner.plan(
          prefs: prefs,
          now: now,
          snapshot: const NotificationContextSnapshot(
            checkInWeekday: DateTime.monday,
            hasCheckedInThisWeek: true,
          ),
        );
        expect(done.single.scheduledAt, DateTime(2027, 1, 4, 9, 0));
      },
    );

    test('EOD wrap only fires today when partially logged and incomplete', () {
      const prefs = NotificationPreferences(
        enabled: true,
        weighInEnabled: false,
        mealsEnabled: false,
        weeklyCheckInEnabled: false,
      );
      final now = DateTime(2026, 12, 28, 18, 0);

      final untouched = NotificationSchedulePlanner.plan(
        prefs: prefs,
        now: now,
        snapshot: const NotificationContextSnapshot(
          isTodayComplete: false,
          todayLoggedCalories: 0,
        ),
      );
      expect(untouched.single.scheduledAt, DateTime(2026, 12, 29, 21, 0));

      final partial = NotificationSchedulePlanner.plan(
        prefs: prefs,
        now: now,
        snapshot: const NotificationContextSnapshot(
          isTodayComplete: false,
          todayLoggedCalories: 650,
        ),
      );
      expect(partial.single.scheduledAt, DateTime(2026, 12, 28, 21, 0));
      expect(
        partial.single.actions,
        containsAll([kNotifActionMarkDayComplete, kNotifActionSnooze30m]),
      );

      final completed = NotificationSchedulePlanner.plan(
        prefs: prefs,
        now: now,
        snapshot: const NotificationContextSnapshot(
          isTodayComplete: true,
          todayLoggedCalories: 1850,
        ),
      );
      expect(completed.single.scheduledAt, DateTime(2026, 12, 29, 21, 0));
    });

    test('shifts reminders inside overnight quiet hours to quiet end', () {
      const prefs = NotificationPreferences(
        enabled: true,
        weighInEnabled: true,
        weighInMinutes: 6 * 60, // 06:00 (inside 22:30 -> 07:00)
        mealsEnabled: false,
        weeklyCheckInEnabled: false,
        eodWrapEnabled: true,
        eodWrapMinutes: 23 * 60, // 23:00 (inside 22:30 -> 07:00)
        quietHoursEnabled: true,
        quietStartMinutes: 22 * 60 + 30,
        quietEndMinutes: 7 * 60,
      );
      final now = DateTime(2026, 12, 28, 5, 0);

      final result = NotificationSchedulePlanner.plan(
        prefs: prefs,
        now: now,
        snapshot: const NotificationContextSnapshot(todayLoggedCalories: 500),
      );
      final byId = {for (final n in result) n.id: n};
      expect(byId[kNotifWeighIn]!.scheduledAt, DateTime(2026, 12, 28, 7, 0));
      expect(byId[kNotifEodWrap]!.scheduledAt, DateTime(2026, 12, 29, 7, 0));
    });
  });
}
