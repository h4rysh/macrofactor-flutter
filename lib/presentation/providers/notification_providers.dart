import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/services/local_notification_service.dart';
import 'package:sique/domain/models/notification_preferences.dart';
import 'package:sique/domain/services/notification_schedule_planner.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/providers/food_log_providers.dart';
import 'package:sique/presentation/providers/strategy_providers.dart';

/// Singleton notification service provider (override in widget/unit tests with
/// a fake [NotificationPlatformClient]).
final notificationServiceProvider = Provider<LocalNotificationService>((ref) {
  final service = LocalNotificationService(
    onMarkDayCompleteForeground: (dateStr) {
      ref.read(dayCompletionsProvider.notifier).setDayComplete(dateStr, true);
    },
  );
  ref.onDispose(service.dispose);
  return service;
});

/// Builds a fresh [NotificationContextSnapshot] from local SQLite for [now].
NotificationContextSnapshot buildNotificationSnapshot({
  required AppDatabase db,
  required DateTime now,
  required int checkInWeekday,
}) {
  final todayStr = DateFormat('yyyy-MM-dd').format(now);
  final hasWeight = db.getWeightLogForDate(todayStr) != null;
  final logs = db.getFoodLogsForDate(todayStr);

  final loggedWindows = <MealReminderWindow>{};
  var totalCals = 0.0;
  for (final entry in logs) {
    loggedWindows.add(MealReminderWindow.fromHour(entry.loggedAt.hour));
    totalCals += entry.effectiveCalories;
  }

  final isComplete = db.isDayComplete(todayStr);

  // Check if any coaching check-in was recorded within the current calendar week
  // using calendar arithmetic so DST transitions never shift midnight to 01:00.
  final monday = DateTime(
    now.year,
    now.month,
    now.day - (now.weekday - DateTime.monday),
  );
  final checkIns = db.getCoachingCheckIns();
  final hasCheckedInThisWeek = checkIns.any((c) {
    final d = c.checkInDate;
    final dateOnly = DateTime(d.year, d.month, d.day);
    return !dateOnly.isBefore(monday);
  });

  return NotificationContextSnapshot(
    hasWeightLoggedToday: hasWeight,
    loggedMealWindowsToday: loggedWindows,
    checkInWeekday: checkInWeekday,
    hasCheckedInThisWeek: hasCheckedInThisWeek,
    isTodayComplete: isComplete,
    todayLoggedCalories: totalCals,
  );
}

/// Manages persisted [NotificationPreferences] and triggers smart rescheduling
/// whenever settings change.
class NotificationPreferencesNotifier
    extends StateNotifier<NotificationPreferences> {
  NotificationPreferencesNotifier(this._db, this._ref)
      : super(NotificationPreferences.fromSettings(_db.getSetting));

  final AppDatabase _db;
  final Ref _ref;

  void _persist(NotificationPreferences next) {
    if (!mounted) return;
    state = next;
    final map = next.toSettingsMap();
    for (final entry in map.entries) {
      _db.setSetting(entry.key, entry.value);
    }
    unawaited(reconcileNow());
  }

  void update(NotificationPreferences next) {
    _persist(next);
  }

  Future<bool> setMasterEnabled(bool enable) async {
    if (enable) {
      final granted =
          await _ref.read(notificationServiceProvider).requestPermission();
      if (!mounted) return false;
      if (!granted) {
        _persist(state.copyWith(enabled: false));
        return false;
      }
    }
    if (!mounted) return false;
    _persist(state.copyWith(enabled: enable));
    return true;
  }

  Future<void> reconcileNow() async {
    final now = _ref.read(clockProvider)();
    final checkInWeekday =
        _ref.read(weeklyMacroProgramProvider).checkInDayOfWeek;
    final snapshot = buildNotificationSnapshot(
      db: _db,
      now: now,
      checkInWeekday: checkInWeekday,
    );
    await _ref.read(notificationServiceProvider).reconcile(
          prefs: state,
          snapshot: snapshot,
          now: now,
        );
  }
}

final notificationPreferencesProvider = StateNotifierProvider<
    NotificationPreferencesNotifier, NotificationPreferences>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  return NotificationPreferencesNotifier(db, ref);
});

/// Convenience helper for triggering quiet notification reconciliation from
/// mutation sites (food logs, weight logs, day completion, app resume).
final notificationReconcilerProvider = Provider<void Function()>((ref) {
  return () {
    final NotificationPreferences prefs;
    try {
      prefs = ref.read(notificationPreferencesProvider);
    } on UnimplementedError {
      // Isolated widget tests that mount AppLifecycleSyncObserver without a
      // databaseProvider override simply skip local reminder reconciliation.
      return;
    }
    if (!prefs.enabled) return;
    unawaited(
        ref.read(notificationPreferencesProvider.notifier).reconcileNow());
  };
});
