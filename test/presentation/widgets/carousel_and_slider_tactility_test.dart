import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/expenditure_settings_screen.dart';
import 'package:sique/presentation/screens/profile_targets/calorie_target_card.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/date_carousel_ribbon.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  UserProfile buildTestProfile({
    double baselineExpenditureKcal = 2200.0,
    double? customCalories,
    ProgramMode programMode = ProgramMode.coached,
  }) {
    return UserProfile(
      id: 'u1',
      name: 'Alex',
      heightCm: 175,
      age: 30,
      isMale: true,
      currentWeightKg: 75,
      targetWeightKg: 75,
      goalType: GoalType.maintenance,
      weeklyRateOfChangePct: 0,
      proteinPreference: ProteinPreference.moderate,
      programMode: programMode,
      baselineExpenditureKcal: baselineExpenditureKcal,
      calorieFloor: 1200,
      customCalories: customCalories,
    );
  }

  List<String> captureHaptics(WidgetTester tester) {
    final haptics = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments?.toString() ?? '');
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });
    return haptics;
  }

  double currentThumbRadius(WidgetTester tester) {
    final sliderTheme = tester.widget<SliderTheme>(
      find
          .ancestor(of: find.byType(Slider), matching: find.byType(SliderTheme))
          .first,
    );
    final shape = sliderTheme.data.thumbShape as RoundSliderThumbShape;
    return shape.enabledThumbRadius;
  }

  group('DateCarouselRibbon fluid pill selection', () {
    testWidgets(
      'selects a new day cleanly and scales/styles the active badge with AppMotion.fluidPill',
      (tester) async {
        final now = DateTime(2026, 5, 10);
        final tomorrow = DateTime(2026, 5, 11);
        final loggedDates = {
          DateFormat('yyyy-MM-dd').format(now),
          DateFormat('yyyy-MM-dd').format(tomorrow),
        };
        var selected = now;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  return DateCarouselRibbon(
                    selectedDate: selected,
                    now: now,
                    loggedDates: loggedDates,
                    onDateSelected: (day) => setState(() => selected = day),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Today'), findsOneWidget);

        final selectedKey = ValueKey('day_${now.year}_${now.month}_${now.day}');
        final tomorrowKey = ValueKey(
          'day_${tomorrow.year}_${tomorrow.month}_${tomorrow.day}',
        );

        // Tap target height >= 48dp preserved.
        expect(
          tester.getSize(find.byKey(tomorrowKey)).height,
          greaterThanOrEqualTo(48.0),
        );

        // Active badge uses AppMotion.fluidPill and subtle 1.04 scale pop.
        final activeScaleBefore = tester.widget<AnimatedScale>(
          find.descendant(
            of: find.byKey(selectedKey),
            matching: find.byType(AnimatedScale),
          ),
        );
        expect(activeScaleBefore.scale, 1.04);
        expect(activeScaleBefore.curve, AppMotion.fluidPill);
        expect(activeScaleBefore.duration, AppMotion.micro);

        final activeContainerBefore = tester.widget<AnimatedContainer>(
          find.descendant(
            of: find.byKey(selectedKey),
            matching: find.byType(AnimatedContainer),
          ),
        );
        expect(activeContainerBefore.curve, AppMotion.fluidPill);

        // Logged-date indicator dot remains rendered for logged dates.
        final dotFinder = find.descendant(
          of: find.byKey(selectedKey),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.constraints?.maxWidth == 4.5 &&
                w.constraints?.maxHeight == 4.5,
          ),
        );
        expect(dotFinder, findsOneWidget);

        // Tap tomorrow and verify clean transition.
        await tester.tap(find.byKey(tomorrowKey));
        await tester.pumpAndSettle();

        expect(selected, tomorrow);
        expect(find.text('Tomorrow'), findsOneWidget);

        final tomorrowSemantics = tester.widget<Semantics>(
          find
              .descendant(
                of: find.byKey(tomorrowKey),
                matching: find.byWidgetPredicate(
                  (w) =>
                      w is Semantics &&
                      w.properties.button == true &&
                      w.properties.selected != null,
                ),
              )
              .first,
        );
        expect(tomorrowSemantics.properties.selected, isTrue);

        final activeScaleAfter = tester.widget<AnimatedScale>(
          find.descendant(
            of: find.byKey(tomorrowKey),
            matching: find.byType(AnimatedScale),
          ),
        );
        expect(activeScaleAfter.scale, 1.04);
        expect(activeScaleAfter.curve, AppMotion.fluidPill);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'snaps active day selection immediately under disableAnimations',
      (tester) async {
        final now = DateTime(2026, 5, 10);
        final tomorrow = DateTime(2026, 5, 11);
        var selected = now;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(390, 844),
                disableAnimations: true,
              ),
              child: Scaffold(
                body: StatefulBuilder(
                  builder: (context, setState) {
                    return DateCarouselRibbon(
                      selectedDate: selected,
                      now: now,
                      onDateSelected: (day) => setState(() => selected = day),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final tomorrowKey = ValueKey(
          'day_${tomorrow.year}_${tomorrow.month}_${tomorrow.day}',
        );
        final initialScale = tester.widget<AnimatedScale>(
          find.descendant(
            of: find.byKey(tomorrowKey),
            matching: find.byType(AnimatedScale),
          ),
        );
        expect(initialScale.duration, Duration.zero);
        expect(initialScale.scale, 1.0);

        await tester.tap(find.byKey(tomorrowKey));
        await tester.pump();

        expect(selected, tomorrow);
        expect(find.text('Tomorrow'), findsOneWidget);

        final snappedContainer = tester.widget<AnimatedContainer>(
          find.descendant(
            of: find.byKey(tomorrowKey),
            matching: find.byType(AnimatedContainer),
          ),
        );
        expect(snappedContainer.duration, Duration.zero);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('CalorieTargetCard elastic slider thumb feedback', () {
    testWidgets(
      'thumb expands on drag start and settles back on drag end while persisting calories',
      (tester) async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        db.setUserId('u1');
        db.saveUserProfile(buildTestProfile());

        final haptics = captureHaptics(tester);

        final container = ProviderContainer(
          overrides: [databaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        const target = MacroTarget(
          calories: 2200,
          proteinGrams: 165,
          carbsGrams: 220,
          fatGrams: 73,
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) {
                    final profile = ref.watch(userProfileProvider);
                    return CalorieTargetCard(
                      profile: profile,
                      expenditureKcal: 2200,
                      target: target,
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(currentThumbRadius(tester), closeTo(9.5, 0.01));

        final sliderFinder = find.byType(Slider);
        final sliderCenter = tester.getCenter(sliderFinder);
        final gesture = await tester.startGesture(sliderCenter);
        await tester.pump();
        await gesture.moveBy(const Offset(50, 0));
        await tester.pump(AppMotion.micro);
        await tester.pump();

        expect(currentThumbRadius(tester), closeTo(11.5, 0.01));
        expect(haptics, isNotEmpty);

        await gesture.up();
        await tester.pumpAndSettle();

        expect(currentThumbRadius(tester), closeTo(9.5, 0.01));

        final persisted = container.read(userProfileProvider);
        expect(persisted.programMode, ProgramMode.manual);
        expect(persisted.customCalories, isNotNull);
        expect(persisted.customCalories, isNot(2200.0));
      },
    );
  });

  group('ExpenditureSettingsScreen baseline slider elastic thumb feedback', () {
    testWidgets(
      'baseline slider thumb expands on drag start and settles back on drag end while persisting baseline',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        db.setUserId('athlete_1');
        db.saveUserProfile(buildTestProfile(baselineExpenditureKcal: 2200.0));

        final haptics = captureHaptics(tester);

        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => DateTime(2026, 5, 22)),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const ExpenditureSettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(currentThumbRadius(tester), closeTo(9.5, 0.01));

        final sliderFinder = find.byType(Slider);
        final sliderCenter = tester.getCenter(sliderFinder);
        final gesture = await tester.startGesture(sliderCenter);
        await tester.pump();
        await gesture.moveBy(const Offset(60, 0));
        await tester.pump(AppMotion.micro);
        await tester.pump();

        expect(currentThumbRadius(tester), closeTo(11.5, 0.01));
        expect(haptics, isNotEmpty);

        await gesture.up();
        await tester.pumpAndSettle();

        expect(currentThumbRadius(tester), closeTo(9.5, 0.01));

        final persisted = container.read(userProfileProvider);
        expect(persisted.baselineExpenditureKcal, isNot(2200.0));
      },
    );
  });
}
