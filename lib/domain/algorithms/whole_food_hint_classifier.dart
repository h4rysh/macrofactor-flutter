import 'dart:math' as math;

import 'package:sique/domain/algorithms/challenge_catalog_definitions.dart';
import 'package:sique/domain/models/challenge_template_spec.dart';
import 'package:sqlite3/common.dart';

typedef PortionUnitOption = ({String name, double grams, bool isDef});

/// Classification, class-gram caps, portion selection, and diet/nutrient
/// guardrails for whole-food challenge hints.
class WholeFoodHintClassifier {
  const WholeFoodHintClassifier._();

  /// Clamps daily calorie target into a safe `[1000, 6000]` kcal window.
  static double resolveSafeKcalTarget(double? kcalTarget) {
    if (kcalTarget == null || !kcalTarget.isFinite || kcalTarget <= 0) {
      return 2000.0;
    }
    return kcalTarget.clamp(1000.0, 6000.0);
  }

  /// Whether [nutrientId] may be prescribed via food challenges under [normalizedDiet].
  static bool isNutrientAllowedForDiet(int nutrientId, String normalizedDiet) {
    if (ChallengeCatalogDefinitions.blacklistedNutrientIds
        .contains(nutrientId)) {
      return false;
    }
    if (ChallengeCatalogDefinitions.noVeganNutrientIds.contains(nutrientId) &&
        normalizedDiet == 'vegan') {
      return false;
    }
    if (ChallengeCatalogDefinitions.fishOnlyNutrientIds.contains(nutrientId) &&
        !ChallengeTemplateSpec.fishEatingDiets.contains(normalizedDiet)) {
      return false;
    }
    return true;
  }

  /// Loads `portion_units` (`gram_weight >= 10.0`) grouped by `food_id`.
  static Map<int, List<PortionUnitOption>> loadPortionUnitsByFood(
    CommonDatabase db,
  ) {
    final unitStmt = db.prepare('''
      SELECT food_id, unit_name, gram_weight, is_default
      FROM portion_units
      WHERE gram_weight >= 10.0
      ORDER BY food_id ASC, is_default DESC, gram_weight DESC;
    ''');
    try {
      final unitsByFood = <int, List<PortionUnitOption>>{};
      for (final u in unitStmt.select()) {
        final fid = (u['food_id'] as num).toInt();
        unitsByFood.putIfAbsent(fid, () => []).add((
          name: (u['unit_name'] as String?) ?? 'serving',
          grams: (u['gram_weight'] as num).toDouble(),
          isDef: (u['is_default'] as num?)?.toInt() == 1,
        ));
      }
      return unitsByFood;
    } finally {
      unitStmt.dispose();
    }
  }

  /// Selects a cap-safe portion unit for [foodName] within [kcalCap] and
  /// [classMaxGrams].
  static ({String name, double grams})? pickServingUnit({
    required String foodName,
    required String category,
    required double caloriesPer100g,
    required double kcalCap,
    required List<PortionUnitOption> units,
  }) {
    final maxGrams = classMaxGrams(foodName, category);
    final valid = <PortionUnitOption>[];
    for (final u in units) {
      if (u.grams < 10.0 || u.grams > maxGrams + 0.01) continue;
      final kcal = caloriesPer100g * (u.grams / 100.0);
      if (kcal <= kcalCap + 0.01) {
        valid.add(u);
      }
    }
    if (valid.isNotEmpty) {
      for (final u in valid) {
        if (u.isDef) return (name: u.name, grams: u.grams);
      }
      valid.sort((a, b) => b.grams.compareTo(a.grams));
      return (name: valid.first.name, grams: valid.first.grams);
    }

    // Fallback only if no discrete >=10g portion_unit fits calorie/class cap:
    // check whether a standard <=50g single-ingredient portion fits.
    final fallbackGrams = math.min(maxGrams, 50.0);
    if (fallbackGrams >= 15.0 &&
        caloriesPer100g * (fallbackGrams / 100.0) <= kcalCap + 0.01) {
      return (name: '${fallbackGrams.round()}g serving', grams: fallbackGrams);
    }
    return null;
  }

  /// Maximum realistic daily gram cap for [foodName] / [category] in hints.
  static double classMaxGrams(String foodName, String category) {
    final nl = foodName.toLowerCase();
    final cl = category.toLowerCase();
    if (nl.contains('seed') ||
        nl.contains('chia') ||
        nl.contains('flax') ||
        nl.contains('sesame') ||
        nl.contains('pumpkin') ||
        nl.contains('sunflower')) {
      return 25.0;
    }
    if (cl.contains('nuts') ||
        nl.contains('almond') ||
        nl.contains('walnut') ||
        nl.contains('cashew') ||
        nl.contains('pistachio') ||
        nl.contains('peanut')) {
      return 35.0;
    }
    if (nl.contains('jaggery')) return 20.0;
    if (nl.contains('flour') ||
        nl.contains('atta') ||
        nl.contains('besan') ||
        nl.contains('maida') ||
        nl.contains('ragi')) {
      return 50.0;
    }
    if ((nl.contains('raw ') || nl.contains('(raw')) &&
        (nl.contains('dal') ||
            nl.contains('rajma') ||
            nl.contains('chana') ||
            nl.contains('soya'))) {
      return 60.0;
    }
    if (nl.contains('tofu') || nl.contains('tempeh') || nl.contains('soy')) {
      return nl.contains('milk') ? 200.0 : 150.0;
    }
    if (cl.contains('dairy')) {
      return 150.0;
    }
    return 200.0;
  }

  /// Maps a food name and category to a diversity subgroup so hints span
  /// distinct food classes (up to 3).
  static String foodSubgroup(String name, String category) {
    final nl = name.toLowerCase();
    final cl = category.toLowerCase();
    if (nl.contains('spinach') ||
        nl.contains('palak') ||
        nl.contains('methi') ||
        nl.contains('cabbage') ||
        nl.contains('broccoli') ||
        nl.contains('amaranth') ||
        nl.contains('chaulai') ||
        nl.contains('keerai')) {
      return 'leafy_greens';
    }
    if (cl.contains('fruits')) {
      if (nl.contains('avocado') ||
          nl.contains('coconut') ||
          nl.contains('carrot') ||
          nl.contains('tomato') ||
          nl.contains('bhindi') ||
          nl.contains('lauki') ||
          nl.contains('capsicum') ||
          nl.contains('beetroot') ||
          nl.contains('sweet potato') ||
          nl.contains('pumpkin')) {
        return 'vegetables_produce';
      }
      return 'fruits';
    }
    if (nl.contains('seed') ||
        nl.contains('chia') ||
        nl.contains('flax') ||
        nl.contains('sesame') ||
        nl.contains('pumpkin') ||
        nl.contains('sunflower')) {
      return 'seeds';
    }
    if (cl.contains('nuts') ||
        nl.contains('almond') ||
        nl.contains('walnut') ||
        nl.contains('cashew') ||
        nl.contains('pistachio') ||
        nl.contains('peanut')) {
      return 'nuts';
    }
    if (nl.contains('tofu') || nl.contains('tempeh') || nl.contains('soy')) {
      return 'soy';
    }
    if (nl.contains('dal') ||
        nl.contains('rajma') ||
        nl.contains('chana') ||
        nl.contains('besan')) {
      return 'legumes';
    }
    if (nl.contains('egg')) return 'eggs';
    if (cl.contains('dairy')) return 'dairy';
    if (cl.contains('seafood') || cl.contains('fish')) return 'seafood';
    if (cl.contains('meat')) return 'poultry';
    if (cl.contains('millet') || cl.contains('rice') || nl.contains('atta')) {
      return 'grains_millets';
    }
    return cl;
  }

  /// Strips trailing `(Standard 100g)` / `(Fresh Raw)` qualifiers for concise
  /// challenge copy.
  static String shortFoodName(String name) {
    return name
        .replaceAll(
            RegExp(r'\s*\((Standard 100g|Fresh Raw)\)\s*$',
                caseSensitive: false),
            '')
        .trim();
  }

  /// Normalized base food name used for deduplicating cooking variants.
  static String baseFoodName(String name) {
    return name
        .toLowerCase()
        .replaceAll(RegExp(r'\([^)]*\)'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
