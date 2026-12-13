import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_celebration.dart';
import 'package:sique/presentation/widgets/sique_illustrations.dart';

void main() {
  for (final entry in <String, ThemeData>{
    'light': AppTheme.lightTheme,
    'dark': AppTheme.darkTheme,
  }.entries) {
    final themeName = entry.key;
    final theme = entry.value;

    group('Sique Flagship Craft ($themeName theme)', () {
      testWidgets('renders all 4 geometric illustrations cleanly',
          (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(
              body: Column(
                children: [
                  SiquePlateIllustration(),
                  SiqueTrendWaveIllustration(),
                  SiqueMetabolicOrbIllustration(),
                  SiqueTrophyRingIllustration(),
                ],
              ),
            ),
          ),
        );

        expect(find.byType(SiquePlateIllustration), findsOneWidget);
        expect(find.byType(SiqueTrendWaveIllustration), findsOneWidget);
        expect(find.byType(SiqueMetabolicOrbIllustration), findsOneWidget);
        expect(find.byType(SiqueTrophyRingIllustration), findsOneWidget);
      });

      testWidgets('SiqueSparkleBurst renders with normal animations',
          (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(
              body: Center(child: SiqueSparkleBurst()),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(SiqueSparkleBurst), findsOneWidget);
        await tester.pumpAndSettle();
      });

      testWidgets('SiqueSparkleBurst honors disableAnimations: true',
          (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: Scaffold(
                body: Center(child: SiqueSparkleBurst()),
              ),
            ),
          ),
        );

        expect(find.byType(SiqueSparkleBurst), findsOneWidget);
      });

      testWidgets('SiqueEndOfDayWrapCard renders tabular continuity summary',
          (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: SiqueEndOfDayWrapCard(
                  consumedCalories: 2100,
                  targetCalories: 2200,
                  consumedProtein: 165,
                  targetProtein: 170,
                ),
              ),
            ),
          ),
        );

        expect(find.text('Day logged with consistency'), findsOneWidget);
        expect(find.textContaining('2100 kcal (95%)'), findsOneWidget);
        expect(find.textContaining('165g protein (97%)'), findsOneWidget);
      });
    });
  }
}
