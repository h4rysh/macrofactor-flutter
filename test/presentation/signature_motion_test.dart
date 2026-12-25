import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/macro_gauge_ring.dart';
import 'package:sique/presentation/widgets/sique_celebration.dart';
import 'package:sique/presentation/widgets/sique_rolling_digits.dart';
import 'package:sique/presentation/widgets/timeline_food_card.dart';

Widget _wrap(Widget child, {bool disableAnimations = false}) {
  return MaterialApp(
    theme: AppTheme.darkTheme,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  group('SiqueRollingDigits', () {
    testWidgets('renders exact text at rest and settles after increase',
        (tester) async {
      await tester.pumpWidget(
        _wrap(const SiqueRollingDigits(text: '1,250 left', numericValue: 1250)),
      );
      expect(find.text('1,250 left'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(const SiqueRollingDigits(text: '1,380 left', numericValue: 1380)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('1,380 left'), findsOneWidget);
    });

    testWidgets('rolls down cleanly on decrease', (tester) async {
      await tester.pumpWidget(
        _wrap(const SiqueRollingDigits(text: '500', numericValue: 500)),
      );
      await tester.pumpWidget(
        _wrap(const SiqueRollingDigits(text: '420', numericValue: 420)),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(find.text('420'), findsOneWidget);
    });

    testWidgets('snaps immediately under disableAnimations', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const SiqueRollingDigits(text: '100', numericValue: 100),
          disableAnimations: true,
        ),
      );
      await tester.pumpWidget(
        _wrap(
          const SiqueRollingDigits(text: '250', numericValue: 250),
          disableAnimations: true,
        ),
      );
      expect(find.text('250'), findsOneWidget);
    });
  });

  group('SiqueAnimatedCheckmark', () {
    testWidgets('renders and settles with animations enabled and disabled',
        (tester) async {
      await tester.pumpWidget(_wrap(const SiqueAnimatedCheckmark(size: 28)));
      await tester.pumpAndSettle();
      expect(find.byType(SiqueAnimatedCheckmark), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          const SiqueAnimatedCheckmark(size: 28),
          disableAnimations: true,
        ),
      );
      expect(find.byType(SiqueAnimatedCheckmark), findsOneWidget);
    });
  });

  group('MacroGaugeRing signature motion', () {
    testWidgets('renders rolling digits and precision tick gauge cleanly',
        (tester) async {
      const consumed = NutritionalValues(
        calories: 1450,
        protein: 110,
        carbs: 150,
        fat: 45,
      );
      const targets = MacroTarget(
        calories: 2000,
        proteinGrams: 150,
        carbsGrams: 220,
        fatGrams: 60,
      );
      await tester.pumpWidget(
        _wrap(const MacroGaugeRing(consumed: consumed, targets: targets)),
      );
      await tester.pumpAndSettle();
      expect(find.text('550 left'), findsOneWidget);
      expect(find.byType(SiqueRollingDigits), findsOneWidget);
    });
  });

  group('TimelineFoodCard magnetic swipe', () {
    testWidgets('supports duplicate and delete callbacks cleanly',
        (tester) async {
      var duplicated = false;
      var deleted = false;
      final entry = DailyFoodLogEntry(
        id: 10,
        foodId: 1,
        foodName: 'Masala Chai',
        servingQuantity: 1,
        unitName: 'cup',
        gramWeight: 150,
        calories: 90,
        protein: 3,
        carbs: 12,
        fat: 3,
        fiber: 0,
        oilModifier: OilModifier.none,
        mealType: MealType.breakfast,
        loggedAt: DateTime(2026, 12, 25, 8, 30),
        date: '2026-12-25',
        iconSvg: 'i105.svg',
      );

      await tester.pumpWidget(
        _wrap(
          TimelineFoodCard(
            entry: entry,
            onTap: () {},
            onDuplicate: () => duplicated = true,
            onDelete: () => deleted = true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Masala Chai'), findsOneWidget);

      await tester.drag(find.byType(Dismissible), const Offset(500, 0));
      await tester.pumpAndSettle();
      expect(duplicated, isTrue);

      await tester.drag(find.byType(Dismissible), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(deleted, isTrue);
    });
  });
}
