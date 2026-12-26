import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/nutrition/food_search_ranker.dart';
import 'package:sique/domain/nutrition/portion_conversion_service.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_entrance.dart';

FoodItem _food({
  required int id,
  required String name,
  String category = 'General',
  double calories = 200,
  double fat = 10,
}) {
  return FoodItem(
    id: id,
    uuid: 'u_$id',
    name: name,
    category: category,
    region: 'India',
    caloriesPer100g: calories,
    proteinPer100g: 10,
    carbsPer100g: 20,
    fatPer100g: fat,
    fiberPer100g: 2,
    iconSvg: 'i1.svg',
    source: 'IFCT',
    aliases: name.toLowerCase(),
    portionUnits: const [
      PortionUnit(
        id: 1,
        foodId: 1,
        unitName: '100g',
        gramWeight: 100,
        isDefault: true,
      ),
    ],
    isVerified: true,
  );
}

void main() {
  group('FoodSearchRanker Indian popularity & best-match', () {
    test('ranks Filter Coffee #1 for "coffee" over Cold Coffee & clones', () {
      final items = [
        _food(id: 1, name: 'Cold Coffee (Cafe Style)'),
        _food(id: 2, name: 'Filter Coffee (South Indian Kaapi)'),
        _food(
          id: 3,
          name: 'Filter Coffee (South Indian Decoction) - Small / Half Serving',
        ),
      ];
      final ranked = FoodSearchRanker.rank(items, 'coffee');
      expect(ranked.first.name, 'Filter Coffee (South Indian Kaapi)');
    });

    test('ranks Masala Chai #1 for "tea" over Green Tea', () {
      final items = [
        _food(id: 1, name: 'Green Tea (Brewed)'),
        _food(id: 2, name: 'Masala Chai (With Whole Milk & Sugar)'),
      ];
      final ranked = FoodSearchRanker.rank(items, 'tea');
      expect(ranked.first.name, 'Masala Chai (With Whole Milk & Sugar)');
    });

    test(
      'empty query sorts by user frequency and Indian popularity, not A-Z',
      () {
        final items = [
          _food(id: 1, name: 'Aamras'),
          _food(id: 2, name: 'Masala Chai (With Whole Milk & Sugar)'),
          _food(id: 3, name: 'Zucchini Stir Fry'),
          _food(id: 4, name: 'Steamed White Rice'),
        ];
        final ranked = FoodSearchRanker.rank(
          items,
          '',
          frequencyMap: const {3: 5},
        );
        expect(ranked.first.name, 'Zucchini Stir Fry');
        expect(ranked[1].name, 'Masala Chai (With Whole Milk & Sugar)');
        expect(ranked.last.name, 'Aamras');
      },
    );
  });

  group('Context-aware 0 Oil for deep-fried dishes', () {
    test(
      'identifies deep-fried dishes and excludes steamed/air-fried/tandoori',
      () {
        expect(
          PortionConversionService.isDeepFriedDish(
            _food(id: 1, name: 'Chicken 65'),
          ),
          isTrue,
        );
        expect(
          PortionConversionService.isDeepFriedDish(
            _food(id: 2, name: 'Fried Momos (Veg)'),
          ),
          isTrue,
        );
        expect(
          PortionConversionService.isDeepFriedDish(
            _food(id: 3, name: 'Steamed Veg Momos'),
          ),
          isFalse,
        );
        expect(
          PortionConversionService.isDeepFriedDish(
            _food(id: 4, name: 'Chicken 65 (Air-Fried)'),
          ),
          isFalse,
        );
        expect(
          PortionConversionService.isDeepFriedDish(
            _food(id: 5, name: 'Tandoori Momos (Chicken)'),
          ),
          isFalse,
        );
      },
    );

    test('subtracts deep-fry oil on 0 Oil (standard) and clamps >= 0', () {
      final chicken65 = _food(
        id: 9020,
        name: 'Chicken 65',
        category: 'Meat & Poultry',
        calories: 290,
        fat: 19,
      );
      // Default call keeps DB baseline (no silent deduction on search/copy/move)
      final baseline = chicken65.calculateNutrition(
        quantity: 1,
        unit: chicken65.portionUnits.first,
        oilModifier: OilModifier.standard,
      );
      expect(baseline.calories, closeTo(290.0, 0.1));
      expect(baseline.fat, closeTo(19.0, 0.1));

      // Explicit 0 Oil selection in serving sheet applies air-fry deduction
      final zeroOil = chicken65.calculateNutrition(
        quantity: 1,
        unit: chicken65.portionUnits.first,
        oilModifier: OilModifier.standard,
        applyZeroOilAirFry: true,
      );
      expect(zeroOil.calories, closeTo(210.0, 0.1));
      expect(zeroOil.fat, closeTo(10.1, 0.1));

      final tinyFried = _food(
        id: 99,
        name: 'Mini Samosa',
        calories: 40,
        fat: 2,
      );
      final clamped = tinyFried.calculateNutrition(
        quantity: 1,
        unit: tinyFried.portionUnits.first,
        oilModifier: OilModifier.standard,
        applyZeroOilAirFry: true,
      );
      expect(clamped.calories, 0.0);
      expect(clamped.fat, 0.0);
    });
  });

  group('AppMotion.replayCooldown (800ms)', () {
    test('defines 800ms unified cooldown', () {
      expect(AppMotion.replayCooldown, const Duration(milliseconds: 800));
    });

    testWidgets('SiqueEntrance respects disableAnimations and replays safely', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(body: SiqueEntrance(child: Text('Instant'))),
          ),
        ),
      );
      expect(find.text('Instant'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
