import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/main.dart';
import 'package:sique/presentation/providers/app_providers.dart';

void main() {
  testWidgets(
    'App root initializes without errors and routes to Welcome on fresh launch',
    (WidgetTester tester) async {
      final db = AppDatabase.inMemory();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: const SiqueApp(),
        ),
      );

      await tester.pumpAndSettle();

      // Fresh install routes to WelcomeScreen
      expect(find.text('Smarter Nutrition.\nZero Guilt.'), findsOneWidget);
      expect(find.text('Build my strategy — 2 min'), findsOneWidget);

      db.close();
    },
  );

  testWidgets(
    'App root loads Dashboard directly when onboarding is completed',
    (WidgetTester tester) async {
      final db = AppDatabase.inMemory();
      final now = DateTime(2026, 12, 12);
      db.saveAccountSession(
        UserAccount(
          id: 'usr_test',
          googleUserId: 'gid_test',
          displayName: 'Test Athlete',
          email: 'test@sique.app',
          createdAt: now,
          updatedAt: now,
          isAuthenticated: true,
        ),
      );
      db.setUserId('usr_test');
      db.setSetting('onboarding_completed', 'true');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: const SiqueApp(),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Today'), findsOneWidget);

      db.close();
    },
  );
}
