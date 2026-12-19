import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/profile_targets/calorie_target_card.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/body_measurements_sheet.dart';
import 'package:sique/presentation/widgets/food/sique_math_keyboard.dart';

void main() {
  testWidgets('CalorieTargetCard floor label matches Slider min 1,000 kcal',
      (tester) async {
    const profile = UserProfile(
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
      programMode: ProgramMode.coached,
      baselineExpenditureKcal: 2000,
      calorieFloor: 1200,
    );
    const target = MacroTarget(
      calories: 2000,
      proteinGrams: 150,
      carbsGrams: 200,
      fatGrams: 67,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => CalorieTargetCard(
                ref: ref,
                profile: profile,
                expenditureKcal: 2000,
                target: target,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1,000 kcal'), findsOneWidget);
    expect(find.text('1,200 kcal'), findsNothing);
    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.min, 1000.0);
  });

  testWidgets('SiqueMathKeyboardBar evaluates expression and emits haptics',
      (tester) async {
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

    final controller = TextEditingController(text: '100+50');
    addTearDown(controller.dispose);
    double? lastEval;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SiqueMathKeyboardBar(
            controller: controller,
            onEvaluated: (v) => lastEval = v,
          ),
        ),
      ),
    );

    await tester.tap(find.text('='));
    await tester.pumpAndSettle();

    expect(controller.text, '150');
    expect(lastEval, 150.0);
    expect(haptics, isNotEmpty);

    // Invalid expression should keep text and still emit warning feedback
    controller.text = 'abc';
    haptics.clear();
    await tester.tap(find.text('='));
    await tester.pumpAndSettle();
    expect(controller.text, 'abc');
    expect(haptics, isNotEmpty);
  });

  testWidgets('BodyMeasurementsSheet flags out-of-range input instead of drop',
      (tester) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: BodyMeasurementsSheet(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final waistField = find.byType(TextField).first;
    await tester.enterText(waistField, '999');
    await tester.tap(find.textContaining('Save'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Waist (30–250 cm)'), findsOneWidget);
  });
}
