import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/main.dart';
import 'package:sique/presentation/providers/app_providers.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.inMemory();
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
  });

  tearDown(() {
    db.close();
  });

  testWidgets('SiqueApp loads dashboard and renders core adherence-neutral UI', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(450, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const SiqueApp(),
      ),
    );

    await tester.pumpAndSettle();

    // The app starts on Food Log screen (Index 1) as reconstructed from Sique
    expect(find.text('Today'), findsOneWidget);

    // Switch to Dashboard tab (Index 0)
    await tester.tap(find.text('Dashboard').first);
    await tester.pumpAndSettle();

    // Verify Brand / Screen Header
    expect(find.text('Dashboard'), findsWidgets);

    // Verify Core Dynamic Algorithm Cards
    expect(find.text('Energy Expenditure'), findsOneWidget);

    // Scroll until Weight Trend and Energy Balance are visible
    await tester.scrollUntilVisible(
      find.text('Weight Trend'),
      200.0,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Weight Trend'), findsOneWidget);
    expect(find.text('Energy Balance'), findsOneWidget);

    // Verify single primary Quick Action CTA (Log Weight / Quick Add live in center '+' FAB)
    expect(find.text('Log Food'), findsOneWidget);
    expect(find.text('Log Weight'), findsNothing);
    expect(find.text('Quick Add'), findsNothing);
  });

  testWidgets(
    'Tapping FAB opens Quick Log bottom sheet with meal and weight actions',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(450, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: const SiqueApp(),
        ),
      );

      await tester.pumpAndSettle();

      // Tap the centered FAB (+) in bottom nav bar
      await tester.tap(find.byKey(const Key('center_action_fab')));
      await tester.pumpAndSettle();

      // Verify Quick Actions Sheet contents
      expect(find.text('Quick Actions'), findsOneWidget);
      expect(find.text('Search Food'), findsOneWidget);
      expect(find.text('Scan Barcode'), findsOneWidget);
      expect(find.text('Log Scale Weight'), findsOneWidget);
      expect(find.text('Quick Add Macros'), findsOneWidget);
    },
  );

  testWidgets(
    'Switching bottom nav tabs toggles between Dashboard and Strategy',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: const SiqueApp(),
        ),
      );

      await tester.pumpAndSettle();

      // Strategy icon is Icons.hub_outlined (authentic Sique 3 interconnected nodes)
      final strategyIcon = find.byIcon(Icons.hub_outlined);
      expect(strategyIcon, findsOneWidget);

      await tester.tap(strategyIcon);
      await tester.pumpAndSettle();

      // Verify Strategy screen is displayed
      expect(find.text('Strategy'), findsWidgets);
      expect(find.text('Adaptive Burn'), findsOneWidget);
      expect(find.textContaining('kcal / day'), findsWidgets);
      expect(find.textContaining('g P ·'), findsWidgets);
    },
  );
}
