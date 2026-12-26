import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/food/barcode_reticle_overlay.dart';
import 'package:sique/presentation/widgets/sique_lottie.dart';

void main() {
  testWidgets('SiqueLottie renders safely under reduced motion without stall', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: Center(
              child: SiqueLottie(
                assetPath: SiqueLottie.emptyPlatePulse,
                size: 72,
                repeat: true,
                fallback: Icon(Icons.restaurant_rounded, size: 48),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SiqueLottie), findsOneWidget);
  });

  testWidgets(
    'SiqueLottie exposes image semantics when semanticLabel provided',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: Center(
              child: SiqueLottie(
                assetPath: SiqueLottie.checkinCalibrated,
                size: 48,
                semanticLabel: 'Check-in calibrated',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Check-in calibrated'), findsOneWidget);
    },
  );

  testWidgets('BarcodeReticleOverlay renders scanning and detected states', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: SizedBox(
            width: 300,
            height: 185,
            child: BarcodeReticleOverlay(detected: false),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BarcodeReticleOverlay), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: SizedBox(
            width: 300,
            height: 185,
            child: BarcodeReticleOverlay(detected: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BarcodeReticleOverlay), findsOneWidget);
  });
}
