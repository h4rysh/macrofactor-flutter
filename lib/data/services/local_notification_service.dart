import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/notification_preferences.dart';
import 'package:sique/domain/services/notification_schedule_planner.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Abstract platform adapter so [LocalNotificationService] is fully unit-
/// and widget-testable without platform channels.
abstract class NotificationPlatformClient {
  Future<void> initialize({
    required void Function(String? payload, String? actionId) onResponse,
  });

  Future<bool> requestPermission();

  Future<bool> areNotificationsEnabled();

  Future<void> schedule(PlannedNotification notification);

  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required String channelId,
    String? payload,
  });

  Future<void> cancel(int id);

  Future<void> cancelAll();

  Future<SiqueNotificationRoute?> getLaunchRoute();
}

/// Top-level background callback invoked by Android when the user taps a shade
/// action button while the app isolate is backgrounded or terminated.
@pragma('vm:entry-point')
Future<void> siqueNotificationBackgroundHandler(
  NotificationResponse response,
) async {
  final actionId = response.actionId;
  if (actionId == kNotifActionSnooze30m) {
    try {
      await _initTimezone();
      final plugin = FlutterLocalNotificationsPlugin();
      const androidInit = AndroidInitializationSettings('ic_stat_sique');
      await plugin.initialize(
        settings: const InitializationSettings(android: androidInit),
      );
      final route = SiqueNotificationRoute.fromPayload(response.payload) ??
          SiqueNotificationRoute.foodLog;
      final snoozeTime = tz.TZDateTime.now(tz.local).add(
        const Duration(minutes: 30),
      );
      await plugin.zonedSchedule(
        id: kNotifSnooze,
        scheduledDate: snoozeTime,
        title: 'Sique reminder',
        body: 'Ready when you are.',
        payload: route.payload,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: _buildDetails(
          channelId: kNotifChannelDailyId,
          actions: const [kNotifActionSnooze30m],
        ),
      );
    } catch (e, st) {
      developer.log(
        'Background snooze scheduling failed',
        name: 'LocalNotificationService',
        error: e,
        stackTrace: st,
      );
    }
    return;
  }

  if (actionId == kNotifActionMarkDayComplete) {
    AppDatabase? db;
    try {
      db = await AppDatabase.open();
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      db.setDayComplete(todayStr, true);
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.cancel(id: kNotifEodWrap);
    } catch (e, st) {
      developer.log(
        'Background mark-day-complete failed',
        name: 'LocalNotificationService',
        error: e,
        stackTrace: st,
      );
    } finally {
      db?.close();
    }
  }
}

bool _tzInitialized = false;

Future<void> _initTimezone() async {
  if (!_tzInitialized) {
    tz_data.initializeTimeZones();
    _tzInitialized = true;
  }
  try {
    final info = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(info.identifier));
  } catch (e, st) {
    developer.log(
      'Falling back to UTC timezone for local notifications',
      name: 'LocalNotificationService',
      error: e,
      stackTrace: st,
    );
  }
}

NotificationDetails _buildDetails({
  required String channelId,
  List<String> actions = const [],
}) {
  final isCheckIn = channelId == kNotifChannelCheckInId;
  final androidActions = <AndroidNotificationAction>[
    for (final id in actions)
      if (id == kNotifActionSnooze30m)
        const AndroidNotificationAction(
          kNotifActionSnooze30m,
          'Snooze 30m',
          showsUserInterface: false,
          cancelNotification: true,
        )
      else if (id == kNotifActionMarkDayComplete)
        const AndroidNotificationAction(
          kNotifActionMarkDayComplete,
          'Mark Day Complete',
          showsUserInterface: false,
          cancelNotification: true,
        ),
  ];

  return NotificationDetails(
    android: AndroidNotificationDetails(
      channelId,
      isCheckIn ? 'Weekly Check-In' : 'Daily Reminders',
      channelDescription: isCheckIn
          ? 'Alerts when your weekly metabolic check-in is ready.'
          : 'Gentle weigh-in, meal, and end-of-day logging reminders.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      icon: 'ic_stat_sique',
      actions: androidActions.isEmpty ? null : androidActions,
    ),
  );
}

/// Real Android implementation backed by `flutter_local_notifications`.
class FlutterLocalNotificationsClient implements NotificationPlatformClient {
  FlutterLocalNotificationsClient([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  bool get _isSupportedPlatform => !kIsWeb && Platform.isAndroid;

  @override
  Future<void> initialize({
    required void Function(String? payload, String? actionId) onResponse,
  }) async {
    if (!_isSupportedPlatform || _initialized) return;
    await _initTimezone();
    const androidInit = AndroidInitializationSettings('ic_stat_sique');
    await _plugin.initialize(
      settings: const InitializationSettings(android: androidInit),
      onDidReceiveNotificationResponse: (response) {
        onResponse(response.payload, response.actionId);
      },
      onDidReceiveBackgroundNotificationResponse:
          siqueNotificationBackgroundHandler,
    );
    _initialized = true;
  }

  @override
  Future<bool> requestPermission() async {
    if (!_isSupportedPlatform) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      return granted ?? false;
    }
    return false;
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    if (!_isSupportedPlatform) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.areNotificationsEnabled() ?? false;
    }
    return false;
  }

  @override
  Future<void> schedule(PlannedNotification notification) async {
    if (!_isSupportedPlatform) return;
    final scheduled = tz.TZDateTime.from(notification.scheduledAt, tz.local);
    await _plugin.zonedSchedule(
      id: notification.id,
      scheduledDate: scheduled,
      title: notification.title,
      body: notification.body,
      payload: notification.route.payload,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: _buildDetails(
        channelId: notification.channelId,
        actions: notification.actions,
      ),
    );
  }

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required String channelId,
    String? payload,
  }) async {
    if (!_isSupportedPlatform) return;
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      payload: payload,
      notificationDetails: _buildDetails(channelId: channelId),
    );
  }

  @override
  Future<void> cancel(int id) async {
    if (!_isSupportedPlatform) return;
    await _plugin.cancel(id: id);
  }

  @override
  Future<void> cancelAll() async {
    if (!_isSupportedPlatform) return;
    await _plugin.cancelAll();
  }

  @override
  Future<SiqueNotificationRoute?> getLaunchRoute() async {
    if (!_isSupportedPlatform) return null;
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return SiqueNotificationRoute.fromPayload(
      details.notificationResponse?.payload,
    );
  }
}

/// High-level service managing permission requests, smart reconciliation,
/// test notifications, and deep-link routing events.
class LocalNotificationService {
  LocalNotificationService({
    NotificationPlatformClient? client,
    void Function(String dateStr)? onMarkDayCompleteForeground,
  })  : _client = client ?? FlutterLocalNotificationsClient(),
        _onMarkDayCompleteForeground = onMarkDayCompleteForeground;

  final NotificationPlatformClient _client;
  final void Function(String dateStr)? _onMarkDayCompleteForeground;
  final StreamController<SiqueNotificationRoute> _routeController =
      StreamController<SiqueNotificationRoute>.broadcast();
  SiqueNotificationRoute? _pendingRoute;
  bool _initialized = false;

  Stream<SiqueNotificationRoute> get routeStream => _routeController.stream;

  SiqueNotificationRoute? consumePendingRoute() {
    final route = _pendingRoute;
    _pendingRoute = null;
    return route;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _client.initialize(onResponse: _handleResponse);
      final launchRoute = await _client.getLaunchRoute();
      if (launchRoute != null) {
        _pendingRoute = launchRoute;
      }
      _initialized = true;
    } catch (e, st) {
      developer.log(
        'LocalNotificationService.initialize failed',
        name: 'LocalNotificationService',
        error: e,
        stackTrace: st,
      );
    }
  }

  void _handleResponse(String? payload, String? actionId) {
    final route = SiqueNotificationRoute.fromPayload(payload);
    if (actionId == kNotifActionSnooze30m) {
      unawaited(
        scheduleSnooze(route ?? SiqueNotificationRoute.foodLog, DateTime.now()),
      );
      return;
    }
    if (actionId == kNotifActionMarkDayComplete) {
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      _onMarkDayCompleteForeground?.call(todayStr);
      unawaited(_client.cancel(kNotifEodWrap));
      return;
    }
    if (route != null) {
      _pendingRoute = route;
      if (!_routeController.isClosed) {
        _routeController.add(route);
      }
    }
  }

  Future<bool> requestPermission() async {
    try {
      await initialize();
      return await _client.requestPermission();
    } catch (e, st) {
      developer.log(
        'requestPermission failed',
        name: 'LocalNotificationService',
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }

  Future<bool> areNotificationsEnabled() async {
    try {
      await initialize();
      return await _client.areNotificationsEnabled();
    } catch (e, st) {
      developer.log(
        'areNotificationsEnabled failed',
        name: 'LocalNotificationService',
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }

  Future<void> scheduleSnooze(
    SiqueNotificationRoute route,
    DateTime now,
  ) async {
    try {
      await initialize();
      await _client.schedule(
        PlannedNotification(
          id: kNotifSnooze,
          scheduledAt: now.add(const Duration(minutes: 30)),
          title: 'Sique reminder',
          body: 'Ready when you are.',
          channelId: kNotifChannelDailyId,
          route: route,
          actions: const [kNotifActionSnooze30m],
        ),
      );
    } catch (e, st) {
      developer.log(
        'scheduleSnooze failed',
        name: 'LocalNotificationService',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<bool> sendTestNotification() async {
    try {
      await initialize();
      await _client.showNow(
        id: kNotifSnooze,
        title: 'Sique reminders are active',
        body: 'You\'ll receive calm, timely nudges only when needed.',
        channelId: kNotifChannelDailyId,
        payload: SiqueNotificationRoute.foodLog.payload,
      );
      return true;
    } catch (e, st) {
      developer.log(
        'sendTestNotification failed',
        name: 'LocalNotificationService',
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }

  Future<void> reconcile({
    required NotificationPreferences prefs,
    required NotificationContextSnapshot snapshot,
    required DateTime now,
  }) async {
    try {
      await initialize();
      if (!prefs.enabled) {
        await _client.cancelAll();
        return;
      }
      final planned = NotificationSchedulePlanner.plan(
        prefs: prefs,
        now: now,
        snapshot: snapshot,
      );
      final activeIds = planned.map((n) => n.id).toSet();
      for (final id in kAllScheduledNotifIds) {
        if (!activeIds.contains(id)) {
          await _client.cancel(id);
        }
      }
      for (final item in planned) {
        await _client.schedule(item);
      }
    } catch (e, st) {
      developer.log(
        'reconcile failed',
        name: 'LocalNotificationService',
        error: e,
        stackTrace: st,
      );
    }
  }

  void dispose() {
    unawaited(_routeController.close());
  }
}
