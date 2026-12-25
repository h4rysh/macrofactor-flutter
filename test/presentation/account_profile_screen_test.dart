import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/weight_trend_v2.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/domain/models/workout_session.dart';
import 'package:sique/domain/repositories/auth_repository.dart';
import 'package:sique/domain/services/health_sync_adapter.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/account_profile_screen.dart';
import 'package:sique/presentation/widgets/google_account_card.dart';
import 'package:sique/presentation/widgets/health_connect_sync_card.dart';
import 'package:sique/presentation/widgets/physical_stats_summary_card.dart';
import 'package:sique/presentation/widgets/recent_workout_card.dart';
import 'package:sique/presentation/widgets/workout_consistency_tracker.dart';
import 'package:sique/presentation/widgets/workout_stats_hero_grid.dart';

class FakeAuthService implements AuthRepository {
  FakeAuthService({this.currentUser});

  UserAccount? currentUser;
  bool signInCalled = false;
  bool signOutCalled = false;

  @override
  bool get isConfigured => true;

  @override
  Stream<UserAccount?> get authStateChanges => const Stream.empty();

  @override
  Future<UserAccount?> getCurrentUser() async => currentUser;

  @override
  Future<UserAccount> signInWithGoogle() async {
    signInCalled = true;
    return currentUser ??
        UserAccount.fromGoogle(
          googleUserId: 'g_123',
          displayName: 'Test Athlete',
          email: 'test@example.com',
        );
  }

  @override
  Future<void> signOut() async {
    signOutCalled = true;
    currentUser = null;
  }

  @override
  Future<void> deleteAccount() async {
    await signOut();
  }
}

class FakeHealthSyncAdapter implements HealthSyncAdapter {
  bool fetchWorkoutsCalled = false;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<bool> hasPermissions() async => true;

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<List<WorkoutSession>> fetchWorkouts({
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    fetchWorkoutsCalled = true;
    return [];
  }

  @override
  Future<List<ScaleWeightEntry>> fetchWeights({
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    return [];
  }

  @override
  Future<Map<String, ({int steps, String stepSource})>> fetchDailyStepsRange({
    required DateTime startTime,
    required DateTime endTime,
  }) async =>
      const {};
}

void main() {
  late AppDatabase db;
  late FakeAuthService authService;
  late FakeHealthSyncAdapter syncAdapter;

  setUp(() {
    db = AppDatabase.inMemory();
    authService = FakeAuthService();
    syncAdapter = FakeHealthSyncAdapter();
  });

  tearDown(() {
    db.close();
  });

  Widget buildTestableWidget({UserAccount? initialUser}) {
    if (initialUser != null) {
      db.saveAccountSession(initialUser);
      authService.currentUser = initialUser;
    }

    return ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        authRepositoryProvider.overrideWithValue(authService),
        healthSyncAdapterProvider.overrideWithValue(syncAdapter),
      ],
      child: const MaterialApp(
        home: AccountProfileScreen(),
      ),
    );
  }

  void configureViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  group('AccountProfileScreen Widget Tests', () {
    testWidgets(
        'renders focused account card in guest mode without duplicate workout or sync cards',
        (tester) async {
      configureViewport(tester);

      await tester.pumpWidget(buildTestableWidget());
      await tester.pumpAndSettle();

      // App bar and back button
      expect(find.text('Account & Profile'), findsOneWidget);
      expect(find.byKey(const Key('profile_back_btn')), findsOneWidget);

      // Account card present; duplicate workout/stats/health-connect cards removed
      expect(find.byType(GoogleAccountCard), findsOneWidget);
      expect(find.byType(WorkoutStatsHeroGrid), findsNothing);
      expect(find.byType(WorkoutConsistencyTracker), findsNothing);
      expect(find.byType(RecentWorkoutsFeed), findsNothing);
      expect(find.byType(PhysicalStatsSummaryCard), findsNothing);
      expect(find.byType(HealthConnectSyncCard), findsNothing);

      // Guest mode card contents
      expect(find.byKey(const Key('profile_sign_in_btn')), findsOneWidget);
      expect(find.text('Sign in with Google'), findsOneWidget);
      expect(find.text('Guest Athlete'), findsOneWidget);
      expect(
          find.byKey(const Key('profile_health_connect_toggle')), findsNothing);
    });

    testWidgets('renders authenticated state and handles Sign Out action',
        (tester) async {
      configureViewport(tester);

      final authedUser = UserAccount.fromGoogle(
        googleUserId: 'google_789',
        displayName: 'Dev Sharma',
        email: 'dev.sharma@example.com',
        healthConnectEnabled: true,
      );

      await tester.pumpWidget(buildTestableWidget(initialUser: authedUser));
      await tester.pumpAndSettle();

      // Display name and email (Cloud Sync row intentionally removed)
      expect(find.text('Dev Sharma'), findsOneWidget);
      expect(find.text('dev.sharma@example.com'), findsOneWidget);
      expect(find.text('Cloud Sync'), findsNothing);

      // Sign out button should be visible
      expect(find.byKey(const Key('profile_sign_out_btn')), findsOneWidget);

      // Tap Sign Out button
      await tester.tap(find.byKey(const Key('profile_sign_out_btn')));
      await tester.pumpAndSettle();

      // Confirm sign out in dialog
      await tester.tap(find.widgetWithText(TextButton, 'Sign Out'));
      await tester.pumpAndSettle();

      expect(authService.signOutCalled, isTrue);
    });

    testWidgets('demo profile button is not present on account screen',
        (tester) async {
      configureViewport(tester);

      await tester.pumpWidget(buildTestableWidget());
      await tester.pumpAndSettle();

      expect(find.text('Guest Athlete'), findsOneWidget);
      expect(find.byKey(const Key('profile_demo_sign_in_btn')), findsNothing);
    });
  });
}
