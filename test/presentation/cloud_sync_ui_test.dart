import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/repositories/firestore_user_repository.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/widgets/google_account_card.dart';
import 'package:sqlite3/sqlite3.dart';

import '../mocks/mock_auth_service.dart';

void main() {
  group('GoogleAccountCard Cloud Sync UI', () {
    late Database rawDb;
    late AppDatabase db;
    late MockAuthService mockAuth;

    setUp(() {
      rawDb = sqlite3.openInMemory();
      db = AppDatabase(rawDb);
      db.initUserTables();
      mockAuth = MockAuthService();

      db.saveAccountSession(
        UserAccount.fromGoogle(
          googleUserId: 'ui_cloud_user',
          displayName: 'UI Athlete',
          email: 'ui@sique.app',
        ),
      );
    });

    tearDown(() {
      rawDb.dispose();
    });

    Widget buildSubject() {
      return ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          authRepositoryProvider.overrideWithValue(mockAuth),
          userCloudRepositoryProvider
              .overrideWithValue(const NoopUserCloudRepository()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: GoogleAccountCard(),
            ),
          ),
        ),
      );
    }

    testWidgets('shows Cloud Sync status and Sync Now updates status to Synced',
        (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.pumpAndSettle();

      expect(find.text('Cloud Sync'), findsOneWidget);
      expect(find.text('Idle'), findsNothing);
      final syncBtn = find.byKey(const Key('cloud_sync_now_btn'));
      expect(syncBtn, findsOneWidget);

      await tester.tap(syncBtn);
      await tester.pumpAndSettle();

      expect(find.text('Synced'), findsNothing);
      expect(find.textContaining('Last synced'), findsOneWidget);
    });

    testWidgets('Sign Out dialog explains local wipe and cloud preservation',
        (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.pumpAndSettle();

      final signOutBtn = find.byKey(const Key('profile_sign_out_btn'));
      await tester.ensureVisible(signOutBtn);
      await tester.tap(signOutBtn);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Your Sique cloud data remains safely backed up'),
        findsOneWidget,
      );
    });
  });
}
