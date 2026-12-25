import 'package:flutter/foundation.dart';
import 'package:sique/domain/models/notification_preferences.dart';

/// Stable Android notification IDs for Sique reminders.
const int kNotifWeighIn = 1001;
const int kNotifBreakfast = 1002;
const int kNotifLunch = 1003;
const int kNotifDinner = 1004;
const int kNotifWeeklyCheckIn = 1005;
const int kNotifEodWrap = 1006;
const int kNotifSnooze = 1007;

const List<int> kAllScheduledNotifIds = [
  kNotifWeighIn,
  kNotifBreakfast,
  kNotifLunch,
  kNotifDinner,
  kNotifWeeklyCheckIn,
  kNotifEodWrap,
];

/// Android notification shade action IDs.
const String kNotifActionSnooze30m = 'action_snooze_30m';
const String kNotifActionMarkDayComplete = 'action_mark_day_complete';

/// Android notification channel IDs.
const String kNotifChannelDailyId = 'sique_daily_reminders';
const String kNotifChannelCheckInId = 'sique_weekly_checkin';

/// Deep-link target opened when the user taps a reminder notification.
enum SiqueNotificationRoute {
  weighIn,
  foodSearch,
  weeklyCheckIn,
  foodLog;

  String get payload => name;

  static SiqueNotificationRoute? fromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    for (final value in SiqueNotificationRoute.values) {
      if (value.name == payload) return value;
    }
    return null;
  }
}

/// Meal window buckets used for auto-skipping already-logged reminders.
enum MealReminderWindow {
  breakfast,
  lunch,
  dinner;

  /// Maps a food log's local hour (`0..23`) into a meal reminder window.
  static MealReminderWindow fromHour(int hour) {
    if (hour < 12) return MealReminderWindow.breakfast;
    if (hour < 17) return MealReminderWindow.lunch;
    return MealReminderWindow.dinner;
  }
}

/// Immutable snapshot of today's logging state used to suppress redundant nudges.
@immutable
class NotificationContextSnapshot {
  const NotificationContextSnapshot({
    this.hasWeightLoggedToday = false,
    this.loggedMealWindowsToday = const {},
    this.checkInWeekday = DateTime.monday,
    this.hasCheckedInThisWeek = false,
    this.isTodayComplete = false,
    this.todayLoggedCalories = 0.0,
  });

  final bool hasWeightLoggedToday;
  final Set<MealReminderWindow> loggedMealWindowsToday;
  final int checkInWeekday; // DateTime.monday (1) .. DateTime.sunday (7)
  final bool hasCheckedInThisWeek;
  final bool isTodayComplete;
  final double todayLoggedCalories;
}

/// A single planned local notification ready for platform scheduling.
@immutable
class PlannedNotification {
  const PlannedNotification({
    required this.id,
    required this.scheduledAt,
    required this.title,
    required this.body,
    required this.channelId,
    required this.route,
    this.actions = const [],
  });

  final int id;
  final DateTime scheduledAt;
  final String title;
  final String body;
  final String channelId;
  final SiqueNotificationRoute route;
  final List<String> actions;
}

/// Pure, deterministic reminder planner with adherence-neutral copy,
/// auto-skip rules for already-logged windows, and overnight Quiet Hours shift.
abstract final class NotificationSchedulePlanner {
  static List<PlannedNotification> plan({
    required NotificationPreferences prefs,
    required DateTime now,
    required NotificationContextSnapshot snapshot,
  }) {
    if (!prefs.enabled) return const [];

    final planned = <PlannedNotification>[];

    // 1. Morning Weigh-In
    if (prefs.weighInEnabled) {
      final candidate = _nextDailyTime(
        now: now,
        minutesOfDay: prefs.weighInMinutes,
        skipToday: snapshot.hasWeightLoggedToday,
      );
      planned.add(
        PlannedNotification(
          id: kNotifWeighIn,
          scheduledAt: _applyQuietHours(candidate, prefs),
          title: 'Morning check-in',
          body: 'Log today\'s weight whenever you\'re ready.',
          channelId: kNotifChannelDailyId,
          route: SiqueNotificationRoute.weighIn,
          actions: const [kNotifActionSnooze30m],
        ),
      );
    }

    // 2. Smart Meal Reminders (Breakfast / Lunch / Dinner)
    if (prefs.mealsEnabled) {
      if (prefs.breakfastEnabled) {
        final candidate = _nextDailyTime(
          now: now,
          minutesOfDay: prefs.breakfastMinutes,
          skipToday: snapshot.loggedMealWindowsToday
              .contains(MealReminderWindow.breakfast),
        );
        planned.add(
          PlannedNotification(
            id: kNotifBreakfast,
            scheduledAt: _applyQuietHours(candidate, prefs),
            title: 'Breakfast',
            body: 'Quick-add your morning meal when you get a moment.',
            channelId: kNotifChannelDailyId,
            route: SiqueNotificationRoute.foodSearch,
            actions: const [kNotifActionSnooze30m],
          ),
        );
      }

      if (prefs.lunchEnabled) {
        final candidate = _nextDailyTime(
          now: now,
          minutesOfDay: prefs.lunchMinutes,
          skipToday: snapshot.loggedMealWindowsToday
              .contains(MealReminderWindow.lunch),
        );
        planned.add(
          PlannedNotification(
            id: kNotifLunch,
            scheduledAt: _applyQuietHours(candidate, prefs),
            title: 'Lunch',
            body: 'Ready to log lunch? Search or repeat a recent meal.',
            channelId: kNotifChannelDailyId,
            route: SiqueNotificationRoute.foodSearch,
            actions: const [kNotifActionSnooze30m],
          ),
        );
      }

      if (prefs.dinnerEnabled) {
        final candidate = _nextDailyTime(
          now: now,
          minutesOfDay: prefs.dinnerMinutes,
          skipToday: snapshot.loggedMealWindowsToday
              .contains(MealReminderWindow.dinner),
        );
        planned.add(
          PlannedNotification(
            id: kNotifDinner,
            scheduledAt: _applyQuietHours(candidate, prefs),
            title: 'Dinner',
            body: 'Log dinner to keep today\'s calorie trend accurate.',
            channelId: kNotifChannelDailyId,
            route: SiqueNotificationRoute.foodSearch,
            actions: const [kNotifActionSnooze30m],
          ),
        );
      }
    }

    // 3. Weekly Check-In Ready
    if (prefs.weeklyCheckInEnabled) {
      final candidate = _nextWeeklyTime(
        now: now,
        targetWeekday: snapshot.checkInWeekday,
        minutesOfDay: prefs.weeklyCheckInMinutes,
        skipToday: snapshot.hasCheckedInThisWeek,
      );
      planned.add(
        PlannedNotification(
          id: kNotifWeeklyCheckIn,
          scheduledAt: _applyQuietHours(candidate, prefs),
          title: 'Weekly check-in ready',
          body: 'Review this week\'s trend and updated calorie targets.',
          channelId: kNotifChannelCheckInId,
          route: SiqueNotificationRoute.weeklyCheckIn,
          actions: const [kNotifActionSnooze30m],
        ),
      );
    }

    // 4. End-of-Day Log Wrap (only nudge today when partially logged & incomplete)
    if (prefs.eodWrapEnabled) {
      final skipToday =
          snapshot.isTodayComplete || snapshot.todayLoggedCalories <= 0;
      final candidate = _nextDailyTime(
        now: now,
        minutesOfDay: prefs.eodWrapMinutes,
        skipToday: skipToday,
      );
      planned.add(
        PlannedNotification(
          id: kNotifEodWrap,
          scheduledAt: _applyQuietHours(candidate, prefs),
          title: 'Wrap up today\'s log',
          body: 'Finish logging or mark today complete when you\'re done.',
          channelId: kNotifChannelDailyId,
          route: SiqueNotificationRoute.foodLog,
          actions: const [
            kNotifActionMarkDayComplete,
            kNotifActionSnooze30m,
          ],
        ),
      );
    }

    return planned;
  }

  static DateTime _nextDailyTime({
    required DateTime now,
    required int minutesOfDay,
    required bool skipToday,
  }) {
    final safeMinutes = minutesOfDay.clamp(0, 24 * 60 - 1);
    final hour = safeMinutes ~/ 60;
    final minute = safeMinutes % 60;
    final today = DateTime(now.year, now.month, now.day, hour, minute);
    if (!skipToday && today.isAfter(now)) {
      return today;
    }
    return DateTime(now.year, now.month, now.day + 1, hour, minute);
  }

  static DateTime _nextWeeklyTime({
    required DateTime now,
    required int targetWeekday,
    required int minutesOfDay,
    required bool skipToday,
  }) {
    final safeWeekday = targetWeekday.clamp(DateTime.monday, DateTime.sunday);
    final safeMinutes = minutesOfDay.clamp(0, 24 * 60 - 1);
    final hour = safeMinutes ~/ 60;
    final minute = safeMinutes % 60;

    var daysAhead = (safeWeekday - now.weekday + 7) % 7;
    if (daysAhead == 0) {
      final today = DateTime(now.year, now.month, now.day, hour, minute);
      if (skipToday || !today.isAfter(now)) {
        daysAhead = 7;
      }
    }
    return DateTime(now.year, now.month, now.day + daysAhead, hour, minute);
  }

  static DateTime _applyQuietHours(
    DateTime candidate,
    NotificationPreferences prefs,
  ) {
    final candidateMinutes = candidate.hour * 60 + candidate.minute;
    if (!prefs.isInQuietHours(candidateMinutes)) {
      return candidate;
    }
    final endHour = prefs.quietEndMinutes ~/ 60;
    final endMinute = prefs.quietEndMinutes % 60;

    if (prefs.quietStartMinutes > prefs.quietEndMinutes) {
      // Overnight quiet window (e.g., 22:30 -> 07:00)
      if (candidateMinutes >= prefs.quietStartMinutes) {
        return DateTime(
          candidate.year,
          candidate.month,
          candidate.day + 1,
          endHour,
          endMinute,
        );
      }
      return DateTime(
        candidate.year,
        candidate.month,
        candidate.day,
        endHour,
        endMinute,
      );
    }

    // Same-day quiet window (e.g., 13:00 -> 15:00)
    return DateTime(
      candidate.year,
      candidate.month,
      candidate.day,
      endHour,
      endMinute,
    );
  }
}
