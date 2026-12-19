import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/onboarding/auth_gate_screen.dart';
import 'package:sique/presentation/screens/onboarding/onboarding_coordinator.dart';
import 'package:sique/presentation/screens/onboarding/onboarding_flow_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';

void main() {
  testWidgets(
      'OnboardingCoordinator treats savedStep >= 7 as completed onboarding',
      (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    db.setSetting('onboarding_step', '7');
    db.setSetting('onboarding_completed', 'false');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const OnboardingCoordinator(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingFlowScreen), findsNothing);
    expect(find.byType(AuthGateScreen), findsOneWidget);
  });

  testWidgets('OnboardingCoordinator routes savedStep 3 into OnboardingFlow',
      (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    db.setSetting('onboarding_step', '3');
    db.setSetting('onboarding_completed', 'false');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const OnboardingCoordinator(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingFlowScreen), findsOneWidget);
  });
}
