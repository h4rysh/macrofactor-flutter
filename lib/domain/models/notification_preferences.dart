import 'package:flutter/material.dart';

/// Immutable user preferences for local Sique reminders.
@immutable
class NotificationPreferences {
  const NotificationPreferences({
    this.enabled = false,
    this.weighInEnabled = true,
    this.weighInMinutes = 7 * 60 + 30,
    this.mealsEnabled = true,
    this.breakfastEnabled = true,
    this.breakfastMinutes = 8 * 60 + 30,
    this.lunchEnabled = true,
    this.lunchMinutes = 13 * 60,
    this.dinnerEnabled = true,
    this.dinnerMinutes = 20 * 60,
    this.weeklyCheckInEnabled = true,
    this.weeklyCheckInMinutes = 9 * 60,
    this.eodWrapEnabled = true,
    this.eodWrapMinutes = 21 * 60,
    this.quietHoursEnabled = true,
    this.quietStartMinutes = 22 * 60 + 30,
    this.quietEndMinutes = 7 * 60,
  });

  static const String keyEnabled = 'notif_enabled';
  static const String keyWeighInEnabled = 'notif_weigh_in_enabled';
  static const String keyWeighInMinutes = 'notif_weigh_in_minutes';
  static const String keyMealsEnabled = 'notif_meals_enabled';
  static const String keyBreakfastEnabled = 'notif_breakfast_enabled';
  static const String keyBreakfastMinutes = 'notif_breakfast_minutes';
  static const String keyLunchEnabled = 'notif_lunch_enabled';
  static const String keyLunchMinutes = 'notif_lunch_minutes';
  static const String keyDinnerEnabled = 'notif_dinner_enabled';
  static const String keyDinnerMinutes = 'notif_dinner_minutes';
  static const String keyWeeklyCheckInEnabled = 'notif_weekly_checkin_enabled';
  static const String keyWeeklyCheckInMinutes = 'notif_weekly_checkin_minutes';
  static const String keyEodWrapEnabled = 'notif_eod_wrap_enabled';
  static const String keyEodWrapMinutes = 'notif_eod_wrap_minutes';
  static const String keyQuietHoursEnabled = 'notif_quiet_hours_enabled';
  static const String keyQuietStartMinutes = 'notif_quiet_start_minutes';
  static const String keyQuietEndMinutes = 'notif_quiet_end_minutes';

  static const List<String> allSettingKeys = [
    keyEnabled,
    keyWeighInEnabled,
    keyWeighInMinutes,
    keyMealsEnabled,
    keyBreakfastEnabled,
    keyBreakfastMinutes,
    keyLunchEnabled,
    keyLunchMinutes,
    keyDinnerEnabled,
    keyDinnerMinutes,
    keyWeeklyCheckInEnabled,
    keyWeeklyCheckInMinutes,
    keyEodWrapEnabled,
    keyEodWrapMinutes,
    keyQuietHoursEnabled,
    keyQuietStartMinutes,
    keyQuietEndMinutes,
  ];

  final bool enabled;
  final bool weighInEnabled;
  final int weighInMinutes;
  final bool mealsEnabled;
  final bool breakfastEnabled;
  final int breakfastMinutes;
  final bool lunchEnabled;
  final int lunchMinutes;
  final bool dinnerEnabled;
  final int dinnerMinutes;
  final bool weeklyCheckInEnabled;
  final int weeklyCheckInMinutes;
  final bool eodWrapEnabled;
  final int eodWrapMinutes;
  final bool quietHoursEnabled;
  final int quietStartMinutes;
  final int quietEndMinutes;

  /// Number of enabled reminder categories/windows while master toggle is on.
  int get activeCount {
    if (!enabled) return 0;
    var count = 0;
    if (weighInEnabled) count++;
    if (mealsEnabled) {
      if (breakfastEnabled) count++;
      if (lunchEnabled) count++;
      if (dinnerEnabled) count++;
    }
    if (weeklyCheckInEnabled) count++;
    if (eodWrapEnabled) count++;
    return count;
  }

  static int _clampMinutes(int value, int fallback) {
    if (value < 0 || value >= 24 * 60) return fallback;
    return value;
  }

  static bool _parseBool(String raw, bool fallback) {
    switch (raw.trim().toLowerCase()) {
      case 'true':
      case '1':
        return true;
      case 'false':
      case '0':
        return false;
      default:
        return fallback;
    }
  }

  static int _parseMinutes(String raw, int fallback) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null) return fallback;
    return _clampMinutes(parsed, fallback);
  }

  factory NotificationPreferences.fromSettings(
    String Function(String key, String fallback) getter,
  ) {
    const defaults = NotificationPreferences();
    return NotificationPreferences(
      enabled: _parseBool(getter(keyEnabled, 'false'), defaults.enabled),
      weighInEnabled: _parseBool(
        getter(keyWeighInEnabled, 'true'),
        defaults.weighInEnabled,
      ),
      weighInMinutes: _parseMinutes(
        getter(keyWeighInMinutes, '${defaults.weighInMinutes}'),
        defaults.weighInMinutes,
      ),
      mealsEnabled: _parseBool(
        getter(keyMealsEnabled, 'true'),
        defaults.mealsEnabled,
      ),
      breakfastEnabled: _parseBool(
        getter(keyBreakfastEnabled, 'true'),
        defaults.breakfastEnabled,
      ),
      breakfastMinutes: _parseMinutes(
        getter(keyBreakfastMinutes, '${defaults.breakfastMinutes}'),
        defaults.breakfastMinutes,
      ),
      lunchEnabled: _parseBool(
        getter(keyLunchEnabled, 'true'),
        defaults.lunchEnabled,
      ),
      lunchMinutes: _parseMinutes(
        getter(keyLunchMinutes, '${defaults.lunchMinutes}'),
        defaults.lunchMinutes,
      ),
      dinnerEnabled: _parseBool(
        getter(keyDinnerEnabled, 'true'),
        defaults.dinnerEnabled,
      ),
      dinnerMinutes: _parseMinutes(
        getter(keyDinnerMinutes, '${defaults.dinnerMinutes}'),
        defaults.dinnerMinutes,
      ),
      weeklyCheckInEnabled: _parseBool(
        getter(keyWeeklyCheckInEnabled, 'true'),
        defaults.weeklyCheckInEnabled,
      ),
      weeklyCheckInMinutes: _parseMinutes(
        getter(keyWeeklyCheckInMinutes, '${defaults.weeklyCheckInMinutes}'),
        defaults.weeklyCheckInMinutes,
      ),
      eodWrapEnabled: _parseBool(
        getter(keyEodWrapEnabled, 'true'),
        defaults.eodWrapEnabled,
      ),
      eodWrapMinutes: _parseMinutes(
        getter(keyEodWrapMinutes, '${defaults.eodWrapMinutes}'),
        defaults.eodWrapMinutes,
      ),
      quietHoursEnabled: _parseBool(
        getter(keyQuietHoursEnabled, 'true'),
        defaults.quietHoursEnabled,
      ),
      quietStartMinutes: _parseMinutes(
        getter(keyQuietStartMinutes, '${defaults.quietStartMinutes}'),
        defaults.quietStartMinutes,
      ),
      quietEndMinutes: _parseMinutes(
        getter(keyQuietEndMinutes, '${defaults.quietEndMinutes}'),
        defaults.quietEndMinutes,
      ),
    );
  }

  Map<String, String> toSettingsMap() => {
        keyEnabled: enabled.toString(),
        keyWeighInEnabled: weighInEnabled.toString(),
        keyWeighInMinutes: weighInMinutes.toString(),
        keyMealsEnabled: mealsEnabled.toString(),
        keyBreakfastEnabled: breakfastEnabled.toString(),
        keyBreakfastMinutes: breakfastMinutes.toString(),
        keyLunchEnabled: lunchEnabled.toString(),
        keyLunchMinutes: lunchMinutes.toString(),
        keyDinnerEnabled: dinnerEnabled.toString(),
        keyDinnerMinutes: dinnerMinutes.toString(),
        keyWeeklyCheckInEnabled: weeklyCheckInEnabled.toString(),
        keyWeeklyCheckInMinutes: weeklyCheckInMinutes.toString(),
        keyEodWrapEnabled: eodWrapEnabled.toString(),
        keyEodWrapMinutes: eodWrapMinutes.toString(),
        keyQuietHoursEnabled: quietHoursEnabled.toString(),
        keyQuietStartMinutes: quietStartMinutes.toString(),
        keyQuietEndMinutes: quietEndMinutes.toString(),
      };

  /// Returns true when [minutesOfDay] falls inside `[quietStart, quietEnd)`.
  bool isInQuietHours(int minutesOfDay) {
    if (!quietHoursEnabled || quietStartMinutes == quietEndMinutes) {
      return false;
    }
    if (quietStartMinutes > quietEndMinutes) {
      // Overnight window (e.g., 22:30 -> 07:00)
      return minutesOfDay >= quietStartMinutes ||
          minutesOfDay < quietEndMinutes;
    }
    return minutesOfDay >= quietStartMinutes && minutesOfDay < quietEndMinutes;
  }

  NotificationPreferences copyWith({
    bool? enabled,
    bool? weighInEnabled,
    int? weighInMinutes,
    bool? mealsEnabled,
    bool? breakfastEnabled,
    int? breakfastMinutes,
    bool? lunchEnabled,
    int? lunchMinutes,
    bool? dinnerEnabled,
    int? dinnerMinutes,
    bool? weeklyCheckInEnabled,
    int? weeklyCheckInMinutes,
    bool? eodWrapEnabled,
    int? eodWrapMinutes,
    bool? quietHoursEnabled,
    int? quietStartMinutes,
    int? quietEndMinutes,
  }) {
    return NotificationPreferences(
      enabled: enabled ?? this.enabled,
      weighInEnabled: weighInEnabled ?? this.weighInEnabled,
      weighInMinutes: weighInMinutes != null
          ? _clampMinutes(weighInMinutes, this.weighInMinutes)
          : this.weighInMinutes,
      mealsEnabled: mealsEnabled ?? this.mealsEnabled,
      breakfastEnabled: breakfastEnabled ?? this.breakfastEnabled,
      breakfastMinutes: breakfastMinutes != null
          ? _clampMinutes(breakfastMinutes, this.breakfastMinutes)
          : this.breakfastMinutes,
      lunchEnabled: lunchEnabled ?? this.lunchEnabled,
      lunchMinutes: lunchMinutes != null
          ? _clampMinutes(lunchMinutes, this.lunchMinutes)
          : this.lunchMinutes,
      dinnerEnabled: dinnerEnabled ?? this.dinnerEnabled,
      dinnerMinutes: dinnerMinutes != null
          ? _clampMinutes(dinnerMinutes, this.dinnerMinutes)
          : this.dinnerMinutes,
      weeklyCheckInEnabled: weeklyCheckInEnabled ?? this.weeklyCheckInEnabled,
      weeklyCheckInMinutes: weeklyCheckInMinutes != null
          ? _clampMinutes(weeklyCheckInMinutes, this.weeklyCheckInMinutes)
          : this.weeklyCheckInMinutes,
      eodWrapEnabled: eodWrapEnabled ?? this.eodWrapEnabled,
      eodWrapMinutes: eodWrapMinutes != null
          ? _clampMinutes(eodWrapMinutes, this.eodWrapMinutes)
          : this.eodWrapMinutes,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietStartMinutes: quietStartMinutes != null
          ? _clampMinutes(quietStartMinutes, this.quietStartMinutes)
          : this.quietStartMinutes,
      quietEndMinutes: quietEndMinutes != null
          ? _clampMinutes(quietEndMinutes, this.quietEndMinutes)
          : this.quietEndMinutes,
    );
  }

  /// Converts minutes since midnight into a Flutter [TimeOfDay].
  static TimeOfDay minutesToTimeOfDay(int minutes) {
    final safe = minutes.clamp(0, 24 * 60 - 1);
    return TimeOfDay(hour: safe ~/ 60, minute: safe % 60);
  }

  /// Converts a Flutter [TimeOfDay] into minutes since midnight.
  static int timeOfDayToMinutes(TimeOfDay time) => time.hour * 60 + time.minute;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotificationPreferences &&
        other.enabled == enabled &&
        other.weighInEnabled == weighInEnabled &&
        other.weighInMinutes == weighInMinutes &&
        other.mealsEnabled == mealsEnabled &&
        other.breakfastEnabled == breakfastEnabled &&
        other.breakfastMinutes == breakfastMinutes &&
        other.lunchEnabled == lunchEnabled &&
        other.lunchMinutes == lunchMinutes &&
        other.dinnerEnabled == dinnerEnabled &&
        other.dinnerMinutes == dinnerMinutes &&
        other.weeklyCheckInEnabled == weeklyCheckInEnabled &&
        other.weeklyCheckInMinutes == weeklyCheckInMinutes &&
        other.eodWrapEnabled == eodWrapEnabled &&
        other.eodWrapMinutes == eodWrapMinutes &&
        other.quietHoursEnabled == quietHoursEnabled &&
        other.quietStartMinutes == quietStartMinutes &&
        other.quietEndMinutes == quietEndMinutes;
  }

  @override
  int get hashCode => Object.hash(
        enabled,
        weighInEnabled,
        weighInMinutes,
        mealsEnabled,
        breakfastEnabled,
        breakfastMinutes,
        lunchEnabled,
        lunchMinutes,
        dinnerEnabled,
        dinnerMinutes,
        weeklyCheckInEnabled,
        weeklyCheckInMinutes,
        eodWrapEnabled,
        eodWrapMinutes,
        quietHoursEnabled,
        quietStartMinutes,
        quietEndMinutes,
      );
}
