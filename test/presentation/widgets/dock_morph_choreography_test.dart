import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/scaffold_with_nav_bar.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_morph_icon.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase.inMemory();
    db.setSetting('onboarding_completed', 'true');
  });

  tearDown(() {
    db.close();
  });

  Widget buildHarness({
    Size viewport = const Size(390, 844),
    double textScale = 1.0,
    bool disableAnimations = false,
  }) {
    return ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: MediaQuery(
          data: MediaQueryData(
            size: viewport,
            textScaler: TextScaler.linear(textScale),
            disableAnimations: disableAnimations,
          ),
          child: const ScaffoldWithNavBar(),
        ),
      ),
    );
  }

  void configureViewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  bool isTabSelected(WidgetTester tester, String label) {
    final semanticsWidget = tester.widget<Semantics>(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == label,
      ),
    );
    return semanticsWidget.properties.selected ?? false;
  }

  group('Floating dock fluid morph & SiqueMorphIcon choreography', () {
    testWidgets(
      'renders SiqueMorphIcon for all 4 dock tabs and switches cleanly on rapid taps',
      (tester) async {
        configureViewport(tester, const Size(390, 844));
        await tester.pumpWidget(buildHarness());
        await tester.pumpAndSettle();

        expect(find.byType(SiqueMorphIcon), findsNWidgets(4));

        for (final label in const [
          'Dashboard',
          'Strategy',
          'More',
          'Food Log',
        ]) {
          await tester.tap(find.text(label));
          await tester.pump(const Duration(milliseconds: 40));
        }

        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(isTabSelected(tester, 'Food Log'), isTrue);
        expect(find.byIcon(Icons.restaurant_rounded), findsOneWidget);
      },
    );

    testWidgets('zero RenderFlex overflow at 320px width and 1.5x text scale', (
      tester,
    ) async {
      const narrowViewport = Size(320, 640);
      configureViewport(tester, narrowViewport);

      await tester.pumpWidget(
        buildHarness(viewport: narrowViewport, textScale: 1.5),
      );
      await tester.pumpAndSettle();

      for (final label in const ['Dashboard', 'Strategy', 'More', 'Food Log']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(isTabSelected(tester, label), isTrue);
      }

      expect(tester.takeException(), isNull);
    });

    testWidgets('disableAnimations swaps active tab icon instantly', (
      tester,
    ) async {
      configureViewport(tester, const Size(390, 844));
      await tester.pumpWidget(buildHarness(disableAnimations: true));
      await tester.pump();

      await tester.tap(find.text('Dashboard'));
      await tester.pump();

      expect(isTabSelected(tester, 'Dashboard'), isTrue);
      expect(find.byIcon(Icons.grid_view_rounded), findsOneWidget);
      expect(find.byIcon(Icons.grid_view_outlined), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
