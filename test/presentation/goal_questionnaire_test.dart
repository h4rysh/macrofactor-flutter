import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/main.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/onboarding/strategy_setup_wizard.dart';
import 'package:sique/presentation/widgets/sique_badge.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.inMemory();
    db.setUserId('usr_test');
    db.setSetting('onboarding_completed', 'true');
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
  });

  tearDown(() {
    db.close();
  });

  Widget createSubject({Widget? child}) {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 12)),
      ],
      child: child ?? const SiqueApp(),
    );
  }

  group('Apple Tactile Card & Bouncy Micro-interactions', () {
    testWidgets('SiqueBouncy animates and triggers callback', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SiqueBouncy(
              onTap: () => tapped = true,
              child: const Text('Bouncy Button'),
            ),
          ),
        ),
      );

      expect(find.text('Bouncy Button'), findsOneWidget);
      await tester.tap(find.text('Bouncy Button'));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });

    testWidgets('SiqueTonalCard and SiqueBadge render correctly', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SiqueTonalCard(
              child: SiqueBadge(
                label: 'FEATURED',
                color: Colors.blue,
                icon: Icons.star,
              ),
            ),
          ),
        ),
      );

      expect(find.text('FEATURED'), findsOneWidget);
      expect(find.byIcon(Icons.star), findsOneWidget);
    });
  });

  group('Strategy Goal Editing Flow via StrategySetupWizard', () {
    testWidgets(
      'Strategy settings Edit Goal & Diet routes directly to StrategySetupWizard',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(450, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        // Navigate to Strategy tab
        await tester.tap(find.text('Strategy').first);
        await tester.pumpAndSettle();

        // Open strategy settings sheet
        expect(
          find.byKey(const Key('strategy_goal_questionnaire_btn')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('strategy_goal_questionnaire_btn')),
        );
        await tester.pumpAndSettle();

        final editGoalBtn = find.byKey(
          const Key('strategy_personalize_goal_btn'),
        );
        await tester.scrollUntilVisible(
          editGoalBtn,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(editGoalBtn);
        await tester.pumpAndSettle();

        // StrategySetupWizard should now be displayed
        expect(find.byType(StrategySetupWizard), findsOneWidget);
      },
    );

    testWidgets(
      'StrategySetupWizard steps through Body Metrics to Goal & Rate cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(450, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          createSubject(child: const MaterialApp(home: StrategySetupWizard())),
        );
        await tester.pumpAndSettle();

        expect(find.byType(StrategySetupWizard), findsOneWidget);
        expect(find.text('Continue'), findsOneWidget);

        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  });
}
