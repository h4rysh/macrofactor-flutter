import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/repositories/firebase_auth_repository.dart';
import 'package:sique/domain/legal/legal_copy.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/about_screen.dart';
import 'package:sique/presentation/screens/onboarding/auth_gate_screen.dart';
import 'package:sique/presentation/screens/quick_actions_sheet.dart';
import 'package:sique/presentation/widgets/auth_legal_footer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase.inMemory();
  });

  tearDown(() {
    db.close();
  });

  group('Legal Copy Single Source of Truth & Privacy Policy (AUD-01, AUD-03)',
      () {
    test('LegalCopy contains required FBE & SQLite sandboxing privacy copy',
        () {
      expect(LegalCopy.privacyPolicyTitle, equals('Privacy Policy'));
      expect(
        LegalCopy.privacyPolicyText,
        contains(
            'private SQLite database protected by Android application sandboxing'),
      );
      expect(
        LegalCopy.privacyPolicyText,
        contains('hardware-backed File-Based Encryption (FBE)'),
      );
      expect(LegalCopy.medicalDisclaimerTitle, equals('Medical Disclaimer'));
      expect(LegalCopy.termsTitle, equals('Terms of Service'));
    });

    testWidgets('AuthLegalFooter shows Privacy Policy dialog with FBE copy',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: AuthLegalFooter()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('auth_privacy_policy_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(LegalCopy.privacyPolicyTitle),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('hardware-backed File-Based Encryption (FBE)'),
        findsOneWidget,
      );

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  group('About Screen Metabolic Copy & Clean-Room Purge (AUD-02, AUD-08)', () {
    testWidgets(
        'AboutScreen renders Bayesian Adaptive Science instead of black-box reverse engineering',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: AboutScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Adaptive Nutrition Science'), findsOneWidget);
      expect(find.text('Clean-Room Architecture'), findsNothing);
      expect(find.textContaining('behavioral black-box reverse engineering'),
          findsNothing);
      expect(
        find.textContaining('real weight trends and food logs'),
        findsOneWidget,
      );
    });
  });

  group('Quick Actions Sheet Bento (Stitch v2)', () {
    testWidgets('QuickActionsSheet renders wired 2x2 bento action tiles',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: QuickActionsSheet(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Quick Actions'), findsOneWidget);
      expect(find.text('Search Food'), findsOneWidget);
      expect(find.text('Scan Barcode'), findsOneWidget);
      expect(find.text('Quick Add Macros'), findsOneWidget);
      expect(find.text('Log Scale Weight'), findsOneWidget);
    });
  });

  group('Sync Copy & Account Renaming (AUD-07, AUD-09)', () {
    testWidgets(
        'AuthGateScreen renamed to Account & Device Data with honest sync copy',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: const MaterialApp(
            home: AuthGateScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Account & Device Data'), findsOneWidget);
      expect(find.text('Account & Cloud Sync'), findsNothing);
      expect(
        find.textContaining('Syncs automatically when you open Sique.'),
        findsOneWidget,
      );
    });
  });

  group('Streamlined Auth Enforcement (AUD-22)', () {
    test(
        'FirebaseAuthRepository reports unconfigured when Firebase not initialized',
        () {
      final repo = FirebaseAuthRepository(db: db, isConfigured: false);
      expect(repo.isConfigured, isFalse);
    });
  });

  group('Health Connect Privacy & Manifest Alignment (Task 1.4)', () {
    test('AndroidManifest.xml does not declare READ_SLEEP permission', () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(
        manifest,
        isNot(contains('android.permission.health.READ_SLEEP')),
      );
      expect(manifest, contains('android.permission.health.READ_WEIGHT'));
      expect(manifest, contains('android.permission.health.READ_STEPS'));
      expect(manifest, contains('android.permission.health.READ_EXERCISE'));
    });

    test('docs/PRIVACY.md discloses Workouts, Weight, Steps and excludes Sleep',
        () {
      final privacyDoc = File('docs/PRIVACY.md').readAsStringSync();
      final lower = privacyDoc.toLowerCase();
      expect(lower, contains('exercise'));
      expect(lower, contains('weight'));
      expect(lower, contains('steps'));
      expect(lower,
          contains('does **not** request permission for or read **sleep**'));
    });

    test(
        'LegalCopy.privacyPolicyText discloses Health Connect scopes without sleep',
        () {
      final lower = LegalCopy.privacyPolicyText.toLowerCase();
      expect(lower, contains('health connect'));
      expect(lower, contains('step'));
      expect(lower, contains('weight'));
      expect(lower, contains('workout'));
      expect(lower, contains('does not read sleep'));
    });
  });
}
