import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/weight_trend_v2.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_container_route.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/strategy/metabolic_analytics_sheet.dart';
import 'package:sique/presentation/widgets/weight_trend_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SiqueContainerRoute', () {
    testWidgets('morphs from valid sourceRect and pops cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    SiqueContainerRoute<void>(
                      sourceRect: const Rect.fromLTWH(40, 200, 120, 48),
                      sourceBorderRadius: BorderRadius.circular(24),
                      builder: (_) => const Scaffold(
                        body: Center(child: Text('Destination')),
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Destination'), findsOneWidget);
      expect(find.byType(Positioned), findsWidgets);
      expect(find.byType(ClipRRect), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.pumpAndSettle();
      expect(find.text('Destination'), findsOneWidget);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      await tester.pumpAndSettle();
      expect(find.text('Destination'), findsNothing);
      expect(find.text('Open'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('falls back safely when sourceRect is null or zero-sized', (
      tester,
    ) async {
      for (final rect in <Rect?>[null, Rect.zero]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      SiqueContainerRoute<void>(
                        sourceRect: rect,
                        builder: (_) => const Scaffold(
                          body: Center(child: Text('Fallback Destination')),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.takeException(), isNull);

        await tester.pumpAndSettle();
        expect(find.text('Fallback Destination'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pop();
        await tester.pumpAndSettle();
        expect(find.text('Fallback Destination'), findsNothing);
      }
    });

    testWidgets('mid-flight pop reverses smoothly without snap discontinuity', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    SiqueContainerRoute<void>(
                      sourceRect: const Rect.fromLTWH(40, 200, 120, 48),
                      sourceBorderRadius: BorderRadius.circular(24),
                      builder: (_) => const Scaffold(
                        body: Center(child: Text('MidFlight Destination')),
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 170));

      final positionedBeforePop = tester.widget<Positioned>(
        find
            .ancestor(
              of: find.text('MidFlight Destination'),
              matching: find.byType(Positioned),
            )
            .first,
      );
      final leftBeforePop = positionedBeforePop.left!;

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await tester.pump();

      final positionedAfterPop = tester.widget<Positioned>(
        find
            .ancestor(
              of: find.text('MidFlight Destination'),
              matching: find.byType(Positioned),
            )
            .first,
      );
      expect((positionedAfterPop.left! - leftBeforePop).abs(), lessThan(2.0));
      expect(tester.takeException(), isNull);

      await tester.pumpAndSettle();
      expect(find.text('MidFlight Destination'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('disableAnimations skips container morph', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    SiqueContainerRoute<void>(
                      sourceRect: const Rect.fromLTWH(40, 200, 120, 48),
                      builder: (_) => const Scaffold(
                        body: Center(child: Text('Instant Destination')),
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Instant Destination'), findsOneWidget);
      expect(find.byType(OverflowBox), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('MetabolicAnalyticsSheet.route', () {
    late AppDatabase db;
    final now = DateTime(2026, 4, 15, 12, 0);

    setUp(() {
      db = AppDatabase.inMemory();
    });

    tearDown(() {
      db.close();
    });

    testWidgets(
      'renders full-screen Scaffold with back button and no grabber, and pops on back tap',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              clockProvider.overrideWithValue(() => now),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MetabolicAnalyticsSheet.route(
                          sourceRect: const Rect.fromLTWH(16, 200, 160, 168),
                        ),
                      );
                    },
                    child: const Text('Open Analytics'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Analytics'));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
        expect(find.byType(SiqueSheetGrabber), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
        expect(find.text('Open Analytics'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Verify default sheet mode still renders SiqueSheetGrabber.
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              clockProvider.overrideWithValue(() => now),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const Scaffold(body: MetabolicAnalyticsSheet()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(SiqueSheetGrabber), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders cleanly at 320px width and 2.0x text scale with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              clockProvider.overrideWithValue(() => now),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2.0)),
                child: child!,
              ),
              home: const MetabolicAnalyticsSheet(isFullScreen: true),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
        expect(find.text('Based on weight & intake trend'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('WeightTrendCard compact tap routing', () {
    testWidgets(
      'calls onAnalyticsTap when weight exists and onLogWeightTap when empty',
      (tester) async {
        var logWeightCalls = 0;
        var analyticsCalls = 0;
        final point = WeightTrendPoint(
          date: DateTime(2026, 4, 15),
          scaleWeightKg: 74.2,
          trendWeightKg: 74.0,
          noiseMinKg: 73.5,
          noiseMaxKg: 74.5,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: WeightTrendCard(
                latestTrendPoint: point,
                trendSeries: [point],
                compact: true,
                onLogWeightTap: () => logWeightCalls++,
                onAnalyticsTap: () => analyticsCalls++,
              ),
            ),
          ),
        );
        await tester.tap(find.byType(WeightTrendCard));
        await tester.pump();
        expect(analyticsCalls, 1);
        expect(logWeightCalls, 0);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: WeightTrendCard(
                latestTrendPoint: null,
                compact: true,
                onLogWeightTap: () => logWeightCalls++,
                onAnalyticsTap: () => analyticsCalls++,
              ),
            ),
          ),
        );
        await tester.tap(find.byType(WeightTrendCard));
        await tester.pump();
        expect(analyticsCalls, 1);
        expect(logWeightCalls, 1);
      },
    );
  });
}
