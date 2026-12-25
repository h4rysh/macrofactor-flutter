import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/services/local_notification_service.dart';
import 'package:sique/domain/services/notification_schedule_planner.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/more_screen.dart';
import 'package:sique/presentation/screens/notifications_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';

class _FakeNotificationClient implements NotificationPlatformClient {
  _FakeNotificationClient({this.permissionResult = true});

  bool permissionResult;
  int requestPermissionCalls = 0;
  int cancelAllCalls = 0;
  final List<PlannedNotification> scheduled = [];
  final List<String> shownTitles = [];

  @override
  Future<bool> areNotificationsEnabled() async => permissionResult;

  @override
  Future<void> cancel(int id) async {
    scheduled.removeWhere((n) => n.id == id);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
    scheduled.clear();
  }

  @override
  Future<SiqueNotificationRoute?> getLaunchRoute() async => null;

  @override
  Future<void> initialize({
    required void Function(String? payload, String? actionId) onResponse,
  }) async {}

  @override
  Future<bool> requestPermission() async {
    requestPermissionCalls++;
    return permissionResult;
  }

  @override
  Future<void> schedule(PlannedNotification notification) async {
    scheduled.removeWhere((n) => n.id == notification.id);
    scheduled.add(notification);
  }

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required String channelId,
    String? payload,
  }) async {
    shownTitles.add(title);
  }
}

void main() {
  Widget buildApp({
    required AppDatabase db,
    required _FakeNotificationClient fakeClient,
    required Widget home,
  }) {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 28, 6, 30)),
        notificationServiceProvider.overrideWithValue(
          LocalNotificationService(client: fakeClient),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: home,
      ),
    );
  }

  testWidgets('NotificationsScreen starts off, enables on grant, sends test',
      (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final fake = _FakeNotificationClient(permissionResult: true);

    await tester.pumpWidget(
      buildApp(db: db, fakeClient: fake, home: const NotificationsScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Enable Reminders'), findsOneWidget);
    expect(find.byKey(const Key('notif_send_test_btn')), findsNothing);

    await tester.tap(find.byKey(const Key('notif_master_switch')));
    await tester.pumpAndSettle();

    expect(fake.requestPermissionCalls, 1);
    expect(fake.scheduled, isNotEmpty);
    expect(find.textContaining('6 active'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('notif_send_test_btn')),
      250,
    );
    await tester.tap(find.byKey(const Key('notif_send_test_btn')));
    await tester.pumpAndSettle();

    expect(fake.shownTitles, contains('Sique reminders are active'));
  });

  testWidgets('NotificationsScreen stays off and shows snackbar when denied',
      (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final fake = _FakeNotificationClient(permissionResult: false);

    await tester.pumpWidget(
      buildApp(db: db, fakeClient: fake, home: const NotificationsScreen()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('notif_master_switch')));
    await tester.pumpAndSettle();

    expect(fake.requestPermissionCalls, 1);
    expect(fake.scheduled, isEmpty);
    expect(find.byKey(const Key('notif_send_test_btn')), findsNothing);
    expect(
      find.textContaining('Notification permission denied'),
      findsOneWidget,
    );
  });

  testWidgets('MoreScreen displays Notifications row and navigates cleanly',
      (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final fake = _FakeNotificationClient(permissionResult: true);

    await tester.pumpWidget(
      buildApp(db: db, fakeClient: fake, home: const MoreScreen()),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Notifications'), 250);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);

    await tester.tap(find.text('Notifications'));
    await tester.pumpAndSettle();

    expect(find.byType(NotificationsScreen), findsOneWidget);
  });
}
